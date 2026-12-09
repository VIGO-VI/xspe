/* asioput.h - the ASIO host's store (asio.c): the mixer's frame written into the driver's buffers, in the driver's
 * sample format, one buffer a channel. Inline, with no Windows header, so the kit's C (win32.h) has it as the audio
 * state's HOST-AUDIO-STORE (src/lib/audout.lisp) with no call.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The sample types are ASIOSampleType's codes, from the Steinberg ASIO SDK 2.3.4's common/asio.h [ASIO-SDK]. Only
 * the little-endian (LSB) ones are taken: Windows' drivers give those, and every Windows CPU is little-endian, so
 * each store is one plain store of the host's own order.
 */
#ifndef XSPE_ASIOPUT_H
#define XSPE_ASIOPUT_H

#include <stdint.h>

/* ASIOSampleType (asio.h): the LSB ones; MSB n = LSB n - 16 */
#define ASIOST_INT16LSB 16
#define ASIOST_INT24LSB 17      /* packed 3 bytes; 20-bit data too */
#define ASIOST_INT32LSB 18
#define ASIOST_FLOAT32LSB 19    /* -1 to 1 */
#define ASIOST_FLOAT64LSB 20
#define ASIOST_INT32LSB16 24    /* 32-bit words, the sample in the low 16, 18, 20 or 24 bits */
#define ASIOST_INT32LSB18 25
#define ASIOST_INT32LSB20 26
#define ASIOST_INT32LSB24 27

/* the period being filled: the halves of the driver's buffers it goes to (asio.c moves them at each commit) */
struct asio_ring {
	void *cur[2];
	int32_t type[2];        /* each channel's ASIOST_ */
	uint32_t chans;         /* 2, or 1: a mono device, (L + R) / 2 floored, as the mixer's mono ring */
};

/* the s16 sample X as the type's sample I of the buffer at P. The integer types put X's 16 bits at the top of their
 * width (the low bits 0), the floats X / 32768: exact, both ways */
static inline void asio_put(void *p, uint32_t i, int32_t x, int32_t type)
{
	switch (type) {
	case ASIOST_INT16LSB: ((int16_t *)p)[i] = (int16_t)x; break;
	case ASIOST_INT24LSB: {
		uint8_t *b = (uint8_t *)p + 3u * i;
		uint32_t u = (uint32_t)x << 8;
		b[0] = (uint8_t)u;
		b[1] = (uint8_t)(u >> 8);
		b[2] = (uint8_t)(u >> 16);
		break;
	}
	case ASIOST_INT32LSB: ((int32_t *)p)[i] = (int32_t)((uint32_t)x << 16); break;
	case ASIOST_FLOAT32LSB: ((float *)p)[i] = (float)x * (1.0f / 32768.0f); break;
	case ASIOST_FLOAT64LSB: ((double *)p)[i] = (double)x * (1.0 / 32768.0); break;
	case ASIOST_INT32LSB16: ((int32_t *)p)[i] = x; break;
	case ASIOST_INT32LSB18: ((int32_t *)p)[i] = (int32_t)((uint32_t)x << 2); break;
	case ASIOST_INT32LSB20: ((int32_t *)p)[i] = (int32_t)((uint32_t)x << 4); break;
	default: ((int32_t *)p)[i] = (int32_t)((uint32_t)x << 8); break;   /* ASIOST_INT32LSB24: asio.c takes no other */
	}
}

/* the stereo frame L R (s16) as the period's frame I */
static inline void asio_ring_store(struct asio_ring *g, uint32_t i, int32_t l, int32_t r)
{
	if (g->chans == 1) {
		asio_put(g->cur[0], i, (l + r) >> 1, g->type[0]);
	} else {
		asio_put(g->cur[0], i, l, g->type[0]);
		asio_put(g->cur[1], i, r, g->type[1]);
	}
}

#endif
