// loop.s - hardware loops: loop0, loop1 nested, endloop with SA and LC,
// a :endloop0 packet that also writes a predicate.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = #0; r1 = #0; r2 = #0 }
	loop1(10f, #3)
10:	{ r1 = add(r1, #1); loop0(11f, #4) }
11:	{ r0 = add(r0, #1); r2 = add(r2, r0) }:endloop0
	{ r3 = add(r1, r0) }:endloop1
	{ r4 = #5; r5 = #0 }
	{ lc0 = r4; r6 = ##12f }
	{ sa0 = r6 }
12:	{ r5 = add(r5, #2); p0 = cmp.gt(r5, #4) }:endloop0
	{ r7 = sa0 }
	{ r8 = lc0 }
	{ r9 = sa1 }
	{ r10 = lc1 }
	{ r11 = p3:0 }
	{ r12 = usr }
1:	jump 1b
