// ext.s - constant extenders: ## on transfers, adds, compares, loads and
// stores; the extended jump; a duplex pair.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##0x12345678; r1 = #1 }
	{ r2 = add(r1, ##0xabcdef00) }
	{ p0 = cmp.eq(r0, ##0x12345678); r3 = ##-100000 }
	{ r4 = ##buf }
	{ memw(##buf + 4) = r0 }
	{ r5 = memw(##buf + 4) }
	{ memw(r4 + ##8) = r2 }
	{ r6 = memw(r4 + ##8); r7 = and(r0, ##0xff00ff00) }
	{ r8 = add(r0, r1); r9 = #3 }
	{ r10 = r9; r11 = #0 }
	{ if (p0) jump ##2f }
	{ r12 = #1 }
2:	{ r13 = mux(p0, ##0x1000, #7); r14 = p3:0 }
	{ r15 = usr }
1:	jump 1b
	.p2align 3
buf:	.space 16
