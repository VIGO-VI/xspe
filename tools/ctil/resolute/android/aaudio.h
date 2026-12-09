/* aaudio.h - the android audio host (aaudio.c): an AAudio stream, low latency and exclusive, the ring read where it is
 * by its data callback. The calls keep oss.h's contracts (tools/ctil/resolute/unix/pcmhost.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No kit header here: tests/android builds aaudio.c alone. The prefix is aao_ (AAudio's own is AAudio).
 */
#ifndef XSPE_AAUDIO_H
#define XSPE_AAUDIO_H

#include <stdatomic.h>
#include <stddef.h>
#include <stdint.h>

#define AAO_FMT_S16LE 0

struct aao_out {
	void *stream;           /* AAudioStream, NULL: closed */
	unsigned rate, channels, fmt, bpf;
	unsigned frag;          /* the ring's period: the stream's burst, bytes */
	unsigned frags;         /* the ring's periods */
	unsigned bytes;
	unsigned burst;         /* AAudioStream_getFramesPerBurst */
	unsigned buffer;        /* the stream's buffer size in frames (two bursts asked) */
	int exclusive;          /* the stream is exclusive: AAudio's MMAP path, the DSP's buffer (API 27) */
	int low_latency;        /* the performance mode granted is LOW_LATENCY */
	int mapped, started, stalled;
	const uint8_t *ring;
	uint8_t *own;
	_Atomic uint64_t committed;  /* bytes the writer gave, in the host's count (the callback reads it) */
	_Atomic uint64_t played;     /* bytes the callback took from the ring */
	_Atomic uint64_t underruns;  /* callbacks that found fewer frames than AAudio asked for */
	_Atomic int lost;            /* the error callback: the device went away */
	int64_t shift;
	char why[160];
};

int aao_open(struct aao_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int aao_set_rate(struct aao_out *o, unsigned rate);
int aao_map(struct aao_out *o, void *at);
int aao_remap(struct aao_out *o, void *at);
int aao_start(struct aao_out *o);
uint64_t aao_taken(struct aao_out *o, uint64_t committed);
uint64_t aao_wait(struct aao_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int aao_write(struct aao_out *o, const void *p, size_t n);
int aao_delay(struct aao_out *o);
int aao_driver_underruns(struct aao_out *o);
void aao_describe(const struct aao_out *o, char *s, size_t n);
void aao_close(struct aao_out *o);

#endif
