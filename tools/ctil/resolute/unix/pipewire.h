/* pipewire.h - the unix resolute's PipeWire audio device (pipewire.c): a pw_stream asked for a small quantum, the
 * ring read where it is by its real-time process callback. The calls keep oss.h's contracts (pcmhost.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No kit header here: tests/audio/pcm.c builds pipewire.c alone. The prefix is pwo_ (pw_ is PipeWire's).
 */
#ifndef XSPE_PIPEWIRE_H
#define XSPE_PIPEWIRE_H

#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

#define PWO_FMT_S16LE 0
#define PWO_FMT_S16BE 1
#define PWO_FMT_S8 2
#define PWO_FMT_U8 3

struct pwo_out {
	void *loop;             /* pw_thread_loop, NULL: closed */
	void *stream;           /* pw_stream */
	void *hook;             /* its spa_hook */
	char name[96];          /* the target asked (KIT_AUDIO_DEV: a node's name or serial), "" any */
	unsigned rate, channels, fmt, bpf;
	unsigned frag;          /* the ring's period: node.latency's quantum, bytes */
	unsigned frags;         /* the ring's periods */
	unsigned bytes;
	int mapped, started, stalled;
	int state;              /* pw_stream_state */
	const uint8_t *ring;
	uint8_t *own;
	_Atomic uint64_t committed;  /* bytes the writer gave, in the host's count (the process callback reads it) */
	_Atomic uint64_t played;     /* bytes the process callback took from the ring */
	_Atomic uint64_t underruns;  /* cycles that found fewer frames than the graph asked */
	_Atomic uint32_t quantum;    /* the frames the graph asked for at the last cycle */
	int64_t shift;
	char why[160];
};

int pwo_open(struct pwo_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int pwo_set_rate(struct pwo_out *o, unsigned rate);
int pwo_map(struct pwo_out *o, void *at);
int pwo_remap(struct pwo_out *o, void *at);
int pwo_start(struct pwo_out *o);
uint64_t pwo_taken(struct pwo_out *o, uint64_t committed);
uint64_t pwo_wait(struct pwo_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int pwo_write(struct pwo_out *o, const void *p, size_t n);
int pwo_delay(struct pwo_out *o);
int pwo_driver_underruns(struct pwo_out *o);
void pwo_describe(const struct pwo_out *o, char *s, size_t n);
void pwo_close(struct pwo_out *o);

#endif
