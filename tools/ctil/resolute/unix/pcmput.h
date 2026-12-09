/* pcmput.h - the store of a unix audio host that keeps the ring (ALSA, PulseAudio, PipeWire: the switch audio-store;
 * src/lib/audout.lisp, docs/audio.md "Hosts"): the mixer's frame written into the period's buffer the host began (its
 * place in ALSA's buffer, the server's memory, the stream's buffer), in the device's format, interleaved. Inline,
 * with no library header, so the kit's C (unix.h) has it as HOST-AUDIO-STORE with no call; tests/audio/pcm.c uses it
 * too.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#ifndef XSPE_PCMPUT_H
#define XSPE_PCMPUT_H

#include <stdint.h>

/* the period being filled */
struct pcm_put {
	uint8_t *cur;           /* its buffer (never NULL once open: the resolute's own when the device has none) */
	uint32_t fmt;           /* the device's samples: a code of AUD-FORMAT (0 s16le, 1 s16be, 2 s8, 3 u8) */
};

/* the stereo frame L R (s16) as frame I of the period, in the format: the 8-bit ones are the sample's high byte,
 * floored (core's AUD-S16-S8 and AUD-S16-U8: x >> 8, and + 128) */
static inline void pcm_put_store(const struct pcm_put *g, uint32_t i, int32_t l, int32_t r)
{
	uint8_t *p;
	switch (g->fmt) {
	case 0:
		p = g->cur + 4u * i;
		p[0] = (uint8_t)l;
		p[1] = (uint8_t)((uint32_t)l >> 8);
		p[2] = (uint8_t)r;
		p[3] = (uint8_t)((uint32_t)r >> 8);
		break;
	case 1:
		p = g->cur + 4u * i;
		p[0] = (uint8_t)((uint32_t)l >> 8);
		p[1] = (uint8_t)l;
		p[2] = (uint8_t)((uint32_t)r >> 8);
		p[3] = (uint8_t)r;
		break;
	case 2:
		p = g->cur + 2u * i;
		p[0] = (uint8_t)(l >> 8);
		p[1] = (uint8_t)(r >> 8);
		break;
	default:
		p = g->cur + 2u * i;
		p[0] = (uint8_t)((l >> 8) + 128);
		p[1] = (uint8_t)((r >> 8) + 128);
		break;
	}
}

#endif
