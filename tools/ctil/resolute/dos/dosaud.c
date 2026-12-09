/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * dosaud.c - the DOS host's audio output (src/lib/audout.lisp's host-audio-*): a Gravis UltraSound when the
 * ULTRASND variable names one that answers (gushost.c), else a Sound Blaster by BLASTER (sbhost.c), else none
 * (sbhost.c says so). Chosen at the first call: a test of one variable in each call, nothing in the mixer's
 * loop (XSPE_AUDIO_HOST=pcm); or the build's card alone (gus, sb: XSPE_AUDIO_CARD 1, 2); or none (3). Each card's poll of the frames played also makes the real OPL's writes that are due (oplhost.c
 * fm_drain).
 *
 * A build whose audio host is a sound chip (XSPE_AUDIO_CHIP 1-3, cmake/dosplat.cmake) has no card: the ring is
 * synhost.c's, paced by the clock.
 */
#include <stdint.h>

#include "dos.h"
#include "dosaud.h"

static int card; /* 0 not chosen, 1 the GUS, 2 the Sound Blaster */
static int opened;

int dosaud_output(void) { return opened; }

#if XSPE_AUDIO_CHIP

uint32_t CTIL_N(host_audio_info)(uint32_t what) { return syn_audio_info(what); }

uint32_t CTIL_N(host_audio_open)(uint32_t ea, uint32_t rate)
{
	uint32_t r = syn_audio_open(ea, rate);
	opened = r != 0;
	return r;
}

uint64_t CTIL_N(host_audio_commit)(uint32_t ea, uint32_t frames, uint64_t end) { return syn_audio_commit(ea, frames, end); }
uint64_t CTIL_N(host_audio_played)(void) { return syn_audio_played(); }
uint64_t CTIL_N(host_audio_wait)(uint64_t frames) { return syn_audio_wait(frames); }

#elif XSPE_AUDIO_CARD == 3

/* XSPE_AUDIO_HOST=none: no output, no chip */
uint32_t CTIL_N(host_audio_info)(uint32_t what) { (void)what; return 0; }
uint32_t CTIL_N(host_audio_open)(uint32_t ea, uint32_t rate) { (void)ea, (void)rate; return 0; }
uint64_t CTIL_N(host_audio_commit)(uint32_t ea, uint32_t frames, uint64_t end) { (void)ea, (void)frames; return end; }
uint64_t CTIL_N(host_audio_played)(void) { return 0; }
uint64_t CTIL_N(host_audio_wait)(uint64_t frames) { return frames; }
uint32_t CTIL_N(host_synth_open)(uint32_t chip) { (void)chip; return 0; }
void CTIL_N(host_synth_write)(uint32_t reg, uint32_t val, uint64_t frame) { (void)reg, (void)val, (void)frame; }
uint32_t CTIL_N(host_synth_pending)(void) { return 0; }

#else

/* the card: XSPE_AUDIO_CARD 1 a GUS build, 2 a Sound Blaster build (only that card's file is in it), 0 the one
 * found */
#if XSPE_AUDIO_CARD == 1
#define PICK(g, s) (g)
#elif XSPE_AUDIO_CARD == 2
#define PICK(g, s) (s)
#else
#define PICK(g, s) (card == 1 ? (g) : (s))
#endif

static void choose(void)
{
	if (card)
		return;
#if XSPE_AUDIO_CARD == 1
	card = 1;
	if (gus_probe() != 0) {
		dos_puts(CTIL_NAME ": the build is for a Gravis UltraSound (XSPE_AUDIO_HOST=gus), and ULTRASND names none "
				   "that answers: no audio\n");
	}
#elif XSPE_AUDIO_CARD == 2
	card = 2;
#else
	card = gus_probe() == 0 ? 1 : 2;
#endif
}

uint32_t CTIL_N(host_audio_info)(uint32_t what)
{
	choose();
	return PICK(gus_audio_info(what), sb_audio_info(what));
}

uint32_t CTIL_N(host_audio_open)(uint32_t ea, uint32_t rate)
{
	uint32_t r;
	choose();
	r = PICK(gus_audio_open(ea, rate), sb_audio_open(ea, rate));
	opened = r != 0;
	return r;
}

uint64_t CTIL_N(host_audio_commit)(uint32_t ea, uint32_t frames, uint64_t end)
{
	choose();
	return PICK(gus_audio_commit(ea, frames, end), sb_audio_commit(ea, frames, end));
}

uint64_t CTIL_N(host_audio_played)(void)
{
	choose();
	return PICK(gus_audio_played(), sb_audio_played());
}

uint64_t CTIL_N(host_audio_wait)(uint64_t frames)
{
	choose();
	return PICK(gus_audio_wait(frames), sb_audio_wait(frames));
}

#endif
