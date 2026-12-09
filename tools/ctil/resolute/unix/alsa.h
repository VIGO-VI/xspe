/* alsa.h - the unix resolute's ALSA audio device (alsa.c): a PCM of alsa-lib, configured for a small period, the
 * ring played where it is, its play position tracked. The calls keep oss.h's contracts (pcmhost.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No kit header here: tests/audio/pcm.c builds alsa.c alone.
 */
#ifndef XSPE_ALSA_H
#define XSPE_ALSA_H

#include <stddef.h>
#include <stdint.h>

/* the ring's sample formats (codes of src/core/audio.lisp's AUD-FORMAT, as oss.h's) */
#define ALSA_FMT_S16LE 0
#define ALSA_FMT_S16BE 1
#define ALSA_FMT_S8 2
#define ALSA_FMT_U8 3

struct alsa_out {
	void *pcm;              /* snd_pcm_t, NULL: closed */
	char name[96];          /* the PCM's name as opened */
	unsigned rate;          /* granted */
	unsigned channels;      /* 2 */
	unsigned fmt;           /* granted: an ALSA_FMT_ */
	unsigned bpf;           /* bytes a frame */
	unsigned frag;          /* the ring's period: ALSA's period, bytes */
	unsigned frags;         /* the ring's periods: ALSA's buffer's where the ring is that buffer, else 2 */
	unsigned bytes;         /* frag * frags */
	unsigned long period;   /* ALSA's period, frames */
	unsigned long buffer;   /* ALSA's buffer, frames */
	int mmap_access;        /* 1: SND_PCM_ACCESS_MMAP_INTERLEAVED (mmap_begin/commit), 0: writei */
	int can_alias;          /* a hw PCM with mmap whose buffer is the ring's size in whole pages */
	int alias;              /* 1: the device's buffer is mapped over the ring: the mixer writes it, no copy */
	int mapped;             /* 1: the ring is played where it is (map) */
	int started;
	int stalled;
	const uint8_t *ring;    /* mapped: the ring */
	uint8_t *own;           /* write(): a ring of our own */
	uint64_t committed;     /* bytes the writer gave, in the host's count */
	uint64_t moved;         /* bytes handed to ALSA (committed to its buffer) */
	int64_t shift;          /* the writer's count less the host's: whole rings (a state load), bytes */
	uint64_t underruns;     /* xruns recovered (snd_pcm_recover after -EPIPE) */
	char why[160];
};

int alsa_open(struct alsa_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int alsa_set_rate(struct alsa_out *o, unsigned rate);
int alsa_map(struct alsa_out *o, void *at);
int alsa_remap(struct alsa_out *o, void *at);
int alsa_start(struct alsa_out *o);
uint64_t alsa_taken(struct alsa_out *o, uint64_t committed);
uint64_t alsa_wait(struct alsa_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int alsa_write(struct alsa_out *o, const void *p, size_t n);
int alsa_delay(struct alsa_out *o);
int alsa_driver_underruns(struct alsa_out *o);
void alsa_describe(const struct alsa_out *o, char *s, size_t n);
void alsa_close(struct alsa_out *o);

#endif
