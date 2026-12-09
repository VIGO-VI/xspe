// alu.s - ALU, multiply, shift and saturating instructions; USR's sticky OVF.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = #-7; r1 = #300; r2 = ##0x7fffff00 }
	{ r3 = add(r0, r1); r4 = sub(r0, r1); r5 = mpyi(r0, r1) }
	{ r6 = #0x100 }
	{ r6 = add(r2, r6):sat }
	{ r7 = asl(r1, #3); r8 = asr(r0, #1) }
	{ r9 = lsr(r0, #4) }
	{ r11:10 = mpy(r2, r1); r12 = and(r0, #0xf0) }
	{ r13 = combine(r1.l, r0.h); r14 = sxtb(r1); r15 = zxth(r0) }
	{ p0 = cmp.gt(r1, r0); p1 = cmp.gtu(r1, r0); p2 = cmp.eq(r0, #-7) }
	{ r16 = mux(p0, r1, r0); r17 = mux(p1, #5, #9) }
	{ r18 = p3:0 }
	{ r19 = ct0(r1); r20 = cl0(r0) }
	{ r21 = popcount(r11:10) }
	{ r23:22 = vaddh(r11:10, r1:0); r25 = max(r0, r1) }
	{ r24 = abs(r0) }
	{ r26 = brev(r1); r28 = extractu(r0, #5, #3) }
	{ r27 = r0 }
	{ r27 = insert(r1, #4, #8) }
	{ r30 = usr }
1:	jump 1b
