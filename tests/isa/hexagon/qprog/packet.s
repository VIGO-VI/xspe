// packet.s - packet semantics: reads before writes, .new registers and
// predicates, .new stores, two stores, compare-and-jump, branch order.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = #11; r1 = #22; r10 = ##buf }
	{ r0 = r1; r1 = r0 }
	{ r2 = add(r0, #1); memw(r10 + #0) = r2.new }
	{ p0 = cmp.eq(r0, #22); if (p0.new) r3 = #33; if (!p0.new) r4 = #44 }
	{ memw(r10 + #4) = r0; memw(r10 + #8) = r1 }
	{ r5 = memw(r10 + #0); r6 = memw(r10 + #4) }
	{ r7 = memw(r10 + #8); r8 = #0 }
	{ p1 = cmp.gt(r0, r1); if (p1.new) jump:t 2f; r9 = #1 }
	{ r8 = #99 }
2:	{ p0 = cmp.eq(r5, r0); if (!p0.new) jump:nt 3f }
	{ r11 = #77 }
3:	{ r12 = #1; jump 4f; r13 = #2 }
	{ r12 = #55 }
4:	{ call 5f; r14 = #3 }
	jump 6f
5:	{ r15 = r31; jumpr r31 }
6:	{ r16 = memb(r10 + #8); r17 = memuh(r10 + #0) }
	{ memb(r10 + #12) = #-1; memh(r10 + #14) = #300 }
	{ r18 = memw(r10 + #12); r19 = r10 }
	{ r20 = p3:0 }
	{ r21 = usr }
1:	jump 1b
	.p2align 3
buf:	.space 32
