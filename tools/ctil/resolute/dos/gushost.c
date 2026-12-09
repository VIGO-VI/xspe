/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * gushost.c - the DOS host's audio output on a Gravis UltraSound (the classic GF1): the audio state's ring
 * (src/lib/audout.lisp) played by GF1 voices from the card's DRAM (docs/audio.md, "The Gravis UltraSound").
 *
 * The card is the ULTRASND variable's: "base,play DMA,record DMA,GF1 IRQ,MIDI IRQ" (base in hex). The register
 * numbers, bits, the IRQ and DMA latches and the order of the reset are [GUS-SDK]'s (INCS/GF1HWARE.H,
 * SOURCE/INIT.C UltraSetInterface, SOURCE/RESET.C UltraReset, SOURCE/VARS.C the latch tables,
 * SOURCE/DMADRAM.C and DMA.C the DRAM DMA, SOURCE/ROCK.C convert_to_16bit, SOURCE/VOCSTART.C ADDR_HIGH/LOW).
 *
 * 14 active voices: the GF1 plays at 617400 / 14 = 44100 Hz ([GUS-SDK] ULTRAWRD.DOC 2.x, the table of rates).
 * The ring is RING frames of s16le stereo, as the mixer writes it (HOST-AUDIO-INFO 5: s16le), at DRAM 0. Two
 * 16-bit looping voices play it: voice 0 from sample 0, voice 1 from sample 1, both with the frequency control
 * 2.0 (0800h), so each takes every other sample, its own channel's, panned hard left (0) and hard right (15).
 * At an integer frequency control the GF1 takes the samples themselves, not interpolated ([GUS-SDK] ULTRAWRD.DOC
 * 1.x, the accumulator's fraction; [86BOX] snd_gus.c interpolates only below 1.0). Voice 2, silent (volume 0),
 * loops over one period at 1.0 with its wave IRQ: the card's IRQ at each period's end, the IRQ that paces.
 *
 * The ISA DMA buffer is the loader's X_DMABUF, mapped over the mixer's ring (X_DMAMAP: the mixer writes it
 * there, no copy); each committed period goes to the card's DRAM by the GF1's DMA (41h, 42h) from the 8237,
 * single-cycle: the card's own copy, not the CPU's.
 *
 * The card paces the machine (HOST-AUDIO-INFO 6 is 1): the loader's X_IRQ opens the GF1's IRQ, and its stub
 * reads register 8Fh (writes 8Fh to 3X3, reads 3X5), which clears the voice's wave IRQ ([GUS-SDK] ULTRAWRD.DOC
 * 2.6.2.x). HOST-AUDIO-WAIT waits for the count to move, then reads voice 0's accumulator (8Ah, 8Bh) for the
 * frames played; with the IRQs off around each access, as the stub writes the register select. The voices
 * start at the first wait, the ring full. If the card overtakes the mixer it plays the ring's old frames again:
 * the frames played are counted as no more than the frames committed, and the underrun counted.
 */
#include <stdint.h>
#include <string.h>

#include "dos.h"
#include "dosaud.h"

#define GUS_RING 4096u   /* frames: 16 KiB at s16 stereo */
#define GUS_PERIOD 1024u
#define GUS_VOICES 14u   /* 617400 / 14 = 44100 Hz */

static struct {
	int state; /* 0 not probed, 1 ready, 2 none, 3 playing */
	unsigned base, dma, adc, irq, midi, ch;
	uint8_t *buf;
	uint32_t phys, lastpos, dmalen;
	int mapped, irqd;
	uint64_t played, end, underruns;
} g;

static void say(const char *s)
{
	dos_puts(CTIL_NAME ": gus: ");
	dos_puts(s);
	dos_putc('\n');
}

static unsigned field(const char **p, int hex)
{
	unsigned v = 0, d;
	for (;; (*p)++) {
		char c = **p;
		d = c >= '0' && c <= '9' ? (unsigned)(c - '0') : hex && c >= 'A' && c <= 'F' ? (unsigned)(c - 'A' + 10) :
		    hex && c >= 'a' && c <= 'f' ? (unsigned)(c - 'a' + 10) : 99;
		if (d > 15)
			break;
		v = v * (hex ? 16u : 10u) + d;
	}
	while (**p == ',' || **p == ' ')
		(*p)++;
	return v;
}

/* the GF1's registers: 3X2 the voice, 3X3 the register, 3X4/3X5 its data (a 16-bit one low then high) */
static void voice(unsigned v) { isa_outb((uint16_t)(g.base + 0x102), (uint8_t)v); }
static void w8(uint8_t r, uint8_t v) { isa_outb((uint16_t)(g.base + 0x103), r); isa_outb((uint16_t)(g.base + 0x105), v); }
static void w16(uint8_t r, uint16_t v)
{
	isa_outb((uint16_t)(g.base + 0x103), r);
	isa_outb((uint16_t)(g.base + 0x104), (uint8_t)v);
	isa_outb((uint16_t)(g.base + 0x105), (uint8_t)(v >> 8));
}
static uint8_t r8(uint8_t r) { isa_outb((uint16_t)(g.base + 0x103), r); return isa_inb((uint16_t)(g.base + 0x105)); }
static uint16_t r16(uint8_t r)
{
	uint16_t lo;
	isa_outb((uint16_t)(g.base + 0x103), r);
	lo = isa_inb((uint16_t)(g.base + 0x104));
	return (uint16_t)(lo | (uint16_t)isa_inb((uint16_t)(g.base + 0x105)) << 8);
}
/* DRAM by the CPU: 43h the address's low 16 bits, 44h its high 4, 3X7 the byte */
static void dram_at(uint32_t a) { w16(0x43, (uint16_t)a); w8(0x44, (uint8_t)((a >> 16) & 0x0F)); }
static void poke(uint32_t a, uint8_t v) { dram_at(a); isa_outb((uint16_t)(g.base + 0x107), v); }
static uint8_t peek(uint32_t a) { dram_at(a); return isa_inb((uint16_t)(g.base + 0x107)); }
static void gdelay(void) { isa_udelay(10); } /* [GUS-SDK] RESET.C: 4.8 us or more */

static unsigned long irqs_off(void)
{
	unsigned long fl;
	__asm__ volatile("pushf; pop %0; cli" : "=r"(fl) : : "memory");
	return fl;
}
static void irqs_back(unsigned long fl)
{
	if (fl & 0x200)
		__asm__ volatile("sti" : : : "memory");
}

/* a voice's address registers: ADDR_HIGH (bits 19:7 of the address) and ADDR_LOW (6:0 at 15:9) */
static void addr(uint8_t hi, uint32_t a) { w16(hi, (uint16_t)((a >> 7) & 0x1FFF)); w16((uint8_t)(hi + 1), (uint16_t)((a & 0x7F) << 9)); }

/* the GF1's latches by IRQ and by DMA channel: [GUS-SDK] SOURCE/VARS.C _gf1_irq, _gf1_dma (0: not one) */
static const uint8_t irq_latch[16] = {0, 0, 1, 3, 0, 2, 0, 4, 0, 0, 0, 5, 6, 0, 0, 7};
static const uint8_t dma_latch[8] = {0, 1, 0, 2, 0, 3, 4, 5};

/* [GUS-SDK] SOURCE/ROCK.C convert_to_16bit: a byte address as a 16-bit DMA channel or voice sees it */
static uint32_t to16(uint32_t a) { return ((a >> 1) & 0x1FFFF) | (a & 0xC0000); }

/* -> 0: a GUS answers at ULTRASND's base, reset and set up (14 voices, the latches); -1: none */
int gus_probe(void)
{
	const char *p = dos_getenv("ULTRASND");
	uint8_t irqc, dmac, mix = 0x09; /* 2X0: line in off (bit 0), output on (bit 1 clear), the IRQ on (bit 3) */
	uint32_t va;
	unsigned v, k;
	if (g.state)
		return g.state == 2 ? -1 : 0;
	g.state = 2;
	if (!p)
		return -1;
	g.base = field(&p, 1), g.dma = field(&p, 0), g.adc = field(&p, 0), g.irq = field(&p, 0), g.midi = field(&p, 0);
	if (g.dma > 7 || g.adc > 7 || g.irq > 15 || g.midi > 15 || !dma_latch[g.dma] || !irq_latch[g.irq]) {
		say("ULTRASND names a DMA channel or an IRQ the GF1 has no latch for: no audio output on it");
		return -1;
	}
	/* the reset ([GUS-SDK] RESET.C): 4Ch 0, then 1 */
	w8(0x4C, 0);
	for (k = 0; k < 10; k++)
		gdelay();
	w8(0x4C, 1);
	for (k = 0; k < 10; k++)
		gdelay();
	poke(0, 0xAA), poke(1, 0x55);
	if (peek(0) != 0xAA || peek(1) != 0x55) {
		say("no GF1 DRAM answers at ULTRASND's base: no audio output on it");
		return -1;
	}
	va = (uint32_t)dos_sys(DOS_X_DMABUF, 0, 0, 0, 0);
	if (!va) {
		say("the loader gives no DMA buffer: no audio output on it");
		return -1;
	}
	g.buf = (uint8_t *)(uintptr_t)va;
	g.phys = va - 0x80000000u;
	g.ch = g.dma;
	memset(g.buf, 0, 65536);
	/* the latches ([GUS-SDK] INIT.C UltraSetInterface): DMA through 2XB with 2X0 bit 6 clear, the IRQs with it
	 * set; one channel for both directions is bit 6 of the DMA latch, one IRQ for both bit 6 of the IRQ latch */
	dmac = (uint8_t)(dma_latch[g.dma] | (g.adc == g.dma ? 0x40 : (dma_latch[g.adc] << 3)));
	irqc = (uint8_t)(irq_latch[g.irq] | (g.midi == g.irq ? 0x40 : (irq_latch[g.midi] << 3)));
	isa_outb((uint16_t)(g.base + 0x0F), 5);
	isa_outb((uint16_t)g.base, mix);
	isa_outb((uint16_t)(g.base + 0x0B), 0);
	isa_outb((uint16_t)(g.base + 0x0F), 0);
	for (k = 0; k < 2; k++) {
		isa_outb((uint16_t)g.base, mix);
		isa_outb((uint16_t)(g.base + 0x0B), (uint8_t)(dmac | (k ? 0 : 0x80)));
		isa_outb((uint16_t)g.base, (uint8_t)(mix | 0x40));
		isa_outb((uint16_t)(g.base + 0x0B), irqc);
	}
	voice(0);
	isa_outb((uint16_t)g.base, mix);
	voice(0);
	/* the GF1's state ([GUS-SDK] RESET.C UltraReset): DMA, timers, sampling off; the voices; each voice
	 * stopped, its volume 0, centred */
	w8(0x41, 0), w8(0x45, 0), w8(0x49, 0);
	w8(0x0E, (uint8_t)((GUS_VOICES - 1) | 0xC0));
	(void)isa_inb((uint16_t)(g.base + 6)), (void)r8(0x41), (void)r8(0x49), (void)r8(0x8F);
	for (v = 0; v < GUS_VOICES; v++) {
		voice(v);
		w8(0x00, 0x03), w8(0x0D, 0x03);
		gdelay();
		w16(0x01, 0x0400);
		addr(0x02, 0), addr(0x04, 0), addr(0x0A, 0);
		w8(0x06, 0x01), w8(0x07, 0x10), w8(0x08, 0xE0);
		w16(0x09, 0);
		w8(0x0C, 0x07);
	}
	(void)isa_inb((uint16_t)(g.base + 6)), (void)r8(0x41), (void)r8(0x49), (void)r8(0x8F);
	w8(0x4C, 0x07); /* running, the DACs on, the GF1's IRQs on */
	g.state = 1;
	return 0;
}

static void gus_stop(void)
{
	unsigned v;
	if (g.state != 3)
		return;
	for (v = 0; v < 3; v++)
		voice(v), w8(0x00, 0x03);
	w8(0x41, 0);
	isa_dma_stop(g.ch);
	if (g.irqd)
		dos_sys(DOS_X_IRQ, g.irq, 0xFFFFFFFFu, 0, 0), g.irqd = 0;
	w8(0x4C, 0x01);
	g.state = 1;
}

/* the last period's DMA to DRAM ended (the 8237's count past its end), its GF1 status read clear */
static void dma_wait(void)
{
	uint32_t still = 0;
	if (!g.dmalen)
		return;
	unsigned long fl;
	while (isa_dma_left(g.ch) <= g.dmalen && still++ < 1000000)
		;
	fl = irqs_off(); /* (the IRQ stub writes the register select) */
	(void)r8(0x41);
	irqs_back(fl);
	g.dmalen = 0;
}

/* the frames played, from voice 0's accumulator: its sample over 2. The accumulator moves between the reads of
 * its two halves: when its high half changed after the low half was read, the low half is read again (else a
 * carry into the high half between the reads reads 128 samples back, which the ring's difference counts as
 * nearly a ring played: the machine then ran ahead of the card, the flake of dos_gusout's "paced 0"). A place
 * behind the last (a read the card has not passed yet) counts as none played. */
static void gus_poll(void)
{
	unsigned long fl;
	uint32_t hi, lo, hi2, pos, d;
	if (g.state != 3)
		return;
	fl = irqs_off();
	voice(0);
	hi = r16(0x8A), lo = r16(0x8B), hi2 = r16(0x8A);
	if (hi2 != hi)
		hi = hi2, lo = r16(0x8B);
	irqs_back(fl);
	pos = ((((hi & 0x1FFF) << 7) | ((lo >> 9) & 0x7F)) / 2) % GUS_RING;
	d = (pos + GUS_RING - g.lastpos) % GUS_RING;
	if (d > GUS_RING - GUS_PERIOD / 4)
		return; /* behind the last place: the card has not moved on */
	g.played += d;
	g.lastpos = pos;
	if (g.played > g.end) {
		g.underruns++;
		g.played = g.end;
	}
	fm_drain(g.played);
}

static void gus_start(void)
{
	static const struct { uint32_t start, end; uint16_t fc, vol; uint8_t pan, ctl; } vs[3] = {
		{0, GUS_RING * 2, 0x0800, 0xFFF0, 0, 0x0C},           /* left: 16-bit, looped, every other sample */
		{1, GUS_RING * 2 + 1, 0x0800, 0xFFF0, 15, 0x0C},      /* right */
		{0, GUS_PERIOD, 0x0400, 0, 7, 0x2C},                  /* the period's clock: silent, its wave IRQ */
	};
	unsigned v, k;
	dma_wait();
	for (v = 0; v < 3; v++) {
		voice(v);
		w8(0x00, 0x03);
		w16(0x01, vs[v].fc);
		addr(0x02, vs[v].start), addr(0x04, vs[v].end), addr(0x0A, vs[v].start);
		w16(0x09, vs[v].vol);
		w8(0x0C, vs[v].pan);
		w8(0x0D, 0x03);
	}
	(void)r8(0x8F);
	/* the voices on, close together; twice, as [GUS-SDK] VOL0RAMP.C writes a control register */
	for (k = 0; k < 2; k++) {
		for (v = 0; v < 3; v++)
			voice(v), w8(0x00, vs[v].ctl);
		gdelay();
	}
	g.lastpos = 0;
	g.state = 3;
	g.irqd = dos_sys(DOS_X_IRQ, g.irq, (uint32_t)(g.base + 0x105), (uint32_t)(g.base + 0x103) | 0x8Fu << 16, 0) == 0;
	if (!g.irqd)
		say("the loader does not give the GF1's IRQ (X_IRQ, IRQ 3-7 only): voice 0's place paces");
}

uint32_t gus_audio_info(uint32_t what)
{
	switch (what) {
	case 0: return 617400u / GUS_VOICES;
	case 1: return GUS_RING;
	case 2: return GUS_PERIOD;
	case 3: return 2;
	case 4: return 255; /* no resampling rule asked: the machine's own */
	case 5: return 0;   /* s16le */
	case 6: return 1;   /* the card paces */
	default: return 0;
	}
}

uint32_t gus_audio_open(uint32_t ea, uint32_t rate)
{
	(void)rate;
	if (g.state != 1)
		return 0;
	g.mapped = dos_sys(DOS_X_DMAMAP, (uint32_t)(uintptr_t)CTIL_MEM_PTR(ea), GUS_RING * 4, 0, 0) == 0;
	if (!g.mapped)
		say("the loader does not map the DMA buffer (X_DMAMAP): each period is copied");
	dos_sys(DOS_X_ATEXIT, (uint32_t)(uintptr_t)gus_stop, 0, 0, 0);
	return ea;
}

/* the period into DRAM at its place in the ring: the 8237 single-cycle from the DMA buffer, the GF1's DMA
 * ([GUS-SDK] DMADRAM.C: 42h the DRAM address / 16, of the 16-bit view for a 16-bit channel; DMA.C: 41h on,
 * the fastest rate, bit 2 a 16-bit channel; bit 6 16-bit data, bit 7 clear: the samples signed already) */
uint64_t gus_audio_commit(uint32_t ea, uint32_t frames, uint64_t end)
{
	uint32_t at = (uint32_t)((end - frames) % GUS_RING) * 4, n = frames * 4;
	unsigned long fl;
	if (g.state != 1 && g.state != 3)
		return end;
	if (!g.mapped)
		memcpy(g.buf + at, CTIL_MEM_PTR(ea), n);
	dma_wait();
	if (isa_dma_start(g.ch, g.phys + at, n, 0) == 0) {
		fl = irqs_off();
		w16(0x42, (uint16_t)((g.ch >= 4 ? to16(at) : at) >> 4));
		w8(0x41, (uint8_t)(0x01 | 0x40 | (g.ch >= 4 ? 0x04 : 0)));
		irqs_back(fl);
		g.dmalen = n;
	}
	g.end = end;
	gus_poll();
	return g.played; /* 0 until the first wait starts the voices */
}

uint64_t gus_audio_played(void)
{
	gus_poll();
	return g.played;
}

uint64_t gus_audio_wait(uint64_t frames)
{
	uint32_t still = 0, n, seen = 0, spins = 0;
	uint64_t had;
	unsigned long fl;
	if (g.state == 1)
		gus_start();
	/* as sbhost.c: the IRQ count moving wakes the wait; every 64 reads without one, voice 0's place (the stall
	 * guard: 100000 reads with no frame played end the wait) */
	gus_poll();
	if (g.irqd) {
		__asm__ volatile("pushf; pop %0; sti" : "=r"(fl) : : "memory");
		seen = (uint32_t)dos_sys(DOS_X_IRQN, g.irq, 0, 0, 0);
	} else {
		fl = 0x200;
	}
	while (g.state == 3 && g.played < frames && still < 100000) {
		if (g.irqd) {
			n = (uint32_t)dos_sys(DOS_X_IRQN, g.irq, 0, 0, 0);
			if (n != seen) {
				seen = n, still = 0;
				gus_poll();
				continue;
			}
			if (++spins % 64)
				continue;
		}
		had = g.played;
		gus_poll();
		still = g.played == had ? still + (g.irqd ? 64 : 1) : 0;
	}
	if (!(fl & 0x200))
		__asm__ volatile("cli" : : : "memory");
	return g.state == 3 ? g.played : frames;
}
