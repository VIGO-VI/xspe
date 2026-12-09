/* pulse.c - the unix resolute's PulseAudio audio device: the audio state's ring read where it is into the server's
 * memory, by libpulse's asynchronous API [PA-API] (docs/audio.md, "Hosts").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * A threaded main loop and a context connected to the default server (PULSE_SERVER, the user's runtime dir; never
 * one spawned for us: PA_CONTEXT_NOAUTOSPAWN), then a playback stream on KIT_AUDIO_DEV's sink (the default when
 * unset) in the ring's format (no s8 in PulseAudio: s16le for it), 2 channels and the rate. Its buffer is asked
 * small: a target length of the ring's period x periods and a minimum request of a period, with
 * PA_STREAM_ADJUST_LATENCY, so that the target is the whole latency (the server sizes the sink's own buffer to
 * it); the prebuffer is the default, the target, so the stream starts with it full.
 *
 * The frames: the ring stays in guest memory, two periods. A committed period goes to the server as soon as the
 * stream can take it: pa_stream_begin_write gives memory of the server's pool (shared memory, the memfd the
 * server reads), the period is copied there once, and pa_stream_write hands it over, no copy after. The frames
 * given back are those written; the stream's own buffer (the target length) is the pacing: with it full, the
 * ring fills and the mixer waits here, a period's time at most between looks, and nothing is dropped. The
 * server's underflows are counted (pa_stream_set_underflow_callback).
 *
 * Built only with XSPE_AUDIO_HOST=pulse (CTIL_AUDIO_PULSE).
 */
#define _XOPEN_SOURCE 700 /* clock_gettime and nanosleep under -std=c23 */
#define _DEFAULT_SOURCE
#if defined(__FreeBSD__)
#define __BSD_VISIBLE 1
#endif
#include "pulse.h"

#include <pulse/pulseaudio.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define ML(o) ((pa_threaded_mainloop *)(o)->ml)
#define CTX(o) ((pa_context *)(o)->ctx)
#define ST(o) ((pa_stream *)(o)->st)

static const pa_sample_format_t pulse_pfmt[4] = { PA_SAMPLE_S16LE, PA_SAMPLE_S16BE, PA_SAMPLE_S16LE, PA_SAMPLE_U8 };
static const char *const pulse_fmt_name[4] = { "s16le", "s16be", "s8", "u8" };

static uint64_t pulse_now_us(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000000u + (uint64_t)ts.tv_nsec / 1000u;
}

static void pulse_ctx_state(pa_context *c, void *u)
{
	struct pulse_out *o = u;
	pa_context_state_t s = pa_context_get_state(c);
	if (s == PA_CONTEXT_READY)
		o->ready = 1;
	else if (s == PA_CONTEXT_FAILED || s == PA_CONTEXT_TERMINATED)
		o->ready = -1;
	pa_threaded_mainloop_signal(ML(o), 0);
}

static void pulse_st_state(pa_stream *st, void *u)
{
	struct pulse_out *o = u;
	pa_stream_state_t s = pa_stream_get_state(st);
	if (s == PA_STREAM_READY)
		o->ready = 2;
	else if (s == PA_STREAM_FAILED || s == PA_STREAM_TERMINATED)
		o->ready = -1;
	pa_threaded_mainloop_signal(ML(o), 0);
}

static void pulse_underflow(pa_stream *st, void *u)
{
	struct pulse_out *o = u;
	(void)st;
	if (o->started)
		o->underruns++;
}

static int pulse_fail(struct pulse_out *o, const char *what)
{
	snprintf(o->why, sizeof o->why, "%s: %s", what, o->ctx ? pa_strerror(pa_context_errno(CTX(o))) : "no context");
	return -1;
}

/* the stream at RATE, PERIOD frames x PERIODS (the loop locked) -> 0, or -1 */
static int pulse_stream(struct pulse_out *o, unsigned rate, unsigned period, unsigned periods)
{
	pa_sample_spec ss;
	pa_buffer_attr ba;
	const pa_buffer_attr *got;
	pa_stream *st;
	const char *sink;
	ss.format = pulse_pfmt[o->fmt];
	ss.rate = rate;
	ss.channels = 2;
	ba.maxlength = (uint32_t)-1;
	ba.tlength = period * periods * o->bpf;
	ba.prebuf = (uint32_t)-1;
	ba.minreq = period * o->bpf;
	ba.fragsize = (uint32_t)-1;
	st = pa_stream_new(CTX(o), "xspe", &ss, NULL);
	if (!st)
		return pulse_fail(o, "pa_stream_new");
	o->st = st;
	pa_stream_set_state_callback(st, pulse_st_state, o);
	pa_stream_set_underflow_callback(st, pulse_underflow, o);
	o->ready = 1;
	if (pa_stream_connect_playback(st, o->name[0] ? o->name : NULL, &ba,
				       PA_STREAM_ADJUST_LATENCY | PA_STREAM_INTERPOLATE_TIMING |
				       PA_STREAM_AUTO_TIMING_UPDATE, NULL, NULL) < 0)
		return pulse_fail(o, "pa_stream_connect_playback");
	while (o->ready == 1)
		pa_threaded_mainloop_wait(ML(o));
	if (o->ready < 0)
		return pulse_fail(o, "the stream");
	got = pa_stream_get_buffer_attr(st);
	o->tlength = got->tlength;
	o->minreq = got->minreq;
	o->prebuf = got->prebuf;
	o->maxlength = got->maxlength;
	sink = pa_stream_get_device_name(st);
	snprintf(o->sink, sizeof o->sink, "%s", sink ? sink : "?");
	o->rate = pa_stream_get_sample_spec(st)->rate;
	o->frag = period * o->bpf;
	o->frags = 2;
	o->bytes = o->frag * o->frags;
	return 0;
}

int pulse_open(struct pulse_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods)
{
	memset(o, 0, sizeof *o);
	snprintf(o->name, sizeof o->name, "%s", dev ? dev : "");
	o->fmt = fmt > PULSE_FMT_U8 || fmt == PULSE_FMT_S8 ? PULSE_FMT_S16LE : fmt;
	o->bpf = o->fmt == PULSE_FMT_U8 ? 2 : 4;
	o->channels = 2;
	if (!(o->ml = pa_threaded_mainloop_new())) {
		snprintf(o->why, sizeof o->why, "pa_threaded_mainloop_new failed");
		return -1;
	}
	if (!(o->ctx = pa_context_new(pa_threaded_mainloop_get_api(ML(o)), "xspe"))) {
		snprintf(o->why, sizeof o->why, "pa_context_new failed");
		pulse_close(o);
		return -1;
	}
	pa_context_set_state_callback(CTX(o), pulse_ctx_state, o);
	if (pa_context_connect(CTX(o), NULL, PA_CONTEXT_NOAUTOSPAWN, NULL) < 0) {
		pulse_fail(o, "pa_context_connect");
		goto fail;
	}
	pa_threaded_mainloop_lock(ML(o));
	if (pa_threaded_mainloop_start(ML(o)) < 0) {
		pa_threaded_mainloop_unlock(ML(o));
		snprintf(o->why, sizeof o->why, "pa_threaded_mainloop_start failed");
		goto fail;
	}
	while (o->ready == 0)
		pa_threaded_mainloop_wait(ML(o));
	if (o->ready < 0) {
		pulse_fail(o, "no server");
		pa_threaded_mainloop_unlock(ML(o));
		goto fail;
	}
	if (pulse_stream(o, rate ? rate : 48000, period, periods < 2 ? 2 : periods) != 0) {
		pa_threaded_mainloop_unlock(ML(o));
		goto fail;
	}
	pa_threaded_mainloop_unlock(ML(o));
	return 0;
fail: {
	char why[sizeof o->why];
	memcpy(why, o->why, sizeof why);
	pulse_close(o);
	memcpy(o->why, why, sizeof why);
	return -1;
}
}

int pulse_set_rate(struct pulse_out *o, unsigned rate)
{
	unsigned period = o->frag / o->bpf, periods = o->tlength / o->frag;
	int r;
	if (rate == o->rate)
		return 0;
	pa_threaded_mainloop_lock(ML(o));
	pa_stream_disconnect(ST(o));
	pa_stream_unref(ST(o));
	o->st = NULL;
	r = pulse_stream(o, rate, period, periods < 2 ? 2 : periods);
	pa_threaded_mainloop_unlock(ML(o));
	return r;   /* the ring is two periods of ours at any rate */
}

int pulse_map(struct pulse_out *o, void *at)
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

int pulse_remap(struct pulse_out *o, void *at)
{
	(void)o, (void)at;   /* the ring is guest memory, read where it is */
	return 0;
}

/* what is committed and not yet the server's, into the stream as far as it takes it */
static void pulse_move(struct pulse_out *o)
{
	size_t room;
	if (o->stalled)
		return;
	pa_threaded_mainloop_lock(ML(o));
	if (pa_stream_get_state(ST(o)) != PA_STREAM_READY) {
		o->stalled = 1;
		pulse_fail(o, "the stream ended");
		pa_threaded_mainloop_unlock(ML(o));
		return;
	}
	room = pa_stream_writable_size(ST(o));
	while (room >= o->bpf && o->committed > o->moved) {
		size_t at = (size_t)(o->moved % o->bytes), n = (size_t)(o->committed - o->moved), got;
		void *d;
		if (n > o->bytes - at)
			n = o->bytes - at;
		if (n > room)
			n = room;
		n -= n % o->bpf;
		got = n;
		if (pa_stream_begin_write(ST(o), &d, &got) < 0 || !d) {
			o->stalled = 1;
			pulse_fail(o, "pa_stream_begin_write");
			break;
		}
		if (got > n)
			got = n;
		got -= got % o->bpf;
		if (!got) {
			pa_stream_cancel_write(ST(o));
			break;
		}
		memcpy(d, o->ring + at, got);
		if (pa_stream_write(ST(o), d, got, NULL, 0, PA_SEEK_RELATIVE) < 0) {
			o->stalled = 1;
			pulse_fail(o, "pa_stream_write");
			break;
		}
		o->moved += got;
		room -= got;
	}
	pa_threaded_mainloop_unlock(ML(o));
}

int pulse_start(struct pulse_out *o)
{
	/* the server starts the stream itself at its prebuffer (the target): no trigger, which would start it on
	   fewer frames and underrun at once */
	pulse_move(o);
	o->started = 1;
	return 0;
}

uint64_t pulse_taken(struct pulse_out *o, uint64_t committed)
{
	int64_t ring = (int64_t)o->bytes, w = (int64_t)committed, at;
	if (!o->st)
		return committed;
	at = (int64_t)o->moved + o->shift;
	if (at > w)
		o->shift -= (at - w + ring - 1) / ring * ring;
	else if (at < w - ring)
		o->shift += (w - ring - at + ring - 1) / ring * ring;
	o->committed = (uint64_t)(w - o->shift);
	if (o->committed < o->moved)
		o->moved = o->committed;
	pulse_move(o);
	at = (int64_t)o->moved + o->shift;
	return at < 0 ? 0 : (uint64_t)at;
}

uint64_t pulse_wait(struct pulse_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms)
{
	uint64_t at, last, since = pulse_now_us();
	if (!o->st)
		return committed;
	/* a server's sink may take nothing for a second while it lowers its latency for a new stream (PulseAudio
	   17's null sink, idle at 2 s, wakes at its old timer: measured): ten seconds at least before a stall */
	if (timeout_ms < 10000)
		timeout_ms = 10000;
	at = last = pulse_taken(o, committed);
	while (at < want && !o->stalled) {
		/* the server asks again at a minimum request free: asleep that long at most */
		uint64_t us = (uint64_t)o->minreq / o->bpf * 1000000u / o->rate;
		struct timespec ts;
		if (!o->started)
			pulse_start(o);
		if (us < 1000)
			us = 1000;
		ts.tv_sec = (time_t)(us / 1000000u);
		ts.tv_nsec = (long)(us % 1000000u) * 1000;
		nanosleep(&ts, NULL);
		at = pulse_taken(o, committed);
		if (at != last) {
			last = at;
			since = pulse_now_us();
		} else if ((pulse_now_us() - since) / 1000u > timeout_ms) {
			o->stalled = 1;
			snprintf(o->why, sizeof o->why, "the server took nothing for %u ms", timeout_ms);
		}
	}
	return o->stalled ? committed : at;
}

int pulse_write(struct pulse_out *o, const void *p, size_t n)
{
	const uint8_t *b = p;
	if (!o->ring && pulse_map(o, NULL) != 0)
		return -1;
	while (n > 0 && !o->stalled) {
		size_t at = (size_t)(o->committed % o->bytes), c = o->bytes - (size_t)(o->committed - o->moved);
		if (!c) {
			pulse_wait(o, o->moved + o->bpf, o->committed, 4000);
			continue;
		}
		if (c > o->bytes - at)
			c = o->bytes - at;
		if (c > n)
			c = n;
		memcpy(o->own + at, b, c);
		o->committed += c;
		b += c;
		n -= c;
		pulse_move(o);
	}
	return o->stalled ? -1 : 0;
}

int pulse_delay(struct pulse_out *o)
{
	pa_usec_t us = 0;
	int neg = 0, r;
	if (!o->st)
		return -1;
	pa_threaded_mainloop_lock(ML(o));
	r = pa_stream_get_latency(ST(o), &us, &neg);
	pa_threaded_mainloop_unlock(ML(o));
	if (r < 0)
		return -1;
	return neg ? 0 : (int)(us * o->rate / 1000000u) * (int)o->bpf;
}

int pulse_driver_underruns(struct pulse_out *o)
{
	return (int)o->underruns;
}

void pulse_describe(const struct pulse_out *o, char *s, size_t n)
{
	snprintf(s, n, "sink %s: %s stereo at %u Hz, a target of %u bytes (%u frames: %.1f ms), requests of %u, "
		 "prebuffer %u, the ring copied into the server's memory (pa_stream_begin_write)",
		 o->sink, pulse_fmt_name[o->fmt], o->rate, o->tlength, o->tlength / o->bpf,
		 1000.0 * (double)(o->tlength / o->bpf) / o->rate, o->minreq, o->prebuf);
}

void pulse_close(struct pulse_out *o)
{
	if (o->ml) {
		pa_threaded_mainloop_lock(ML(o));
		if (o->st) {
			pa_stream_disconnect(ST(o));
			pa_stream_unref(ST(o));
		}
		if (o->ctx) {
			pa_context_disconnect(CTX(o));
			pa_context_unref(CTX(o));
		}
		pa_threaded_mainloop_unlock(ML(o));
		pa_threaded_mainloop_stop(ML(o));
		pa_threaded_mainloop_free(ML(o));
	}
	o->ml = o->ctx = o->st = NULL;
	free(o->own);
	o->own = NULL;
	o->ring = NULL;
	o->mapped = 0;
}
