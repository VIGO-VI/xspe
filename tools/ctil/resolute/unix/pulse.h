/* pulse.h - the unix resolute's PulseAudio audio device (pulse.c): a playback stream of the asynchronous API, a
 * small target length, the ring read where it is. The calls keep oss.h's contracts (pcmhost.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No kit header here: tests/audio/pcm.c builds pulse.c alone.
 */
#ifndef XSPE_PULSE_H
#define XSPE_PULSE_H

#include <stddef.h>
#include <stdint.h>

#define PULSE_FMT_S16LE 0
#define PULSE_FMT_S16BE 1
#define PULSE_FMT_S8 2      /* PulseAudio has no s8: s16le is granted */
#define PULSE_FMT_U8 3

struct pulse_out {
	void *ml;               /* pa_threaded_mainloop, NULL: closed */
	void *ctx;              /* pa_context */
	void *st;               /* pa_stream */
	char name[96];          /* the sink asked (KIT_AUDIO_DEV), or "" the default */
	char sink[96];          /* the sink the stream went to */
	unsigned rate, channels, fmt, bpf;
	unsigned frag;          /* the ring's period: the minimum request, bytes */
	unsigned frags;         /* 2: the server's buffer is the rest */
	unsigned bytes;
	unsigned tlength, minreq, prebuf, maxlength; /* the server's buffer, granted (bytes) */
	int mapped, started, stalled;
	const uint8_t *ring;
	uint8_t *own;
	uint64_t committed;     /* bytes the writer gave, in the host's count */
	uint64_t moved;         /* bytes written to the server (pa_stream_write) */
	int64_t shift;
	uint64_t underruns;     /* the server's underflows (pa_stream_set_underflow_callback) */
	int ready;              /* the context's and the stream's state: 1 ready, -1 failed */
	char why[160];
};

int pulse_open(struct pulse_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int pulse_set_rate(struct pulse_out *o, unsigned rate);
int pulse_map(struct pulse_out *o, void *at);
int pulse_remap(struct pulse_out *o, void *at);
int pulse_start(struct pulse_out *o);
uint64_t pulse_taken(struct pulse_out *o, uint64_t committed);
uint64_t pulse_wait(struct pulse_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int pulse_write(struct pulse_out *o, const void *p, size_t n);
int pulse_delay(struct pulse_out *o);
int pulse_driver_underruns(struct pulse_out *o);
void pulse_describe(const struct pulse_out *o, char *s, size_t n);
void pulse_close(struct pulse_out *o);

#endif
