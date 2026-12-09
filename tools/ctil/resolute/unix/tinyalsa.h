/* tinyalsa.h - the unix resolute's raw ALSA audio device (tinyalsa.c): a PCM through the kernel's ioctls alone, no
 * alsa-lib, its buffer mapped as the ring, its position read from the mapped status page. The calls keep oss.h's
 * contracts (pcmhost.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No kit header here: tests/android builds tinyalsa.c alone. The prefix is tna_ (tinyalsa's own is pcm_).
 */
#ifndef XSPE_TINYALSA_H
#define XSPE_TINYALSA_H

#include <stddef.h>
#include <stdint.h>

#define TNA_FMT_S16LE 0
#define TNA_FMT_S16BE 1
#define TNA_FMT_S8 2
#define TNA_FMT_U8 3

struct tna_out {
	int fd;                 /* -1: closed */
	char path[64];          /* /dev/snd/pcmC<card>D<device>p */
	unsigned rate, channels, fmt, bpf;
	unsigned frag;          /* the ring's period: the PCM's period, bytes */
	unsigned frags;         /* the ring's periods: the PCM's */
	unsigned bytes;         /* the PCM's buffer, the ring */
	unsigned long period, buffer;   /* frames */
	unsigned long boundary; /* the pointers' wrap (sw_params) */
	int noirq;              /* SNDRV_PCM_HW_PARAMS_NO_PERIOD_WAKEUP: no interrupt a period, the waits timed */
	int status_mapped;      /* the status and control pages mapped (else SYNC_PTR each look) */
	void *status;           /* struct snd_pcm_mmap_status, mapped read-only */
	void *control;          /* struct snd_pcm_mmap_control, mapped */
	void *sync;             /* struct snd_pcm_sync_ptr, where the pages are not mapped */
	int mapped, started, stalled;
	uint8_t *buf;           /* the PCM's buffer, mapped (over the ring at map) */
	unsigned long last_hw;  /* hw_ptr at the last look */
	uint64_t taken;         /* frames the device took since the start, not wrapped */
	uint64_t appl;          /* frames handed to the device (appl_ptr, not wrapped) */
	int64_t shift;          /* the writer's count less the device's: whole rings, bytes */
	uint64_t underruns;     /* xruns recovered (PREPARE and START again) */
	char why[160];
};

int tna_open(struct tna_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int tna_set_rate(struct tna_out *o, unsigned rate);
int tna_map(struct tna_out *o, void *at);
int tna_remap(struct tna_out *o, void *at);
int tna_start(struct tna_out *o);
uint64_t tna_taken(struct tna_out *o, uint64_t committed);
uint64_t tna_wait(struct tna_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int tna_write(struct tna_out *o, const void *p, size_t n);
int tna_delay(struct tna_out *o);
int tna_driver_underruns(struct tna_out *o);
void tna_describe(const struct tna_out *o, char *s, size_t n);
void tna_close(struct tna_out *o);

#endif
