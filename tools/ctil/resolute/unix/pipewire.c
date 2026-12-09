/* pipewire.c - the unix resolute's PipeWire audio device: the audio state's ring read where it is by a pw_stream's
 * real-time process callback [PW-STREAM] (docs/audio.md, "Hosts").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * A thread loop and a playback stream (media.type Audio, media.category Playback, media.role Game), its target
 * KIT_AUDIO_DEV when set (target.object), connected with PW_STREAM_FLAG_AUTOCONNECT (the session manager links
 * it), MAP_BUFFERS (the buffers' memory mapped for us), RT_PROCESS (the process callback on the graph's own
 * real-time thread, no hop to the loop) and INACTIVE (it starts when the ring is full). Its format is the ring's
 * (s16le, s16be, s8, u8: the stream's converter takes any to the graph's), 2 channels FL FR, the rate; its
 * node.latency asks the graph's quantum to be the ring's period over the rate.
 *
 * The frames: the ring is in guest memory, the ring's periods of the period. Each cycle the process callback
 * dequeues the stream's buffer and copies the frames the graph asks for (pw_buffer.requested) from the ring's
 * committed frames into it, once, then queues it: that buffer is what the graph's converter reads, no other copy
 * of ours. The callback and the mixer share two counters (C11 atomics, no lock on the real-time thread): the
 * bytes committed, the bytes played. With fewer frames committed than asked, the rest is silence and the cycle
 * is counted as an underrun. The mixer with the ring full waits here, a period's time at most between looks:
 * the graph's clock (a device's, or a null sink's timer) paces the machine, and nothing is dropped.
 *
 * Built only with XSPE_AUDIO_HOST=pipewire (CTIL_AUDIO_PIPEWIRE).
 */
#define _GNU_SOURCE       /* PipeWire's headers */
#if defined(__FreeBSD__)
#define __BSD_VISIBLE 1
#endif
#include "pipewire.h"

#include <pipewire/pipewire.h>
#include <spa/param/audio/format-utils.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define LOOP(o) ((struct pw_thread_loop *)(o)->loop)
#define STREAM(o) ((struct pw_stream *)(o)->stream)

static const enum spa_audio_format pwo_sfmt[4] = { SPA_AUDIO_FORMAT_S16_LE, SPA_AUDIO_FORMAT_S16_BE,
						   SPA_AUDIO_FORMAT_S8, SPA_AUDIO_FORMAT_U8 };
static const char *const pwo_fmt_name[4] = { "s16le", "s16be", "s8", "u8" };

static uint64_t pwo_now_us(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000000u + (uint64_t)ts.tv_nsec / 1000u;
}

static void pwo_state(void *u, enum pw_stream_state old, enum pw_stream_state state, const char *error)
{
	struct pwo_out *o = u;
	(void)old;
	o->state = (int)state;
	if (state == PW_STREAM_STATE_ERROR)
		snprintf(o->why, sizeof o->why, "the stream: %s", error ? error : "an error");
	pw_thread_loop_signal(LOOP(o), false);
}

/* the graph's real-time thread: no lock, no allocation, no system call */
static void pwo_process(void *u)
{
	struct pwo_out *o = u;
	struct pw_buffer *b = pw_stream_dequeue_buffer(STREAM(o));
	struct spa_data *d;
	uint64_t c, p, have;
	uint32_t n, max, take, at, first;
	uint8_t *out;
	if (!b)
		return;
	d = &b->buffer->datas[0];
	if (!d->data) {
		pw_stream_queue_buffer(STREAM(o), b);
		return;
	}
	out = d->data;
	max = d->maxsize / o->bpf;
	n = b->requested ? (uint32_t)b->requested : o->frag / o->bpf;
	if (n > max)
		n = max;
	atomic_store_explicit(&o->quantum, n, memory_order_relaxed);
	c = atomic_load_explicit(&o->committed, memory_order_acquire);
	p = atomic_load_explicit(&o->played, memory_order_relaxed);
	have = (c - p) / o->bpf;
	take = have < n ? (uint32_t)have : n;
	at = (uint32_t)(p % o->bytes);
	first = take * o->bpf;
	if (first > o->bytes - at)
		first = o->bytes - at;
	memcpy(out, o->ring + at, first);
	memcpy(out + first, o->ring, take * o->bpf - first);
	if (take < n) {
		memset(out + take * o->bpf, o->fmt == PWO_FMT_U8 ? 0x80 : 0, (size_t)(n - take) * o->bpf);
		atomic_fetch_add_explicit(&o->underruns, 1, memory_order_relaxed);
	}
	atomic_store_explicit(&o->played, p + (uint64_t)take * o->bpf, memory_order_release);
	d->chunk->offset = 0;
	d->chunk->stride = (int32_t)o->bpf;
	d->chunk->size = n * o->bpf;
	pw_stream_queue_buffer(STREAM(o), b);
}

static const struct pw_stream_events pwo_events = {
	PW_VERSION_STREAM_EVENTS,
	.state_changed = pwo_state,
	.process = pwo_process,
};

/* the stream at RATE (the loop locked) -> 0, or -1 */
static int pwo_stream(struct pwo_out *o, unsigned rate, unsigned period)
{
	struct pw_properties *props;
	uint8_t buf[1024];
	struct spa_pod_builder b = SPA_POD_BUILDER_INIT(buf, sizeof buf);
	const struct spa_pod *params[1];
	struct spa_audio_info_raw info;
	uint64_t until;
	props = pw_properties_new(PW_KEY_MEDIA_TYPE, "Audio", PW_KEY_MEDIA_CATEGORY, "Playback", PW_KEY_MEDIA_ROLE,
				  "Game", PW_KEY_APP_NAME, "xspe", PW_KEY_NODE_NAME, "xspe", NULL);
	pw_properties_setf(props, PW_KEY_NODE_LATENCY, "%u/%u", period, rate);
	if (o->name[0])
		pw_properties_set(props, PW_KEY_TARGET_OBJECT, o->name);
	o->stream = pw_stream_new_simple(pw_thread_loop_get_loop(LOOP(o)), "xspe", props, &pwo_events, o);
	if (!o->stream) {
		snprintf(o->why, sizeof o->why, "pw_stream_new_simple failed");
		return -1;
	}
	memset(&info, 0, sizeof info);
	info.format = pwo_sfmt[o->fmt];
	info.rate = rate;
	info.channels = 2;
	info.position[0] = SPA_AUDIO_CHANNEL_FL;
	info.position[1] = SPA_AUDIO_CHANNEL_FR;
	params[0] = spa_format_audio_raw_build(&b, SPA_PARAM_EnumFormat, &info);
	o->state = PW_STREAM_STATE_CONNECTING;
	if (pw_stream_connect(STREAM(o), PW_DIRECTION_OUTPUT, PW_ID_ANY,
			      PW_STREAM_FLAG_AUTOCONNECT | PW_STREAM_FLAG_MAP_BUFFERS | PW_STREAM_FLAG_RT_PROCESS |
			      PW_STREAM_FLAG_INACTIVE, params, 1) < 0) {
		snprintf(o->why, sizeof o->why, "pw_stream_connect failed");
		return -1;
	}
	/* linked and paused (the session manager found it a sink), 3 s at most */
	until = pwo_now_us() + 3000000u;
	while (o->state == PW_STREAM_STATE_CONNECTING && pwo_now_us() < until)
		pw_thread_loop_timed_wait(LOOP(o), 1);
	if (o->state == PW_STREAM_STATE_ERROR || o->state == PW_STREAM_STATE_UNCONNECTED)
		return -1;
	if (o->state == PW_STREAM_STATE_CONNECTING) {
		snprintf(o->why, sizeof o->why, "the stream was not linked in 3 s (no server, or no session manager)");
		return -1;
	}
	o->rate = rate;
	return 0;
}

int pwo_open(struct pwo_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods)
{
	memset(o, 0, sizeof *o);
	snprintf(o->name, sizeof o->name, "%s", dev ? dev : "");
	o->fmt = fmt > PWO_FMT_U8 ? PWO_FMT_S16LE : fmt;
	o->bpf = (o->fmt >= PWO_FMT_S8 ? 1 : 2) * 2;
	o->channels = 2;
	o->frag = period * o->bpf;
	o->frags = periods < 2 ? 2 : periods;
	o->bytes = o->frag * o->frags;
	pw_init(NULL, NULL);
	if (!(o->loop = pw_thread_loop_new("xspe-audio", NULL))) {
		snprintf(o->why, sizeof o->why, "pw_thread_loop_new failed");
		return -1;
	}
	pw_thread_loop_lock(LOOP(o));
	if (pw_thread_loop_start(LOOP(o)) < 0) {
		snprintf(o->why, sizeof o->why, "pw_thread_loop_start failed");
		pw_thread_loop_unlock(LOOP(o));
		goto fail;
	}
	if (pwo_stream(o, rate ? rate : 48000, period) != 0) {
		pw_thread_loop_unlock(LOOP(o));
		goto fail;
	}
	pw_thread_loop_unlock(LOOP(o));
	return 0;
fail: {
	char why[sizeof o->why];
	memcpy(why, o->why, sizeof why);
	pwo_close(o);
	memcpy(o->why, why, sizeof why);
	return -1;
}
}

int pwo_set_rate(struct pwo_out *o, unsigned rate)
{
	int r;
	if (rate == o->rate)
		return 0;
	pw_thread_loop_lock(LOOP(o));
	pw_stream_destroy(STREAM(o));
	o->stream = NULL;
	r = pwo_stream(o, rate, o->frag / o->bpf);
	pw_thread_loop_unlock(LOOP(o));
	return r;   /* the ring is ours, the same at any rate */
}

int pwo_map(struct pwo_out *o, void *at)
{
	if (!at) {
		o->own = calloc(1, o->bytes);
		if (!o->own) {
			snprintf(o->why, sizeof o->why, "no memory for the ring");
			return -1;
		}
		at = o->own;
	}
	o->ring = at;
	o->mapped = 1;
	return 0;
}

int pwo_remap(struct pwo_out *o, void *at)
{
	(void)o, (void)at;   /* the ring is guest memory, read where it is */
	return 0;
}

int pwo_start(struct pwo_out *o)
{
	if (!o->started && o->stream && o->ring) {
		pw_thread_loop_lock(LOOP(o));
		pw_stream_set_active(STREAM(o), true);
		pw_thread_loop_unlock(LOOP(o));
	}
	o->started = 1;
	return 0;
}

uint64_t pwo_taken(struct pwo_out *o, uint64_t committed)
{
	int64_t ring = (int64_t)o->bytes, w = (int64_t)committed, at;
	uint64_t played;
	if (!o->stream || !o->ring)
		return committed;
	played = atomic_load_explicit(&o->played, memory_order_acquire);
	at = (int64_t)played + o->shift;
	/* the writer's count moved without the host (a state load): whole rings, the callback's count kept */
	if (at > w)
		o->shift -= (at - w + ring - 1) / ring * ring;
	else if (at < w - ring)
		o->shift += (w - ring - at + ring - 1) / ring * ring;
	if (w - o->shift > (int64_t)played)
		atomic_store_explicit(&o->committed, (uint64_t)(w - o->shift), memory_order_release);
	if (o->state == PW_STREAM_STATE_ERROR || o->state == PW_STREAM_STATE_UNCONNECTED) {
		o->stalled = 1;
		if (!o->why[0])
			snprintf(o->why, sizeof o->why, "the stream ended");
	}
	at = (int64_t)atomic_load_explicit(&o->played, memory_order_acquire) + o->shift;
	return at < 0 ? 0 : (uint64_t)at;
}

uint64_t pwo_wait(struct pwo_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms)
{
	uint64_t at, last, since = pwo_now_us();
	if (!o->stream || !o->ring)
		return committed;
	if (!o->started)
		pwo_start(o);
	/* a graph may take nothing for a while as it reconfigures for a new node (a quantum change, a suspended
	   sink resumed): ten seconds at least before a stall, as pulse.c */
	if (timeout_ms < 10000)
		timeout_ms = 10000;
	at = last = pwo_taken(o, committed);
	while (at < want && !o->stalled) {
		/* asleep for the bytes still to go, a period's time at most, 1 ms at least */
		uint64_t us = (want - at) / o->bpf * 1000000u / o->rate, period_us = (uint64_t)o->frag / o->bpf * 1000000u / o->rate;
		struct timespec ts;
		if (us > period_us)
			us = period_us;
		if (us < 1000)
			us = 1000;
		ts.tv_sec = (time_t)(us / 1000000u);
		ts.tv_nsec = (long)(us % 1000000u) * 1000;
		nanosleep(&ts, NULL);
		at = pwo_taken(o, committed);
		if (at != last) {
			last = at;
			since = pwo_now_us();
		} else if ((pwo_now_us() - since) / 1000u > timeout_ms) {
			o->stalled = 1;
			snprintf(o->why, sizeof o->why, "the graph took nothing for %u ms", timeout_ms);
		}
	}
	return o->stalled ? committed : at;
}

int pwo_write(struct pwo_out *o, const void *p, size_t n)
{
	const uint8_t *b = p;
	uint64_t c;
	if (!o->ring && pwo_map(o, NULL) != 0)
		return -1;
	c = atomic_load_explicit(&o->committed, memory_order_relaxed);
	while (n > 0 && !o->stalled) {
		uint64_t played = atomic_load_explicit(&o->played, memory_order_acquire);
		size_t at = (size_t)(c % o->bytes), room = o->bytes - (size_t)(c - played);
		if (!room) {
			if (!o->started && pwo_start(o) != 0)
				return -1;
			pwo_wait(o, played + o->frag, c, 4000);
			continue;
		}
		if (room > o->bytes - at)
			room = o->bytes - at;
		if (room > n)
			room = n;
		memcpy(o->own + at, b, room);
		c += room;
		atomic_store_explicit(&o->committed, c, memory_order_release);
		b += room;
		n -= room;
	}
	return o->stalled ? -1 : 0;
}

int pwo_delay(struct pwo_out *o)
{
	struct pw_time t;
	int64_t frames;
	if (!o->stream || pw_stream_get_time_n(STREAM(o), &t, sizeof t) < 0 || !t.rate.denom)
		return -1;
	/* the graph's delay, in ticks of t.rate, to the device; and what the stream's converter holds */
	frames = t.delay * (int64_t)o->rate * t.rate.num / t.rate.denom + (int64_t)t.buffered;
	return frames < 0 ? 0 : (int)frames * (int)o->bpf;
}

int pwo_driver_underruns(struct pwo_out *o)
{
	return (int)atomic_load(&o->underruns);
}

void pwo_describe(const struct pwo_out *o, char *s, size_t n)
{
	snprintf(s, n, "node xspe%s%s: %s stereo at %u Hz, node.latency %u/%u, the ring %u periods (%.1f ms), the "
		 "graph's quantum %u frames at the last cycle, the ring copied into the stream's buffer in its process "
		 "callback", o->name[0] ? " to " : "", o->name, pwo_fmt_name[o->fmt], o->rate, o->frag / o->bpf, o->rate,
		 o->frags, 1000.0 * (double)(o->bytes / o->bpf) / o->rate, (unsigned)atomic_load(&o->quantum));
}

void pwo_close(struct pwo_out *o)
{
	if (o->loop) {
		pw_thread_loop_lock(LOOP(o));
		if (o->stream)
			pw_stream_destroy(STREAM(o));
		pw_thread_loop_unlock(LOOP(o));
		pw_thread_loop_stop(LOOP(o));
		pw_thread_loop_destroy(LOOP(o));
	}
	o->loop = o->stream = NULL;
	free(o->own);
	o->own = NULL;
	o->ring = NULL;
	o->mapped = 0;
}
