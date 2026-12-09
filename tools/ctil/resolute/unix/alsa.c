/* alsa.c - the unix resolute's ALSA audio device: the audio state's ring played where it is, by alsa-lib's PCM
 * API [ALSA-PCM] (docs/audio.md, "Hosts").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The PCM (KIT_AUDIO_DEV, "default" when unset) is opened for playback and asked for the ring's format, 2
 * channels, the rate, mmap'd interleaved access (snd_pcm_mmap_begin and _commit: alsa-lib's own buffer is
 * written, no writei staging; plain writei where the PCM refuses mmap), a period of the ring's period and a
 * buffer of the ring's periods. The software parameters start the device when its buffer is full (the ring's
 * prebuffer, as OSS's trigger) and wake a wait at a period free.
 *
 * Two ways to the device:
 *
 * - The ring IS the device's buffer (a hw PCM, Linux): the kernel's DMA buffer, which alsa-lib maps from the
 *   PCM's descriptor at offset 0 (SNDRV_PCM_MMAP_OFFSET_DATA, <sound/asound.h> [LINUX-ASOUND-H]), is mapped
 *   again over the ring's pages in guest memory (MAP_SHARED, MAP_FIXED), as the OSS host maps /dev/dsp: the
 *   mixer writes the device's buffer, and a period committed is only snd_pcm_mmap_commit, no byte moved. The
 *   map is checked by a byte written through it and read back through alsa-lib's areas; one that does not
 *   alias is undone and the second way is taken. The frames given back are those the device played (the
 *   buffer's fill taken off).
 * - Any other PCM (a plugin: plug, dmix, the OSS bridge on FreeBSD [ALSA-PLUGINS], pulse, pipewire): its buffer
 *   is alsa-lib's own memory, so each committed period is copied once from the ring into the areas
 *   snd_pcm_mmap_begin gives (the plugin's own pass then follows, as SDL's does). The ring is then two periods,
 *   the device's buffer the rest; the frames given back are those ALSA took.
 *
 * Pacing: a full ring waits in snd_pcm_wait for a period free, and drops nothing. An xrun (-EPIPE: the machine
 * was slower than the device) is recovered by snd_pcm_recover (prepare: the device starts again when its buffer
 * is full) and counted; with the ring as the device's buffer, ALSA's place is brought back to the ring's by
 * silence committed after it.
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
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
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
	long page = sysconf(_SC_PAGESIZE);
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
	/* the ring is the device's buffer where it can be mapped over it: a hw PCM, mmap'd, whole periods, whole
	   pages; else two periods of our own, copied in */
	o->can_alias = snd_pcm_type(pcm) == SND_PCM_TYPE_HW && o->mmap_access && bs % ps == 0 &&
		       ((uint64_t)bs * o->bpf) % (uint64_t)page == 0;
	o->frags = o->can_alias ? (unsigned)(bs / ps) : 2;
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

/* the device's buffer mapped over AT -> 1 when it aliases (checked), 0 when not (AT anonymous again) */
static int alsa_alias(struct alsa_out *o, uint8_t *at)
{
	snd_pcm_t *pcm = PCM_OF(o);
	const snd_pcm_channel_area_t *a;
	snd_pcm_uframes_t off, n = 1;
	struct pollfd pfd;
	volatile uint8_t *dst;
	int ok;
	if (snd_pcm_poll_descriptors(pcm, &pfd, 1) != 1) {
		snprintf(o->why, sizeof o->why, "the PCM has no descriptor to map");
		return 0;
	}
	/* offset 0 of a hw PCM's descriptor is its data (SNDRV_PCM_MMAP_OFFSET_DATA) */
	if (mmap(at, o->bytes, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_FIXED, pfd.fd, 0) == MAP_FAILED) {
		snprintf(o->why, sizeof o->why, "mmap of the device's buffer: %s", strerror(errno));
		mmap(at, o->bytes, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON | MAP_FIXED, -1, 0);
		return 0;
	}
	ok = snd_pcm_mmap_begin(pcm, &a, &off, &n) >= 0;
	if (ok) {
		dst = (volatile uint8_t *)a[0].addr + a[0].first / 8 + off * o->bpf;
		at[off * o->bpf] = 0x5A;
		ok = *dst == 0x5A;
		at[off * o->bpf] = 0xA5;
		ok = ok && *dst == 0xA5;
		snd_pcm_mmap_commit(pcm, off, 0);
	}
	if (!ok) {
		snprintf(o->why, sizeof o->why, "the map of the device's buffer is not alsa-lib's: copied instead");
		mmap(at, o->bytes, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON | MAP_FIXED, -1, 0);
		return 0;
	}
	return 1;
}

int alsa_map(struct alsa_out *o, void *at)
{
	long page = sysconf(_SC_PAGESIZE);
	if (!at) {
		size_t sz = ((size_t)o->bytes + (size_t)page - 1) / (size_t)page * (size_t)page;
		void *m = NULL;
		if (posix_memalign(&m, (size_t)page, sz) != 0)
			m = NULL;
		o->own = m;
		if (!o->own) {
			snprintf(o->why, sizeof o->why, "no memory for the ring");
			return -1;
		}
		at = o->own;
	}
	o->alias = o->can_alias && !((uintptr_t)at & (uintptr_t)(page - 1)) && alsa_alias(o, at);
	o->ring = at;
	o->mapped = 1;
	memset(at, alsa_silence(o), o->bytes);
	return 0;
}

int alsa_remap(struct alsa_out *o, void *at)
{
	/* copied: the ring is guest memory, read where it is; aliased: the device's buffer mapped again, else the
	   copy from then on (alsa-lib's own map of the buffer is still there) */
	if (o->alias && !alsa_alias(o, at))
		o->alias = 0;
	return 0;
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

/* what is committed and not yet ALSA's, into ALSA's buffer as far as it has room */
static void alsa_move(struct alsa_out *o)
{
	snd_pcm_t *pcm = PCM_OF(o);
	while (!o->stalled) {
		snd_pcm_sframes_t av = snd_pcm_avail_update(pcm);
		snd_pcm_uframes_t off, n, so = (snd_pcm_uframes_t)(o->moved % o->bytes) / o->bpf;
		const snd_pcm_channel_area_t *a;
		uint64_t ready = (o->committed - o->moved) / o->bpf;
		uint8_t *dst;
		int err;
		if (av < 0) {
			if (alsa_recover(o, (int)av) != 0)
				return;
			continue;
		}
		if (!ready || !av)
			return;
		n = (snd_pcm_uframes_t)av < ready ? (snd_pcm_uframes_t)av : (snd_pcm_uframes_t)ready;
		if (n > o->bytes / o->bpf - so)
			n = o->bytes / o->bpf - so;   /* the ring's end: the rest next time round */
		if (!o->mmap_access) {
			snd_pcm_sframes_t w = snd_pcm_writei(pcm, o->ring + so * o->bpf, n);
			if (w < 0) {
				if (alsa_recover(o, (int)w) != 0)
					return;
				continue;
			}
			o->moved += (uint64_t)w * o->bpf;
			continue;
		}
		if ((err = snd_pcm_mmap_begin(pcm, &a, &off, &n)) < 0) {
			if (alsa_recover(o, err) != 0)
				return;
			continue;
		}
		dst = (uint8_t *)a[0].addr + a[0].first / 8 + off * o->bpf;
		if (o->alias && off != so) {
			/* after a recover ALSA's place is not the ring's: silence up to it (the ring's played frames) */
			snd_pcm_uframes_t d = (so + o->buffer - off) % o->buffer;
			if (n > d)
				n = d;
			memset(dst, alsa_silence(o), n * o->bpf);
			if ((err = (int)snd_pcm_mmap_commit(pcm, off, n)) < 0 && alsa_recover(o, err) != 0)
				return;
			continue;
		}
		if (!o->alias)   /* aliased, the same pages under two addresses: nothing to move */
			memcpy(dst, o->ring + so * o->bpf, n * o->bpf);
		{
			snd_pcm_sframes_t c = snd_pcm_mmap_commit(pcm, off, n);
			if (c < 0) {
				if (alsa_recover(o, (int)c) != 0)
					return;
				continue;
			}
			o->moved += (uint64_t)c * o->bpf;
		}
	}
}

/* the bytes given back, in the host's count: ALSA's take (copied), or the device's play (aliased) */
static uint64_t alsa_played(struct alsa_out *o)
{
	snd_pcm_sframes_t av;
	uint64_t in;
	if (!o->alias)
		return o->moved;
	av = snd_pcm_avail_update(PCM_OF(o));
	if (av < 0)
		return o->moved;   /* an xrun: the buffer was played out; recovered at the next move */
	in = (uint64_t)(o->buffer - ((snd_pcm_uframes_t)av > o->buffer ? o->buffer : (snd_pcm_uframes_t)av)) * o->bpf;
	return in > o->moved ? 0 : o->moved - in;
}

int alsa_start(struct alsa_out *o)
{
	snd_pcm_t *pcm = PCM_OF(o);
	int err;
	alsa_move(o);
	if (snd_pcm_state(pcm) == SND_PCM_STATE_PREPARED && o->moved && (err = snd_pcm_start(pcm)) < 0)
		return alsa_fail(o, "snd_pcm_start", err);
	o->started = 1;
	return 0;
}

uint64_t alsa_taken(struct alsa_out *o, uint64_t committed)
{
	int64_t ring = (int64_t)o->bytes, w = (int64_t)committed, at;
	if (!o->pcm)
		return committed;
	at = (int64_t)alsa_played(o) + o->shift;
	/* the writer's count moved without the host (a state load): whole rings, so the ring's places stay */
	if (at > w)
		o->shift -= (at - w + ring - 1) / ring * ring;
	else if (at < w - ring)
		o->shift += (w - ring - at + ring - 1) / ring * ring;
	if (w - o->shift < (int64_t)o->moved)
		o->moved = (uint64_t)(w - o->shift);
	o->committed = (uint64_t)(w - o->shift);
	alsa_move(o);
	at = (int64_t)alsa_played(o) + o->shift;
	return at < 0 ? 0 : (uint64_t)at;
}

uint64_t alsa_wait(struct alsa_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms)
{
	snd_pcm_t *pcm = PCM_OF(o);
	uint64_t at, last, since = alsa_now_ms();
	unsigned period_ms = (unsigned)(o->period * 1000u / o->rate) + 1;
	at = last = alsa_taken(o, committed);
	while (at < want && !o->stalled) {
		int r;
		snd_pcm_state_t st = snd_pcm_state(pcm);
		if (st == SND_PCM_STATE_PREPARED && snd_pcm_avail_update(pcm) == 0)
			alsa_start(o);   /* the buffer is full and the threshold did not start it */
		r = snd_pcm_wait(pcm, (int)period_ms);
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
	if (!o->ring && alsa_map(o, NULL) != 0)
		return -1;
	while (n > 0 && !o->stalled) {
		uint64_t at = o->committed % o->bytes;
		size_t c;
		/* room in the ring: what ALSA has not taken yet stays */
		alsa_move(o);
		if (o->committed - alsa_played(o) >= o->bytes) {
			int r = snd_pcm_wait(PCM_OF(o), (int)(o->period * 1000u / o->rate) + 1);
			if (r < 0)
				alsa_recover(o, r);
			continue;
		}
		c = o->bytes - (size_t)(o->committed - alsa_played(o));
		if (c > o->bytes - at)
			c = (size_t)(o->bytes - at);
		if (c > n)
			c = n;
		memcpy(o->own ? o->own + at : (uint8_t *)(uintptr_t)o->ring + at, b, c);
		o->committed += c;
		b += c;
		n -= c;
		alsa_move(o);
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

int alsa_driver_underruns(struct alsa_out *o)
{
	return (int)o->underruns;
}

void alsa_describe(const struct alsa_out *o, char *s, size_t n)
{
	snprintf(s, n, "%s (%s): %s stereo at %u Hz, periods of %lu frames, a buffer of %lu (%.1f ms), %s, the ring %s",
		 o->name, o->pcm ? snd_pcm_type_name(snd_pcm_type(PCM_OF(o))) : "closed", alsa_fmt_name[o->fmt],
		 o->rate, o->period, o->buffer, 1000.0 * (double)o->buffer / o->rate,
		 o->mmap_access ? "mmap" : "writei",
		 o->alias ? "is the device's buffer (mapped)" : "copied into ALSA's buffer a period at a time");
}

void alsa_close(struct alsa_out *o)
{
	if (o->alias && o->ring)
		mmap((void *)(uintptr_t)o->ring, o->bytes, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON | MAP_FIXED,
		     -1, 0);
	o->alias = 0;
	if (o->pcm)
		snd_pcm_close(PCM_OF(o));
	o->pcm = NULL;
	free(o->own);
	o->own = NULL;
	o->ring = NULL;
	o->mapped = 0;
}
