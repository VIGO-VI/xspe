/* opensles.h - the android audio host for Android 5.0 to 7.1 apps (opensles.c): an OpenSL ES buffer queue whose
 * buffers are the ring's periods, enqueued where they are. The calls keep oss.h's contracts
 * (tools/ctil/resolute/unix/pcmhost.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#ifndef XSPE_OPENSLES_H
#define XSPE_OPENSLES_H

#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

#define SLES_FMT_S16LE 0

struct sles_out {
	const void *engine_obj, *engine, *mix_obj, *player_obj, *play, *queue;  /* SLObjectItf, SLEngineItf, ... */
	unsigned rate, channels, fmt, bpf;
	unsigned frag, frags, bytes;
	int mapped, started, stalled;
	const uint8_t *ring;
	uint8_t *own;
	uint8_t *silence;            /* a period of silence, enqueued where the ring has no period ready */
	_Atomic uint64_t committed;  /* bytes the writer gave, in the host's count */
	_Atomic uint64_t played;     /* bytes of the ring the queue played (whole periods) */
	uint64_t enqueued;           /* bytes of the ring handed to the queue (the callback's alone after the start) */
	uint8_t was_ring[64];        /* each queued buffer in order: 1 a period of the ring, 0 silence */
	unsigned q_head, q_n;
	_Atomic uint64_t underruns;
	int64_t shift;
	char why[160];
};

int sles_open(struct sles_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int sles_set_rate(struct sles_out *o, unsigned rate);
int sles_map(struct sles_out *o, void *at);
int sles_remap(struct sles_out *o, void *at);
int sles_start(struct sles_out *o);
uint64_t sles_taken(struct sles_out *o, uint64_t committed);
uint64_t sles_wait(struct sles_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int sles_write(struct sles_out *o, const void *p, size_t n);
int sles_delay(struct sles_out *o);
int sles_driver_underruns(struct sles_out *o);
void sles_describe(const struct sles_out *o, char *s, size_t n);
void sles_close(struct sles_out *o);

#endif
