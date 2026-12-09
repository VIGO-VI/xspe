/* pulse.h - the unix resolute's PulseAudio audio device (pulse.c): a playback stream of the asynchronous API, a
 * small target length, each period stored by the mixer into the server's memory. The calls keep pcmhost.h's
 * contracts for a host that keeps the ring.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No kit header here: tests/audio/pcm.c builds pulse.c alone.
 */
#ifndef XSPE_PULSE_H
#define XSPE_PULSE_H

#include <poll.h>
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
	unsigned frag;          /* the ring's period, bytes */
	unsigned frags;         /* the ring's periods: the stream's buffer (its target length) in whole periods */
	unsigned bytes;         /* frag * frags */
	unsigned tlength, minreq, prebuf, maxlength; /* the server's buffer, granted (bytes) */
	int started, stalled;
	void *cur;              /* the period begun: memory of the server's pool (pa_stream_begin_write) */
	uint64_t underruns;     /* the server's underflows (pa_stream_set_underflow_callback) */
	int ready;              /* the context's and the stream's state: 1 ready, -1 failed */
	char why[160];
};

int pulse_open(struct pulse_out *o, const char *dev, unsigned fmt, unsigned rate, unsigned period, unsigned periods);
int pulse_set_rate(struct pulse_out *o, unsigned rate);
void *pulse_begin(struct pulse_out *o, unsigned bytes);
int pulse_commit(struct pulse_out *o, unsigned bytes);
int pulse_start(struct pulse_out *o);
uint64_t pulse_taken(struct pulse_out *o, uint64_t committed);
uint64_t pulse_wait(struct pulse_out *o, uint64_t want, uint64_t committed, unsigned timeout_ms);
int pulse_write(struct pulse_out *o, const void *p, size_t n);
int pulse_delay(struct pulse_out *o);
/* the descriptors HOST-AUDIO-WAIT's wait blocks on, at most MAX, with their poll events: a frame loop may wait on
 * them with its other events (one kevent or poll, its own deadline), then ask taken() -> how many; 0: the wait is
 * a timer (the frames still to go at the rate) */
int pulse_wait_fds(struct pulse_out *o, struct pollfd *p, int max);
int pulse_driver_underruns(struct pulse_out *o);
void pulse_describe(const struct pulse_out *o, char *s, size_t n);
void pulse_close(struct pulse_out *o);

#endif
