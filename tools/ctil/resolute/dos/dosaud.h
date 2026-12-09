/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * dosaud.h - the DOS host's audio outputs (dosaud.c chooses one): the ISA helpers (isa.c) and each card's
 * host-audio-* (sbhost.c, gushost.c; synhost.c the clock-paced ring of a chip's build), as src/lib/audout.lisp's defhosts have them.
 */
#ifndef DOSAUD_H
#define DOSAUD_H
#include <stdint.h>

void isa_outb(uint16_t port, uint8_t v);
uint8_t isa_inb(uint16_t port);
void isa_udelay(uint32_t us);
uint32_t isa_us_since(uint64_t t0);
int isa_dma_start(unsigned ch, uint32_t phys, uint32_t bytes, int autoinit);
void isa_dma_stop(unsigned ch);
uint32_t isa_dma_left(unsigned ch);
void isa_irq_mask(unsigned irq, int masked);

uint32_t sb_audio_info(uint32_t what);
uint32_t sb_audio_open(uint32_t ea, uint32_t rate);
uint64_t sb_audio_commit(uint32_t ea, uint32_t frames, uint64_t end);
uint64_t sb_audio_played(void);
uint64_t sb_audio_wait(uint64_t frames);

int gus_probe(void);
uint32_t gus_audio_info(uint32_t what);
uint32_t gus_audio_open(uint32_t ea, uint32_t rate);
uint64_t gus_audio_commit(uint32_t ea, uint32_t frames, uint64_t end);
uint64_t gus_audio_played(void);
uint64_t gus_audio_wait(uint64_t frames);

uint32_t syn_audio_info(uint32_t what);
uint32_t syn_audio_open(uint32_t ea, uint32_t rate);
uint64_t syn_audio_commit(uint32_t ea, uint32_t frames, uint64_t end);
uint64_t syn_audio_played(void);
uint64_t syn_audio_wait(uint64_t frames);

/* dosaud.c: 1 once a card's output is open; oplhost.c: the FM writes whose frame is played, made */
int dosaud_output(void);
void fm_drain(uint64_t played);

#endif
