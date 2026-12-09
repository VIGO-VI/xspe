/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * sbhost.c - the DOS host's audio output on a Sound Blaster: the audio state's ring (src/lib/audout.lisp)
 * played by the card's auto-initialised DMA (docs/audio.md, "The Sound Blaster 16").
 *
 * The card is the BLASTER variable's (A base, I IRQ, D 8-bit DMA, H 16-bit DMA; [SB16HW] in docs/refs.md); its
 * DSP's version (E1h) chooses the mode:
 *
 *   4.xx (SB16)       16-bit signed stereo at 44100 Hz: 41h, then B6h (16-bit, auto-initialised, FIFO) with mode
 *                     30h (signed, stereo) on the H channel
 *   3.xx (SB Pro)     8-bit unsigned stereo: the mixer's 0Eh bit 1, the time constant of twice the rate, 48h then
 *                     90h (high-speed, auto-initialised) on the D channel: the time constant 234, 22727 Hz
 *   2.01 and up       8-bit unsigned mono at 43478 Hz (the time constant 233), high-speed auto-initialised
 *   1.xx              refused by name: no auto-initialised DMA (one 14h a block would need the IRQ)
 *
 * The DMA buffer is the loader's X_DMABUF; the ring is RING frames of it, PERIOD frames a period (the card
 * raises its IRQ at each), in the card's format (HOST-AUDIO-INFO 5: s16le, or u8 for an 8-bit card; 3: 1 channel
 * on a mono card). At HOST-AUDIO-OPEN the loader maps the DMA buffer's frames over the mixer's ring in guest
 * memory (X_DMAMAP), so the mixer writes the card's samples into the DMA buffer itself: no copy. (A loader
 * without X_DMAMAP: each committed period is copied in.)
 *
 * The Pro's stereo ([SB16HW], *unverified* until a real Pro is tested): before the stereo transfer, one byte of
 * silence by single-cycle DMA (14h, length 0), its end awaited, so that the ring's first byte goes to the left.
 *
 * The card paces the machine (HOST-AUDIO-INFO 6 is 1): with the ring full the mixer calls HOST-AUDIO-WAIT, which
 * waits until the card has played the frames asked. The IRQ stays masked at the 8259 (the loader has no
 * handler for it), so the host reads the DMA channel's count to know the frames played. The card starts at the
 * first wait: the ring full, the latency the ring's frames. If the card overtakes the mixer (the machine slower
 * than real time), it plays the ring's old frames again: the frames played are then counted as no more than the
 * frames committed, and the underrun counted.
 */
#include <stdint.h>
#include <string.h>

#include "dos.h"

void isa_outb(uint16_t port, uint8_t v);
uint8_t isa_inb(uint16_t port);
void isa_udelay(uint32_t us);
uint32_t isa_us_since(uint64_t t0);
int isa_dma_start(unsigned ch, uint32_t phys, uint32_t bytes, int autoinit);
void isa_dma_stop(unsigned ch);
uint32_t isa_dma_left(unsigned ch);
void isa_irq_mask(unsigned irq, int masked);

#define SB_RING 4096u   /* frames: 16 KiB at s16 stereo */
#define SB_PERIOD 1024u

static struct {
	int state; /* 0 not probed, 1 ready, 2 none, 3 playing */
	unsigned base, irq, dma, dma16, ver;
	unsigned mode; /* 16: s16 stereo; 2: u8 stereo; 1: u8 mono */
	unsigned ch, rate;
	uint8_t *buf;
	uint32_t phys, lastpos;
	int mapped; /* X_DMAMAP: the ring is the DMA buffer */
	int irqd; /* X_IRQ: the loader counts the card's IRQs */
	uint64_t played, end, underruns;
} sb;

static void say(const char *s)
{
	dos_puts(CTIL_NAME ": sb: ");
	dos_puts(s);
	dos_putc('\n');
}

static unsigned hexnum(const char *p) { unsigned v = 0; for (;; p++) { unsigned d = *p >= '0' && *p <= '9' ? (unsigned)(*p - '0') : *p >= 'A' && *p <= 'F' ? (unsigned)(*p - 'A' + 10) : *p >= 'a' && *p <= 'f' ? (unsigned)(*p - 'a' + 10) : 99; if (d > 15) return v; v = v * 16 + d; } }
static unsigned decnum(const char *p) { unsigned v = 0; while (*p >= '0' && *p <= '9') v = v * 10 + (unsigned)(*p++ - '0'); return v; }

static int dsp_write(uint8_t v)
{
	uint64_t t0 = dos_clock();
	while (isa_inb((uint16_t)(sb.base + 0xC)) & 0x80)
		if (isa_us_since(t0) > 10000)
			return -1;
	isa_outb((uint16_t)(sb.base + 0xC), v);
	return 0;
}

static int dsp_read(void)
{
	uint64_t t0 = dos_clock();
	while (!(isa_inb((uint16_t)(sb.base + 0xE)) & 0x80))
		if (isa_us_since(t0) > 10000)
			return -1;
	return isa_inb((uint16_t)(sb.base + 0xA));
}

static int dsp_reset(void)
{
	uint64_t t0;
	isa_outb((uint16_t)(sb.base + 6), 1);
	isa_udelay(3);
	isa_outb((uint16_t)(sb.base + 6), 0);
	t0 = dos_clock();
	while (isa_us_since(t0) < 100000)
		if ((isa_inb((uint16_t)(sb.base + 0xE)) & 0x80) && isa_inb((uint16_t)(sb.base + 0xA)) == 0xAA)
			return 0;
	return -1;
}

static void sb_stop(void)
{
	if (sb.state == 3) {
		dsp_reset(); /* ends high-speed and auto-initialised DMA alike */
		isa_dma_stop(sb.ch);
		if (sb.irqd) {
			if (dos_sys(DOS_X_IRQN, sb.irq, 0, 0, 0) == 0)
				say("the card's IRQ never came: is BLASTER's I its IRQ?");
			dos_sys(DOS_X_IRQ, sb.irq, 0xFFFFFFFFu, 0, 0), sb.irqd = 0;
		}
		sb.state = 1;
	}
}

static void sb_probe(void)
{
	const char *b = dos_getenv("BLASTER"), *p;
	uint32_t va;
	int hi, lo;
	sb.state = 2;
	if (!b)
		return;
	sb.base = 0x220, sb.irq = 5, sb.dma = 1, sb.dma16 = 5;
	for (p = b; *p; p++)
		if (p == b || p[-1] == ' ') {
			if (*p == 'A' || *p == 'a') sb.base = hexnum(p + 1);
			if (*p == 'I' || *p == 'i') sb.irq = decnum(p + 1);
			if (*p == 'D' || *p == 'd') sb.dma = decnum(p + 1);
			if (*p == 'H' || *p == 'h') sb.dma16 = decnum(p + 1);
		}
	if (dsp_reset() < 0) {
		say("no DSP answers at the BLASTER variable's base: no audio output");
		return;
	}
	dsp_write(0xE1);
	hi = dsp_read(), lo = dsp_read();
	if (hi < 0 || lo < 0) {
		say("the DSP gives no version: no audio output");
		return;
	}
	sb.ver = (unsigned)hi << 8 | (unsigned)lo;
	if (sb.ver < 0x200) {
		say("a DSP before 2.00 has no auto-initialised DMA: not described, no audio output");
		return;
	}
	va = (uint32_t)dos_sys(DOS_X_DMABUF, 0, 0, 0, 0);
	if (!va) {
		say("the loader gives no DMA buffer: no audio output");
		return;
	}
	sb.buf = (uint8_t *)(uintptr_t)va;
	sb.phys = va - 0x80000000u;
	if (sb.ver >= 0x400)
		sb.mode = 16, sb.ch = sb.dma16, sb.rate = 44100;
	else if (sb.ver >= 0x300)
		sb.mode = 2, sb.ch = sb.dma, sb.rate = 1000000u / (1000000u / 44100u) / 2; /* the time constant 234 */
	else
		sb.mode = 1, sb.ch = sb.dma, sb.rate = 1000000u / (256u - 233u);
	memset(sb.buf, sb.mode == 16 ? 0 : 0x80, 65536);
	sb.state = 1;
	dos_sys(DOS_X_ATEXIT, (uint32_t)(uintptr_t)sb_stop, 0, 0, 0);
}

static uint32_t frame_bytes(void) { return sb.mode == 16 ? 4 : sb.mode; } /* in the DMA buffer */

/* the Pro's stereo sync: one byte of silence (the DMA buffer's last byte, outside the ring) by 14h, its
 * terminal count awaited in the 8237's status (the IRQ is masked), the DSP's IRQ acknowledged */
static void pro_sync(void)
{
	uint32_t still = 0;
	sb.buf[0xFFFF] = 0x80;
	if (isa_dma_start(sb.ch, sb.phys + 0xFFFF, 1, 0) < 0)
		return;
	(void)isa_inb(0x08); /* (the status's terminal counts read clear) */
	dsp_write(0x14), dsp_write(0), dsp_write(0);
	while (!(isa_inb(0x08) & (1u << sb.ch)) && still++ < 1000000)
		;
	(void)isa_inb((uint16_t)(sb.base + 0xE));
}

static void sb_start(void)
{
	uint32_t bytes = SB_RING * frame_bytes(), block;
	isa_irq_mask(sb.irq, 1); /* (the sync byte's IRQ is not counted) */
	if (sb.mode == 2) {
		dsp_write(0xD1);
		dsp_write(0x40), dsp_write((uint8_t)(256u - 1000000u / 44100u));
		pro_sync();
	}
	if (isa_dma_start(sb.ch, sb.phys, bytes, 1) < 0) {
		say("the DMA buffer is not one the 8237 moves: no audio output");
		sb.state = 2;
		return;
	}
	if (sb.mode == 16) {
		block = SB_PERIOD * 2 - 1; /* samples */
		dsp_write(0x41), dsp_write((uint8_t)(sb.rate >> 8)), dsp_write((uint8_t)sb.rate);
		dsp_write(0xB6), dsp_write(0x30), dsp_write((uint8_t)block), dsp_write((uint8_t)(block >> 8));
	} else {
		block = SB_PERIOD * frame_bytes() - 1;
		dsp_write(0xD1); /* the speaker on */
		if (sb.mode == 2) {
			isa_outb((uint16_t)(sb.base + 4), 0x0E);
			isa_outb((uint16_t)(sb.base + 5), (uint8_t)(isa_inb((uint16_t)(sb.base + 5)) | 2));
			dsp_write(0x40), dsp_write((uint8_t)(256u - 1000000u / 44100u));
		} else {
			dsp_write(0x40), dsp_write(233);
		}
		dsp_write(0x48), dsp_write((uint8_t)block), dsp_write((uint8_t)(block >> 8));
		dsp_write(0x90);
	}
	sb.lastpos = 0;
	sb.state = 3;
	/* the card's IRQ, at each period's end: the loader acknowledges it (2xF for 16-bit DMA, 2xE for 8-bit) */
	sb.irqd = dos_sys(DOS_X_IRQ, sb.irq, (uint32_t)(sb.base + (sb.mode == 16 ? 0xF : 0xE)), 0, 0) == 0;
	if (!sb.irqd) {
		isa_irq_mask(sb.irq, 1);
		say("the loader does not give the card's IRQ (X_IRQ, IRQ 3-7 only): the DMA count paces");
	}
}

/* the frames the card has played, from its DMA channel's count */
static void sb_poll(void)
{
	uint32_t ring = SB_RING * frame_bytes(), left = isa_dma_left(sb.ch), pos;
	if (sb.state != 3)
		return;
	pos = (left >= ring ? 0 : ring - left) / frame_bytes();
	sb.played += (pos + SB_RING - sb.lastpos) % SB_RING;
	sb.lastpos = pos;
	if (sb.played > sb.end) {
		sb.underruns++;
		sb.played = sb.end;
	}
	/* the IRQ masked: its source acknowledged so the DSP's status stays clean */
	if (sb.irqd)
		return;
	if (sb.mode == 16)
		(void)isa_inb((uint16_t)(sb.base + 0xF));
	(void)isa_inb((uint16_t)(sb.base + 0xE));
}

uint32_t CTIL_N(host_audio_info)(uint32_t what)
{
	if (sb.state == 0)
		sb_probe();
	if (what == 3) /* the channels: a mono card's ring is mono */
		return sb.state != 2 && sb.mode == 1 ? 1 : 2;
	if (what == 5) /* the ring's format, a code of AUD-FORMAT: s16le, or u8 */
		return sb.state != 2 && sb.mode != 16 ? 3 : 0;
	if (what == 6) /* a card: it paces the machine */
		return sb.state != 2;
	if (what == 4) /* no resampling rule asked: the machine's own */
		return 255;
	return what == 0 ? (sb.state == 2 ? 48000 : sb.rate) : what == 1 ? SB_RING : what == 2 ? SB_PERIOD : what == 3 ? 2 : 0;
}

uint32_t CTIL_N(host_audio_open)(uint32_t ea, uint32_t rate)
{
	(void)rate;
	if (sb.state == 0)
		sb_probe();
	if (sb.state != 1)
		return 0;
	/* the ring's pages show the DMA buffer (the mixer's ring is on a 16 KiB boundary: stage-alloc-page) */
	sb.mapped = dos_sys(DOS_X_DMAMAP, (uint32_t)(uintptr_t)CTIL_MEM_PTR(ea), SB_RING * frame_bytes(), 0, 0) == 0;
	if (!sb.mapped)
		say("the loader does not map the DMA buffer (X_DMAMAP): each period is copied");
	return ea;
}

uint64_t CTIL_N(host_audio_commit)(uint32_t ea, uint32_t frames, uint64_t end)
{
	uint32_t at = (uint32_t)((end - frames) % SB_RING);
	if (sb.state != 1 && sb.state != 3)
		return end;
	if (!sb.mapped) /* the period is the card's samples already; a period never wraps the ring */
		memcpy(sb.buf + at * frame_bytes(), CTIL_MEM_PTR(ea), frames * frame_bytes());
	sb.end = end;
	sb_poll();
	return sb.played;
}

uint64_t CTIL_N(host_audio_played)(void)
{
	sb_poll();
	return sb.played;
}

uint64_t CTIL_N(host_audio_wait)(uint64_t frames)
{
	uint32_t still = 0, n, seen, left, was, spins = 0;
	uint64_t had;
	unsigned long fl;
	if (sb.state == 1)
		sb_start();
	/* wait until the card has played FRAMES: with X_IRQ, a period's end is the card's IRQ (counted by the loader,
	 * with IF set while waiting); else, or as the stall guard, the DMA count. A card whose DMA count stops moving
	 * (100000 reads of the same count) does not hang the run: the clock is not used, as the loader's PIT clock may
	 * step */
	sb_poll();
	if (sb.irqd) {
		__asm__ volatile("pushf; pop %0; sti" : "=r"(fl) : : "memory");
		seen = (uint32_t)dos_sys(DOS_X_IRQN, sb.irq, 0, 0, 0);
		was = isa_dma_left(sb.ch);
		while (sb.state == 3 && sb.played < frames && still < 100000) {
			n = (uint32_t)dos_sys(DOS_X_IRQN, sb.irq, 0, 0, 0);
			if (n != seen) {
				seen = n, still = 0;
				sb_poll();
				continue;
			}
			if (++spins % 64)
				continue;
			/* no IRQ for 64 reads of the count: the DMA count, as the stall guard (and a card on another IRQ
			 * than BLASTER's I still plays) */
			left = isa_dma_left(sb.ch);
			still = left == was ? still + 64 : 0;
			was = left;
			sb_poll();
		}
		if (!(fl & 0x200))
			__asm__ volatile("cli" : : : "memory");
		sb_poll();
		return sb.state == 3 ? sb.played : frames;
	}
	while (sb.state == 3 && sb.played < frames && still < 100000) {
		had = sb.played;
		sb_poll();
		still = sb.played == had ? still + 1 : 0;
	}
	return sb.state == 3 ? sb.played : frames;
}
