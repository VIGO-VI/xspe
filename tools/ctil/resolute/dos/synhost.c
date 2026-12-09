/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * synhost.c - the DOS host's audio when the build's audio host is a sound chip (XSPE_AUDIO_HOST=opl2, opl3 or
 * speaker: XSPE_AUDIO_CHIP 2, 3 or 1, cmake/dosplat.cmake; docs/audio.md, "Synth hosts"). Nothing here in a
 * pcm build (XSPE_AUDIO_CHIP 0).
 *
 * The ring (host-audio-*, through dosaud.c) has no card behind it: the mixer's frames go to the synth's
 * analysis (src/lib/synth.lisp) and the ring only paces the machine, by the clock: 44100 frames a second from
 * the first wait (the ring full: the latency is the ring's 4096 frames, 93 ms). The frames played are the
 * clock's, never more than those committed (a machine slower than real time: the clock is moved on, as a card
 * that underruns). Each read of them makes the chip's writes that are due (fm_drain).
 *
 * The PC speaker (XSPE_AUDIO_CHIP 1, src/lib/synchip.lisp): the 8254's channel 2 in mode 3 (a square wave) at
 * 1193182 / divisor Hz, the speaker on with port 61h's bits 0 (the gate) and 1 (the data). Register 0 the
 * divisor (43h B6h, then 42h low, high), 1 on or off; the writes queued by frame as oplhost.c does. It is off
 * when the run ends. Every PC has one: it is not probed. The OPLs' writer is oplhost.c.
 */
#include <stdint.h>

#include "dos.h"
#include "dosaud.h"

#if XSPE_AUDIO_CHIP

#define SY_RATE 44100u
#define SY_RING 4096u
#define SY_PERIOD 1024u

static struct {
	int open, started;
	uint64_t t0, hz, committed, played;
} sy;

uint32_t syn_audio_info(uint32_t what)
{
	switch (what) {
	case 0: return SY_RATE;
	case 1: return SY_RING;
	case 2: return SY_PERIOD;
	case 3: return 2;
	case 4: return 255; /* no resampling rule asked: the machine's own */
	case 6: return 1;   /* it paces the machine */
	default: return 0;  /* 5: s16le (written by nobody) */
	}
}

uint32_t syn_audio_open(uint32_t ea, uint32_t rate)
{
	(void)rate;
	sy.hz = (uint32_t)dos_sys(DOS_X_CLOCKHZ, 0, 0, 0, 0);
	sy.open = sy.hz != 0;
	return sy.open ? ea : 0;
}

static void sy_poll(void)
{
	uint64_t now, f;
	if (!sy.started)
		return;
	now = dos_clock();
	f = (now - sy.t0) * SY_RATE / sy.hz;
	if (f > sy.committed) {
		/* the machine is behind: the clock moved on to the frames it has */
		sy.t0 = now - sy.committed * sy.hz / SY_RATE;
		f = sy.committed;
	}
	if (f > sy.played)
		sy.played = f;
	fm_drain(sy.played);
}

uint64_t syn_audio_commit(uint32_t ea, uint32_t frames, uint64_t end)
{
	(void)ea, (void)frames;
	sy.committed = end;
	sy_poll();
	return sy.played;
}

uint64_t syn_audio_played(void)
{
	sy_poll();
	return sy.played;
}

uint64_t syn_audio_wait(uint64_t frames)
{
	if (!sy.started) {
		sy.started = 1;
		sy.t0 = dos_clock();
	}
	sy_poll();
	while (sy.played < frames && sy.played < sy.committed)
		sy_poll();
	return sy.played;
}

#if XSPE_AUDIO_CHIP == 1

#define SP_QUEUE 1024u

static struct {
	int open;
	uint32_t head, n;
	uint16_t val[SP_QUEUE];
	uint8_t reg[SP_QUEUE];
	uint64_t at[SP_QUEUE];
} sp;

static void sp_write(uint32_t reg, uint32_t v)
{
	uint8_t g;
	if (reg == 0) {
		isa_outb(0x43, 0xB6); /* channel 2, low then high byte, mode 3, binary */
		isa_outb(0x42, (uint8_t)v);
		isa_outb(0x42, (uint8_t)(v >> 8));
	} else {
		g = isa_inb(0x61);
		isa_outb(0x61, (uint8_t)(v ? g | 3 : g & ~3));
	}
}

static void sp_stop(void) { sp_write(1, 0); }

uint32_t CTIL_N(host_synth_open)(uint32_t chip)
{
	if (chip != 1)
		return 0;
	if (!sp.open)
		dos_sys(DOS_X_ATEXIT, (uint32_t)(uintptr_t)sp_stop, 0, 0, 0);
	sp.head = sp.n = 0;
	sp_write(1, 0);
	sp_write(0, 0);
	sp.open = 1;
	return 1;
}

void fm_drain(uint64_t played)
{
	while (sp.n && sp.at[sp.head] <= played) {
		sp_write(sp.reg[sp.head], sp.val[sp.head]);
		sp.head = (sp.head + 1) % SP_QUEUE, sp.n--;
	}
}

void CTIL_N(host_synth_write)(uint32_t reg, uint32_t val, uint64_t frame)
{
	uint32_t i;
	if (!sp.open)
		return;
	if (!dosaud_output()) {
		sp_write(reg, val);
		return;
	}
	if (sp.n == SP_QUEUE) {
		sp_write(sp.reg[sp.head], sp.val[sp.head]);
		sp.head = (sp.head + 1) % SP_QUEUE, sp.n--;
	}
	i = (sp.head + sp.n) % SP_QUEUE;
	sp.reg[i] = (uint8_t)reg, sp.val[i] = (uint16_t)val, sp.at[i] = frame;
	sp.n++;
}

uint32_t CTIL_N(host_synth_pending)(void) { return sp.n; }

#endif
#endif
