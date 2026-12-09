/* pipewire.h - the unix resolute's PipeWire audio device (pipewire.c): a pw_stream asked for a small quantum, each
 * period stored by the mixer into a buffer of the stream dequeued for it. The calls keep pcmhost.h's contracts for a
 * host that keeps the ring.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No kit header here: tests/audio/pcm.c builds pipewire.c alone. The prefix is pwo_ (pw_ is PipeWire's).
 */
#ifndef XSPE_PIPEWIRE_H
#define XSPE_PIPEWIRE_H

#include <stdatomic.h>
#include <poll.h>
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
	unsigned frags;         /* the ring's periods: the stream's buffers less two (the graph's, the mixer's) */
	unsigned bytes;
	unsigned asked;         /* the buffers asked (SPA_PARAM_Buffers): the ring's periods and two */
	int started, stalled;
	int state;              /* pw_stream_state */
	int nbuf;               /* the stream's buffers (add_buffer less remove_buffer), on the loop's thread */
	void *cur;              /* the period begun: its pw_buffer, dequeued on the mixer's thread */
	uint8_t *cur_data;      /* that buffer's memory */
	_Atomic int active;          /* the stream was set active: a cycle with no buffer queued is an underrun */
	_Atomic uint64_t underruns;  /* cycles that found no buffer queued (the real-time process callback) */
	char why[160];
};

int pwo_open(struct pwo_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int pwo_set_rate(struct pwo_out *o, unsigned rate);
void *pwo_begin(struct pwo_out *o, unsigned bytes);
int pwo_commit(struct pwo_out *o, unsigned bytes);
int pwo_start(struct pwo_out *o);
uint64_t pwo_taken(struct pwo_out *o, uint64_t committed);
uint64_t pwo_wait(struct pwo_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int pwo_write(struct pwo_out *o, const void *p, size_t n);
int pwo_delay(struct pwo_out *o);
/* the descriptors HOST-AUDIO-WAIT's wait blocks on, at most MAX, with their poll events: a frame loop may wait on
 * them with its other events (one kevent or poll, its own deadline), then ask taken() -> how many; 0: the wait is
 * a timer (the frames still to go at the rate) */
int pwo_wait_fds(struct pwo_out *o, struct pollfd *p, int max);
int pwo_driver_underruns(struct pwo_out *o);
void pwo_describe(const struct pwo_out *o, char *s, size_t n);
void pwo_close(struct pwo_out *o);

#endif
