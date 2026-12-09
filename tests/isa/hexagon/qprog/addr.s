// addr.s - addressing: post-increment, circular (M0, CS0), bit-reversed,
// register-offset, absolute-set, allocframe and deallocframe.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r10 = ##buf; r29 = ##stack_top }
	{ r0 = #0 }
	{ r1 = ##0x11223344; r2 = ##0x55667788 }
	{ memw(r10 + #0) = r1; memw(r10 + #4) = r2 }
	{ r3 = ##0x99aabbcc; r4 = ##0xddeeff00 }
	{ memd(r10 + #8) = r5:4; memw(r10 + #16) = r3 }
	// post-increment
	{ r11 = r10 }
	{ r5 = memw(r11++#4) }
	{ r6 = memh(r11++#2) }
	{ r7 = memub(r11++#1) }
	// circular: buffer of 16 bytes at buf, step 12
	{ r12 = add(r10, #8); r13 = #16 }
	{ m0 = r13 }
	{ cs0 = r10 }
	{ r14 = memw(r12++#12:circ(m0)) }
	{ r15 = memw(r12++#12:circ(m0)) }
	{ r16 = r12 }
	// bit-reversed
	{ r13 = ##0x00040000 }
	{ m1 = r13; r17 = r10 }
	{ r18 = memb(r17++m1:brev) }
	{ r19 = memb(r17++m1:brev) }
	{ r20 = r17 }
	// register offset, absolute-set
	{ r21 = #2 }
	{ r22 = memw(r10 + r21 << #2) }
	{ r23 = memw(r24 = ##buf + 16) }
	// frames
	{ r30 = ##0x1234; r31 = ##0x5678 }
	allocframe(#16)
	{ r25 = r29; r26 = r30 }
	{ r30 = #0; r31 = #0 }
	deallocframe
	{ r27 = r29; r28 = sub(r30, r31) }
	{ r9 = memw(r10 + #8); r8 = usr }
1:	jump 1b
	.p2align 4
buf:	.space 64
	.space 64
stack_top:
