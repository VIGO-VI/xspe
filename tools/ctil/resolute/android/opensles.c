/* opensles.c - the android audio host for apps before AAudio (XSPE_AUDIO_HOST=opensles: Android 5.0 to 7.1,
 * API 21 to 25): the audio state's ring played by an OpenSL ES audio player on an Android simple buffer queue
 * [NDK-SLES] (docs/android.md, "Audio").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The player: 2 channels of 16-bit PCM at the ring's rate into the output mix. Android's fast track (AudioFlinger's
 * fast mixer, no resampler) is given only to a player whose rate is the device's and whose buffer is a multiple of
 * the device's burst [NDK-SLES]: the ring's rate and period are the kit's, and docs/android.md says what the burst
 * and rate should be.
 *
 * In place: each buffer enqueued is a period of the ring itself (Enqueue keeps the address, it copies nothing
 * [NDK-SLES]); AudioTrack copies it once into the track's shared memory, the one copy of this path. A period is
 * enqueued only when the writer has committed it whole; else a period of silence is, and an underrun counted.
 * The queue holds two buffers: one played, one ready.
 *
 * Pacing: the buffer queue's callback (an AudioTrack thread: a forced driver thread, docs/hostisa.md) counts each
 * ring period played and enqueues the next; the writer waits on a futex the callback wakes, a period's time at most.
 *
 * Built only with XSPE_AUDIO_HOST=opensles (CTIL_AUDIO_OPENSLES); links libOpenSLES.
 */
#define _GNU_SOURCE
#include "opensles.h"

#include <SLES/OpenSLES.h>
#include <SLES/OpenSLES_Android.h>
#include <errno.h>
#include <linux/futex.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

#define SLES_QUEUED 2

/* the NDK marks OpenSL ES deprecated from API 30 [NDK-SLES]: it is still there, and this row is for the apps that
   AAudio cannot serve (API 21 to 25); XSPE_AUDIO_HOST=pcm resolves to aaudio from API 26 */
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

static uint64_t sles_now_us(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000000u + (uint64_t)ts.tv_nsec / 1000u;
}

static uint32_t *sles_word(struct sles_out *o)
{
	return (uint32_t *)&o->played;  /* little-endian: the low half of the count */
}

/* one buffer to the queue: the ring's next period if the writer committed it whole, else silence */
static void sles_enqueue(struct sles_out *o)
{
	SLAndroidSimpleBufferQueueItf q = (SLAndroidSimpleBufferQueueItf)o->queue;
	uint64_t c = atomic_load_explicit(&o->committed, memory_order_acquire);
	int ring = o->ring && c - o->enqueued >= o->frag;
	const void *p = ring ? (const void *)(o->ring + o->enqueued % o->bytes) : (const void *)o->silence;
	if ((*q)->Enqueue(q, p, o->frag) != SL_RESULT_SUCCESS)
		return;
	o->was_ring[(o->q_head + o->q_n++) % sizeof o->was_ring] = (uint8_t)ring;
	if (ring)
		o->enqueued += o->frag;
	else if (o->started)
		atomic_fetch_add_explicit(&o->underruns, 1, memory_order_relaxed);
}

/* the queue's callback: a buffer was played */
static void sles_done(SLAndroidSimpleBufferQueueItf q, void *u)
{
	struct sles_out *o = u;
	(void)q;
	if (o->q_n) {
		int ring = o->was_ring[o->q_head];
		o->q_head = (o->q_head + 1) % sizeof o->was_ring;
		o->q_n--;
		if (ring) {
			atomic_fetch_add_explicit(&o->played, o->frag, memory_order_release);
			syscall(__NR_futex, sles_word(o), FUTEX_WAKE_PRIVATE, 1, NULL, NULL, 0);
		}
	}
	sles_enqueue(o);
}

static int sles_fail(struct sles_out *o, const char *what, SLresult r)
{
	snprintf(o->why, sizeof o->why, "%s: OpenSL ES result %u", what, (unsigned)r);
	return -1;
}

static void sles_player_close(struct sles_out *o)
{
	if (o->player_obj)
		(*(SLObjectItf)o->player_obj)->Destroy((SLObjectItf)o->player_obj);
	o->player_obj = o->play = o->queue = NULL;
}

/* the player at RATE -> 0, or -1 with O->why */
static int sles_player(struct sles_out *o, unsigned rate)
{
	SLEngineItf eng = (SLEngineItf)o->engine;
	SLObjectItf po;
	SLresult r;
	SLDataLocator_AndroidSimpleBufferQueue loc = { SL_DATALOCATOR_ANDROIDSIMPLEBUFFERQUEUE, SLES_QUEUED };
	SLDataFormat_PCM pcm = { SL_DATAFORMAT_PCM, 2, rate * 1000u, SL_PCMSAMPLEFORMAT_FIXED_16,
				 SL_PCMSAMPLEFORMAT_FIXED_16, SL_SPEAKER_FRONT_LEFT | SL_SPEAKER_FRONT_RIGHT,
				 SL_BYTEORDER_LITTLEENDIAN };
	SLDataSource src = { &loc, &pcm };
	SLDataLocator_OutputMix mix = { SL_DATALOCATOR_OUTPUTMIX, (SLObjectItf)o->mix_obj };
	SLDataSink sink = { &mix, NULL };
	const SLInterfaceID ids[1] = { SL_IID_ANDROIDSIMPLEBUFFERQUEUE };
	const SLboolean req[1] = { SL_BOOLEAN_TRUE };
	SLAndroidSimpleBufferQueueItf q;
	SLPlayItf play;
	if ((r = (*eng)->CreateAudioPlayer(eng, &po, &src, &sink, 1, ids, req)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "CreateAudioPlayer", r);
	o->player_obj = po;
	if ((r = (*po)->Realize(po, SL_BOOLEAN_FALSE)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "the player's Realize", r);
	if ((r = (*po)->GetInterface(po, SL_IID_PLAY, &play)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "SL_IID_PLAY", r);
	if ((r = (*po)->GetInterface(po, SL_IID_ANDROIDSIMPLEBUFFERQUEUE, &q)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "SL_IID_ANDROIDSIMPLEBUFFERQUEUE", r);
	if ((r = (*q)->RegisterCallback(q, sles_done, o)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "RegisterCallback", r);
	o->play = play;
	o->queue = q;
	o->rate = rate;
	return 0;
}

int sles_open(struct sles_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods)
{
	SLObjectItf eo, mo;
	SLEngineItf eng;
	SLresult r;
	(void)dev, (void)fmt;   /* the route's device; the ring is s16le */
	memset(o, 0, sizeof *o);
	o->fmt = SLES_FMT_S16LE;
	o->bpf = 4;
	o->channels = 2;
	if ((r = slCreateEngine(&eo, 0, NULL, 0, NULL, NULL)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "slCreateEngine", r);
	o->engine_obj = eo;
	if ((r = (*eo)->Realize(eo, SL_BOOLEAN_FALSE)) != SL_RESULT_SUCCESS ||
	    (r = (*eo)->GetInterface(eo, SL_IID_ENGINE, &eng)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "the engine", r);
	o->engine = eng;
	if ((r = (*eng)->CreateOutputMix(eng, &mo, 0, NULL, NULL)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "CreateOutputMix", r);
	o->mix_obj = mo;
	if ((r = (*mo)->Realize(mo, SL_BOOLEAN_FALSE)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "the output mix's Realize", r);
	o->frag = (period ? period : 256) * o->bpf;
	o->frags = periods < 2 ? 2 : periods;
	o->bytes = o->frag * o->frags;
	if (!(o->silence = calloc(1, o->frag))) {
		snprintf(o->why, sizeof o->why, "no memory for a period of silence");
		return -1;
	}
	return sles_player(o, rate ? rate : 48000);
}

int sles_set_rate(struct sles_out *o, unsigned rate)
{
	int started = o->started;
	if (rate == o->rate)
		return 0;
	sles_player_close(o);
	o->started = 0;
	o->q_n = 0;
	if (sles_player(o, rate) != 0)
		return -1;
	return started ? sles_start(o) : 0;
}

int sles_map(struct sles_out *o, void *at)
{
	if (!at) {
		if (!(o->own = calloc(1, o->bytes))) {
			snprintf(o->why, sizeof o->why, "no memory for the ring");
			return -1;
		}
		at = o->own;
	}
	o->ring = at;
	o->mapped = 1;
	return 0;
}

int sles_remap(struct sles_out *o, void *at)
{
	(void)o, (void)at;   /* the ring is guest memory, enqueued where it is */
	return 0;
}

int sles_start(struct sles_out *o)
{
	SLPlayItf play = (SLPlayItf)o->play;
	SLresult r;
	int i;
	if (o->started || !o->play || !o->ring)
		return 0;
	o->enqueued = atomic_load(&o->played);
	for (i = 0; i < SLES_QUEUED; i++)
		sles_enqueue(o);
	if ((r = (*play)->SetPlayState(play, SL_PLAYSTATE_PLAYING)) != SL_RESULT_SUCCESS)
		return sles_fail(o, "SetPlayState", r);
	o->started = 1;
	return 0;
}

uint64_t sles_taken(struct sles_out *o, uint64_t committed)
{
	int64_t ring = (int64_t)o->bytes, w = (int64_t)committed, at;
	uint64_t played;
	if (!o->play || !o->ring)
		return committed;
	played = atomic_load_explicit(&o->played, memory_order_acquire);
	at = (int64_t)played + o->shift;
	if (at > w)
		o->shift -= (at - w + ring - 1) / ring * ring;
	else if (at < w - ring)
		o->shift += (w - ring - at + ring - 1) / ring * ring;
	if (w - o->shift > (int64_t)played)
		atomic_store_explicit(&o->committed, (uint64_t)(w - o->shift), memory_order_release);
	at = (int64_t)atomic_load_explicit(&o->played, memory_order_acquire) + o->shift;
	return at < 0 ? 0 : (uint64_t)at;
}

uint64_t sles_wait(struct sles_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms)
{
	uint64_t at, last, since = sles_now_us();
	if (!o->play || !o->ring)
		return committed;
	if (!o->started)
		sles_start(o);
	at = last = sles_taken(o, committed);
	while (at < want && !o->stalled) {
		uint32_t seen = *(volatile uint32_t *)sles_word(o);
		uint64_t us = (uint64_t)o->frag / o->bpf * 1000000u / o->rate;
		struct timespec ts = { (time_t)(us / 1000000u), (long)(us % 1000000u) * 1000 };
		at = sles_taken(o, committed);
		if (at >= want)
			break;
		syscall(__NR_futex, sles_word(o), FUTEX_WAIT_PRIVATE, seen, &ts, NULL, 0);
		at = sles_taken(o, committed);
		if (at != last) {
			last = at;
			since = sles_now_us();
		} else if ((sles_now_us() - since) / 1000u > timeout_ms) {
			o->stalled = 1;
			snprintf(o->why, sizeof o->why, "the player took nothing for %u ms", timeout_ms);
		}
	}
	return o->stalled ? committed : at;
}

int sles_write(struct sles_out *o, const void *p, size_t n)
{
	const uint8_t *b = p;
	uint64_t c;
	if (!o->ring && sles_map(o, NULL) != 0)
		return -1;
	c = atomic_load_explicit(&o->committed, memory_order_relaxed);
	while (n > 0 && !o->stalled) {
		uint64_t played = atomic_load_explicit(&o->played, memory_order_acquire);
		size_t at = (size_t)(c % o->bytes), room = o->bytes - (size_t)(c - played);
		if (!room) {
			if (!o->started && sles_start(o) != 0)
				return -1;
			sles_wait(o, played + o->frag, c, 4000);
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

/* frames between the writer and the speaker: those enqueued and not played (the track's own latency not known) */
int sles_delay(struct sles_out *o)
{
	uint64_t c = atomic_load(&o->committed), p = atomic_load(&o->played);
	return (int)((c - p) / o->bpf);
}

int sles_driver_underruns(struct sles_out *o)
{
	return (int)atomic_load(&o->underruns);
}

void sles_describe(const struct sles_out *o, char *s, size_t n)
{
	snprintf(s, n, "OpenSL ES buffer queue, %u Hz, %u-frame periods x %u (two queued)", o->rate,
		 o->frag / o->bpf, o->frags);
}

void sles_close(struct sles_out *o)
{
	sles_player_close(o);
	if (o->mix_obj)
		(*(SLObjectItf)o->mix_obj)->Destroy((SLObjectItf)o->mix_obj);
	if (o->engine_obj)
		(*(SLObjectItf)o->engine_obj)->Destroy((SLObjectItf)o->engine_obj);
	free(o->own);
	free(o->silence);
	memset(o, 0, sizeof *o);
}
