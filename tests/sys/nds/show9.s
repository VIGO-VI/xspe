@ SPDX-License-Identifier: GPL-3.0-or-later
@ show9.s - nds_show's ARM9 program (mkcard.cmake), at 02000000h: our own code, no game content. It puts a picture
@ on each screen for the window tests (tests/window/screens.cmake): engine A on the top screen (POWCNT1 bit 15) in
@ display mode 2, VRAM bank A as the LCDC's, filled with a gradient (red x / 8, green y / 8, blue (x + y) / 16);
@ engine B on the bottom screen in display mode 1 with no layer, its backdrop (palette B's colour 0) magenta. Then
@ it waits.
        .syntax unified
        .arm
        .text
start:
        ldr     r10, =0x04000000
        ldr     r0, =0x8203             @ POWCNT1: the LCDs, engine A, engine B, A on the top screen
        ldr     r1, =0x304
        str     r0, [r10, r1]
        mov     r0, #0x80               @ VRAMCNT_A: on, MST 0 (the LCDC's)
        ldr     r1, =0x240
        strb    r0, [r10, r1]
        mov     r0, #0x00020000         @ DISPCNT A: display mode 2 (VRAM), bank A
        str     r0, [r10]
        mov     r0, #0x00010000         @ DISPCNT B: display mode 1, no layer: the backdrop
        ldr     r1, =0x1000
        str     r0, [r10, r1]
        ldr     r0, =0x05000400         @ palette B's colour 0: magenta (BGR555 7C1Fh)
        ldr     r1, =0x7C1F
        strh    r1, [r0]
        ldr     r0, =0x06800000         @ bank A, 256 x 192 BGR555
        mov     r2, #0                  @ y
1:      mov     r1, #0                  @ x
2:      mov     r3, r1, lsr #3
        mov     r4, r2, lsr #3
        orr     r3, r3, r4, lsl #5
        add     r4, r1, r2
        mov     r4, r4, lsr #4
        and     r4, r4, #31
        orr     r3, r3, r4, lsl #10
        strh    r3, [r0], #2
        add     r1, r1, #1
        cmp     r1, #256
        blt     2b
        add     r2, r2, #1
        cmp     r2, #192
        blt     1b
3:      b       3b
        .ltorg
