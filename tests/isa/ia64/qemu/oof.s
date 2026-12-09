// oof.s - reads of stacked registers past the frame (qemu.cmake): after a
// return, the callee's registers above the caller's frame; after alloc
// shrinks the frame, the registers it left. The manual leaves the values
// undefined ([ITANIUM] Vol. 1, 4.1.1); the references give each name's
// last value, as xspe's default (XSPE_IA64_OUT_OF_FRAME_READ frame).
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r40 = ar.pfs, 0, 10, 0, 0
	mov r3 = b0
	;;
	mov r2 = r40
	mov r32 = 0x101
	mov r33 = 0x102
	mov r34 = 0x103
	mov r35 = 0x104
	mov r36 = 0x105
	mov r37 = 0x106
	mov r38 = 0x107
	mov r39 = 0x108
	;;
	br.call.sptk.many b0 = g
	;;
	mov r14 = r42
	mov r15 = r42
	mov r16 = r43
	mov r17 = r50
	;;
	alloc r33 = ar.pfs, 0, 2, 0, 0
	;;
	mov r8 = r34
	mov r9 = r35
	mov r10 = r39
	mov r11 = r127
	;;
	mov ar.pfs = r2
	mov b0 = r3
	;;
	mov r2 = r0
	mov r3 = r0
	br.ret.sptk.many b0
	.endp body
	.proc g
g:
	alloc r36 = ar.pfs, 0, 12, 0, 0
	mov r32 = 0x201
	mov r33 = 0x202
	mov r34 = 0x203
	mov r35 = 0x204
	mov r42 = 0x2aa
	mov r43 = 0x2ab
	;;
	mov ar.pfs = r36
	;;
	br.ret.sptk.many b0
	.endp g
