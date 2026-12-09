/* alsa.c - the unix resolute's ALSA audio device: the audio state's ring kept by the host, each period stored by the
 * mixer into ALSA's own buffer, by alsa-lib's PCM API [ALSA-PCM] (docs/audio.md, "Hosts").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The PCM (KIT_AUDIO_DEV, "default" when unset) is opened for playback and asked for the ring's format, 2
 * channels, the rate, mmap'd interleaved access (plain writei where the PCM refuses mmap), a period of the ring's
 * period and a buffer of a whole number of them. The software parameters start the device when its buffer is full
 * and wake a wait at a period free.
 *
 * The frames: the host keeps the ring (the switch audio-store; src/lib/audout.lisp). At each period's start the
 * mixer has the host begin it (alsa_begin): snd_pcm_mmap_begin gives the period's area in ALSA's buffer, and the
 * mixer stores each frame there (HOST-AUDIO-STORE, inline: pcmput.h); at its end snd_pcm_mmap_commit hands it
 * over, no byte moved by us. On a hw PCM (Linux, hw:N) that area is the kernel's DMA buffer, which alsa-lib maps
 * from the PCM's descriptor; on any other PCM (plug, dmix, pulse, pipewire, and on FreeBSD alsa-plugins' OSS bridge
 * oss:/dev/dspN [ALSA-PLUGINS]) it is the plugin's buffer, and the plugin's own pass follows (the bridge's
 * write(2), as SDL's). The ring is ALSA's buffer: the frames given back are those committed less those ALSA still
 * holds (its buffer less snd_pcm_avail).
 *
 * Pacing: a full ring waits in snd_pcm_wait for a period free, and drops nothing. An xrun (-EPIPE: the machine
 * was slower than the device) is recovered by snd_pcm_recover (prepare: the device starts again when its buffer is
 * full) and counted; a place left off a period is brought back onto one by silence committed up to it.
 *
 * Built only with XSPE_AUDIO_HOST=alsa (CTIL_AUDIO_ALSA).
 */
#define _XOPEN_SOURCE 700 /* clock_gettime and nanosleep under -std=c23 */
#define _DEFAULT_SOURCE   /* glibc: the mmap flags; alsa-lib's headers' u_int types */
#if defined(__FreeBSD__)
#define __BSD_VISIBLE 1   /* MAP_ANON, and the u_int types alsa-lib's headers use */
#endif
#include "alsa.h"

#include <alsa/asoundlib.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

static const snd_pcm_format_t alsa_pfmt[4] = { SND_PCM_FORMAT_S16_LE, SND_PCM_FORMAT_S16_BE, SND_PCM_FORMAT_S8,
					       SND_PCM_FORMAT_U8 };
static const char *const alsa_fmt_name[4] = { "s16le", "s16be", "s8", "u8" };

#define PCM_OF(o) ((snd_pcm_t *)(o)->pcm)

static int alsa_fail(struct alsa_out *o, const char *what, int err)
{
	snprintf(o->why, sizeof o->why, "%s: %s", what, snd_strerror(err));
	return -1;
}

static uint64_t alsa_now_ms(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000u + (uint64_t)ts.tv_nsec / 1000000u;
}

static uint8_t alsa_silence(const struct alsa_out *o)
{
	return o->fmt == ALSA_FMT_U8 ? 0x80 : 0;
}

/* the hardware and software parameters: FMT, RATE, PERIOD frames x PERIODS -> 0, or -1 with O->why */
static int alsa_params(struct alsa_out *o, unsigned fmt, unsigned rate, unsigned period, unsigned periods)
{
	snd_pcm_t *pcm = PCM_OF(o);
	snd_pcm_hw_params_t *hw;
	snd_pcm_sw_params_t *sw;
	snd_pcm_uframes_t ps = period, bs = (snd_pcm_uframes_t)period * periods, start;
	snd_pcm_format_t got;
	unsigned r = rate;
	int err, dir = 0;
	snd_pcm_hw_params_alloca(&hw);
	snd_pcm_sw_params_alloca(&sw);
	if ((err = snd_pcm_hw_params_any(pcm, hw)) < 0)
		return alsa_fail(o, "snd_pcm_hw_params_any", err);
	o->mmap_access = snd_pcm_hw_params_set_access(pcm, hw, SND_PCM_ACCESS_MMAP_INTERLEAVED) == 0;
	if (!o->mmap_access && (err = snd_pcm_hw_params_set_access(pcm, hw, SND_PCM_ACCESS_RW_INTERLEAVED)) < 0)
		return alsa_fail(o, "interleaved access", err);
	/* the ring's format; one the PCM refuses gives s16le, which the mixer then writes */
	if (snd_pcm_hw_params_set_format(pcm, hw, alsa_pfmt[fmt]) < 0) {
		fmt = ALSA_FMT_S16LE;
		if ((err = snd_pcm_hw_params_set_format(pcm, hw, alsa_pfmt[fmt])) < 0)
			return alsa_fail(o, "the format s16le", err);
	}
	if ((err = snd_pcm_hw_params_set_channels(pcm, hw, 2)) < 0)
		return alsa_fail(o, "2 channels", err);
	if ((err = snd_pcm_hw_params_set_rate_near(pcm, hw, &r, &dir)) < 0)
		return alsa_fail(o, "the rate", err);
	/* a buffer of whole periods: each period's area is one piece, never cut at the buffer's end */
	if ((err = snd_pcm_hw_params_set_periods_integer(pcm, hw)) < 0)
		return alsa_fail(o, "whole periods", err);
	if ((err = snd_pcm_hw_params_set_period_size_near(pcm, hw, &ps, &dir)) < 0)
		return alsa_fail(o, "the period", err);
	if ((err = snd_pcm_hw_params_set_buffer_size_near(pcm, hw, &bs)) < 0)
		return alsa_fail(o, "the buffer", err);
	if ((err = snd_pcm_hw_params(pcm, hw)) < 0)
		return alsa_fail(o, "snd_pcm_hw_params", err);
	snd_pcm_hw_params_get_format(hw, &got);
	for (o->fmt = 0; o->fmt < 4 && alsa_pfmt[o->fmt] != got; o->fmt++)
		;
	if (o->fmt == 4) {
		snprintf(o->why, sizeof o->why, "the PCM granted the format %s, which the mixer does not write",
			 snd_pcm_format_name(got));
		return -1;
	}
	snd_pcm_hw_params_get_rate(hw, &r, &dir);
	snd_pcm_hw_params_get_period_size(hw, &ps, &dir);
	snd_pcm_hw_params_get_buffer_size(hw, &bs);
	if (ps == 0 || bs < 2 * ps) {
		snprintf(o->why, sizeof o->why, "the PCM granted a buffer of %lu frames for periods of %lu",
			 (unsigned long)bs, (unsigned long)ps);
		return -1;
	}
	o->rate = r;
	o->channels = 2;
	o->bpf = (o->fmt >= ALSA_FMT_S8 ? 1 : 2) * 2;
	o->period = ps;
	o->buffer = bs;
	o->frag = (unsigned)ps * o->bpf;
	/* the ring is ALSA's buffer */
	o->frags = (unsigned)(bs / ps);
	o->bytes = o->frag * o->frags;
	/* the device starts with its buffer full, and a wait wakes at a period free */
	start = bs - bs % ps;
	if ((err = snd_pcm_sw_params_current(pcm, sw)) < 0 ||
	    (err = snd_pcm_sw_params_set_start_threshold(pcm, sw, start)) < 0 ||
	    (err = snd_pcm_sw_params_set_avail_min(pcm, sw, ps)) < 0 || (err = snd_pcm_sw_params(pcm, sw)) < 0)
		return alsa_fail(o, "the software parameters", err);
	return 0;
}

int alsa_open(struct alsa_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods)
{
	snd_pcm_t *pcm;
	int err;
	memset(o, 0, sizeof *o);
	if (!dev || !*dev)
		dev = "default";
	snprintf(o->name, sizeof o->name, "%s", dev);
	if (fmt > ALSA_FMT_U8)
		fmt = ALSA_FMT_S16LE;
	if ((err = snd_pcm_open(&pcm, dev, SND_PCM_STREAM_PLAYBACK, 0)) < 0)
		return alsa_fail(o, "snd_pcm_open", err);
	o->pcm = pcm;
	if (alsa_params(o, fmt, rate ? rate : 48000, period, periods < 2 ? 2 : periods) != 0) {
		char why[sizeof o->why];
		memcpy(why, o->why, sizeof why);
		alsa_close(o);
		memcpy(o->why, why, sizeof why);
		return -1;
	}
	return 0;
}

int alsa_set_rate(struct alsa_out *o, unsigned rate)
{
	unsigned frag = o->frag, frags = o->frags, was = o->rate, periods = (unsigned)(o->buffer / o->period);
	int err;
	if (rate == o->rate)
		return 0;
	if ((err = snd_pcm_hw_free(PCM_OF(o))) < 0)
		return alsa_fail(o, "snd_pcm_hw_free", err);
	if (alsa_params(o, o->fmt, rate, (unsigned)o->period, periods) != 0)
		return -1;
	return o->frag != frag || o->frags != frags || o->rate != was;
}

/* after an error of ERR: an xrun or a suspend recovered (counted) -> 0, or -1 (stalled, said) */
static int alsa_recover(struct alsa_out *o, int err)
{
	if (err == -EPIPE)
		o->underruns++;
	if ((err = snd_pcm_recover(PCM_OF(o), err, 1)) < 0) {
		o->stalled = 1;
		return alsa_fail(o, "snd_pcm_recover", err);
	}
	o->started = 0;
	return 0;
}

/* the frames ALSA's buffer still holds (committed, not yet played) */
static unsigned long alsa_held(struct alsa_out *o)
{
	snd_pcm_sframes_t av = snd_pcm_avail_update(PCM_OF(o));
	if (av < 0) {
		alsa_recover(o, (int)av);   /* an xrun: the buffer was played out; counted, prepared again */
		return 0;
	}
	return (unsigned long)av >= o->buffer ? 0 : o->buffer - (unsigned long)av;
}

/* never blocks: the wait for room is alsa_wait's (snd_pcm_wait) */
void *alsa_begin(struct alsa_out *o, unsigned bytes)
{
	snd_pcm_t *pcm = PCM_OF(o);
	snd_pcm_uframes_t want = bytes / o->bpf;
	if (!o->pcm || o->stalled || !o->mmap_access || want > o->buffer)
		return NULL;
	for (;;) {
		snd_pcm_sframes_t av = snd_pcm_avail_update(pcm);
		const snd_pcm_channel_area_t *a;
		snd_pcm_uframes_t off, n;
		uint8_t *at;
		int err;
		if (av < 0) {
			if (alsa_recover(o, (int)av) != 0)
				return NULL;
			continue;
		}
		if ((snd_pcm_uframes_t)av < want) {
			if (snd_pcm_state(pcm) == SND_PCM_STATE_PREPARED)
				alsa_start(o);   /* full, and the threshold did not start it */
			return NULL;
		}
		n = want;
		if ((err = snd_pcm_mmap_begin(pcm, &a, &off, &n)) < 0) {
			if (alsa_recover(o, err) != 0)
				return NULL;
			continue;
		}
		at = (uint8_t *)a[0].addr + a[0].first / 8 + off * o->bpf;
		if (n < want || off % o->period) {
			/* after a recover ALSA's place may be off a period: silence up to the next one */
			snd_pcm_uframes_t d = o->period - off % o->period;
			if (n > d)
				n = d;
			memset(at, alsa_silence(o), n * o->bpf);
			o->pad += n;
			if ((err = (int)snd_pcm_mmap_commit(pcm, off, n)) < 0 && alsa_recover(o, err) != 0)
				return NULL;
			continue;
		}
		o->off = off;
		o->cur = at;
		return at;
	}
}

int alsa_commit(struct alsa_out *o, unsigned bytes)
{
	snd_pcm_sframes_t c;
	if (!o->cur)
		return -1;
	c = snd_pcm_mmap_commit(PCM_OF(o), o->off, bytes / o->bpf);
	o->cur = NULL;
	if (c < 0)
		return alsa_recover(o, (int)c);   /* the period is lost to the xrun, counted */
	return 0;
}

int alsa_start(struct alsa_out *o)
{
	snd_pcm_t *pcm = PCM_OF(o);
	int err;
	if (snd_pcm_state(pcm) == SND_PCM_STATE_PREPARED && alsa_held(o) && (err = snd_pcm_start(pcm)) < 0)
		return alsa_fail(o, "snd_pcm_start", err);
	o->started = 1;
	return 0;
}

uint64_t alsa_taken(struct alsa_out *o, uint64_t committed)
{
	uint64_t held;
	if (!o->pcm || o->stalled)
		return committed;
	held = (uint64_t)alsa_held(o) * o->bpf;
	return held > committed ? 0 : committed - held;
}

uint64_t alsa_wait(struct alsa_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms)
{
	snd_pcm_t *pcm = PCM_OF(o);
	uint64_t at, last, since = alsa_now_ms();
	int period_ms = (int)(o->period * 1000u / o->rate) + 1;
	at = last = alsa_taken(o, committed);
	while (at < want && !o->stalled) {
		int r;
		if (snd_pcm_state(pcm) == SND_PCM_STATE_PREPARED && snd_pcm_avail_update(pcm) == 0)
			alsa_start(o);   /* the buffer is full and the threshold did not start it */
		r = snd_pcm_wait(pcm, period_ms);
		if (r < 0)
			alsa_recover(o, r);
		at = alsa_taken(o, committed);
		if (at != last) {
			last = at;
			since = alsa_now_ms();
		} else if (alsa_now_ms() - since > timeout_ms) {
			o->stalled = 1;
			snprintf(o->why, sizeof o->why, "the device took nothing for %u ms", timeout_ms);
		}
	}
	return o->stalled ? committed : at;
}

int alsa_write(struct alsa_out *o, const void *p, size_t n)
{
	const uint8_t *b = p;
	while (n > 0 && !o->stalled) {
		size_t c = n < o->frag ? n : o->frag;
		void *d;
		c -= c % o->bpf;
		if (!c)
			break;
		if (!o->mmap_access) {
			snd_pcm_sframes_t w = snd_pcm_writei(PCM_OF(o), b, c / o->bpf);
			if (w < 0) {
				if (alsa_recover(o, (int)w) != 0)
					return -1;
				continue;
			}
			c = (size_t)w * o->bpf;
		} else {
			uint64_t since = alsa_now_ms();
			/* blocks here, explicitly: snd_pcm_wait for a period of room, 4 s at most */
			while (!(d = alsa_begin(o, (unsigned)c))) {
				int r;
				if (o->stalled)
					return -1;
				if (alsa_now_ms() - since > 4000) {
					o->stalled = 1;
					snprintf(o->why, sizeof o->why, "the device took nothing for 4000 ms");
					return -1;
				}
				if ((r = snd_pcm_wait(PCM_OF(o), (int)(o->period * 1000u / o->rate) + 1)) < 0)
					alsa_recover(o, r);
			}
			memcpy(d, b, c);
			alsa_commit(o, (unsigned)c);
		}
		b += c;
		n -= c;
	}
	return o->stalled ? -1 : 0;
}

int alsa_delay(struct alsa_out *o)
{
	snd_pcm_sframes_t d;
	if (!o->pcm || snd_pcm_delay(PCM_OF(o), &d) < 0)
		return -1;
	return (int)(d < 0 ? 0 : d) * (int)o->bpf;
}

/* ALSA's own: snd_pcm_poll_descriptors (what snd_pcm_wait polls); after a poll, snd_pcm_poll_descriptors_revents
   tells a plugin's real event, and taken() the room */
int alsa_wait_fds(struct alsa_out *o, struct pollfd *p, int max)
{
	int n;
	if (!o->pcm || o->stalled || max <= 0)
		return 0;
	n = snd_pcm_poll_descriptors(PCM_OF(o), p, (unsigned)max);
	return n < 0 ? 0 : n;
}

int alsa_driver_underruns(struct alsa_out *o)
{
	return (int)o->underruns;
}

void alsa_describe(const struct alsa_out *o, char *s, size_t n)
{
	snprintf(s, n, "%s (%s): %s stereo at %u Hz, periods of %lu frames, a buffer of %lu (%.1f ms), %s",
		 o->name, o->pcm ? snd_pcm_type_name(snd_pcm_type(PCM_OF(o))) : "closed", alsa_fmt_name[o->fmt],
		 o->rate, o->period, o->buffer, 1000.0 * (double)o->buffer / o->rate,
		 o->mmap_access ? "mmap: each period stored by the mixer into snd_pcm_mmap_begin's area"
				: "writei: no mmap, each period written (one copy)");
}

void alsa_close(struct alsa_out *o)
{
	if (o->pcm)
		snd_pcm_close(PCM_OF(o));
	o->pcm = NULL;
	o->cur = NULL;
	free(o->own);
	o->own = NULL;
}
