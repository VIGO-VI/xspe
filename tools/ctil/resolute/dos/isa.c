/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * isa.c - the DOS host's ISA layer: port I/O, delays, the PC's 8237 DMA pair, the 8259s' masks and EOIs.
 *
 * Shared by the host's ISA cards (sbhost.c: the Sound Blasters; later the GUS and an OPL). The program runs
 * in ring 3 with IOPL 3 under the loader (tools/dosload/README.md), so in/out need no system call. The DMA
 * buffer is the loader's X_DMABUF (64 KiB below 1 MiB, its virtual address 0x80000000 + its physical one).
 * The 8237's facts ([8237A], [PCAT-TR] in docs/refs.md): channels 0-3 move bytes (ports 00h-0Fh), 5-7 words
 * (C0h-DFh, their addresses and counts in words); a transfer does not cross a 64 KiB page (128 KiB for
 * words), and the page registers give bits 23:16, so the buffer is below 16 MiB.
 */
#include <stdint.h>

#include "dos.h"

void isa_outb(uint16_t port, uint8_t v) { __asm__ __volatile__("outb %0, %1" : : "a"(v), "Nd"(port)); }
uint8_t isa_inb(uint16_t port)
{
	uint8_t v;
	__asm__ __volatile__("inb %1, %0" : "=a"(v) : "Nd"(port));
	return v;
}

/* wait US microseconds by the loader's clock */
void isa_udelay(uint32_t us)
{
	static uint64_t hz;
	uint64_t t0 = dos_clock(), n;
	if (!hz)
		hz = (uint32_t)dos_sys(DOS_X_CLOCKHZ, 0, 0, 0, 0);
	n = hz * us / 1000000u + 1;
	while (dos_clock() - t0 < n)
		;
}

/* microseconds since an earlier dos_clock() value */
uint32_t isa_us_since(uint64_t t0)
{
	static uint64_t hz;
	if (!hz)
		hz = (uint32_t)dos_sys(DOS_X_CLOCKHZ, 0, 0, 0, 0);
	return (uint32_t)((dos_clock() - t0) * 1000000u / hz);
}

static const uint8_t dma_page[8] = {0x87, 0x83, 0x81, 0x82, 0x8F, 0x8B, 0x89, 0x8A};

/* channel CH (0-3, 5-7) over BYTES bytes at physical PHYS, from memory to the card, auto-initialised or not
 * -> 0, or -1: the block is not one the 8237 moves (above 16 MiB, across its page, odd for words) */
int isa_dma_start(unsigned ch, uint32_t phys, uint32_t bytes, int autoinit)
{
	unsigned w = ch >= 4;
	uint32_t page = w ? 0x20000u : 0x10000u;
	uint32_t count = w ? bytes / 2 - 1 : bytes - 1, addr = w ? (phys >> 1) & 0xFFFF : phys & 0xFFFF;
	unsigned c = ch & 3;
	if (ch == 4 || ch > 7 || bytes == 0 || phys + bytes > 0x1000000u || phys / page != (phys + bytes - 1) / page ||
	    (w && ((phys | bytes) & 1)))
		return -1;
	if (!w) {
		isa_outb(0x0A, (uint8_t)(4 | c));                       /* mask */
		isa_outb(0x0C, 0);                                       /* the byte pointer flip-flop */
		isa_outb(0x0B, (uint8_t)(0x48 | (autoinit ? 0x10 : 0) | c)); /* single, read (memory to card) */
		isa_outb((uint16_t)(c * 2), (uint8_t)addr);
		isa_outb((uint16_t)(c * 2), (uint8_t)(addr >> 8));
		isa_outb(dma_page[ch], (uint8_t)(phys >> 16));
		isa_outb((uint16_t)(c * 2 + 1), (uint8_t)count);
		isa_outb((uint16_t)(c * 2 + 1), (uint8_t)(count >> 8));
		isa_outb(0x0A, (uint8_t)c);                              /* unmask */
	} else {
		isa_outb(0xD4, (uint8_t)(4 | c));
		isa_outb(0xD8, 0);
		isa_outb(0xD6, (uint8_t)(0x48 | (autoinit ? 0x10 : 0) | c));
		isa_outb((uint16_t)(0xC0 + c * 4), (uint8_t)addr);
		isa_outb((uint16_t)(0xC0 + c * 4), (uint8_t)(addr >> 8));
		isa_outb(dma_page[ch], (uint8_t)((phys >> 16) & 0xFE));
		isa_outb((uint16_t)(0xC2 + c * 4), (uint8_t)count);
		isa_outb((uint16_t)(0xC2 + c * 4), (uint8_t)(count >> 8));
		isa_outb(0xD4, (uint8_t)c);
	}
	return 0;
}

void isa_dma_stop(unsigned ch)
{
	if (ch < 4)
		isa_outb(0x0A, (uint8_t)(4 | ch));
	else if (ch < 8)
		isa_outb(0xD4, (uint8_t)(4 | (ch & 3)));
}

/* the bytes channel CH has still to move in its block (its count register + 1, in bytes), read until two reads
 * agree (the count may move between its two bytes) */
uint32_t isa_dma_left(unsigned ch)
{
	unsigned w = ch >= 4, c = ch & 3;
	uint16_t port = w ? (uint16_t)(0xC2 + c * 4) : (uint16_t)(c * 2 + 1), ff = w ? 0xD8 : 0x0C;
	uint32_t a, b;
	int k;
	for (k = 0; k < 8; k++) {
		isa_outb(ff, 0);
		a = isa_inb(port);
		a |= (uint32_t)isa_inb(port) << 8;
		isa_outb(ff, 0);
		b = isa_inb(port);
		b |= (uint32_t)isa_inb(port) << 8;
		if (a == b || a - b == 1)
			break;
	}
	return ((b + 1) & 0xFFFF ? (b + 1) & 0xFFFF : 0x10000) << w;
}

/* the 8259s: IRQ's mask bit set or clear */
void isa_irq_mask(unsigned irq, int masked)
{
	uint16_t port = irq < 8 ? 0x21 : 0xA1;
	uint8_t bit = (uint8_t)(1u << (irq & 7)), m = isa_inb(port);
	isa_outb(port, masked ? (uint8_t)(m | bit) : (uint8_t)(m & ~bit));
}
