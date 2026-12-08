// call.s - alloc, br.call and br.ret (qemu.cmake): a recursion deep enough
// that the RSE stores and loads the callers' frames, the outputs passed as
// the callee's inputs, flushrs.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r40 = ar.pfs, 0, 10, 2, 0
	mov r41 = b0
	mov r32 = 7
	mov r33 = 11
	;;
	// f(20, 1): 20 frames of 12 registers
	mov r42 = 20
	mov r43 = 1
	br.call.sptk.many b0 = f
	;;
	mov r8 = r42
	mov r9 = r32
	mov r10 = r33
	;;
	flushrs
	;;
	mov r11 = r43
	;;
	mov b0 = r41
	mov ar.pfs = r40
	;;
	br.ret.sptk.many b0
	.endp body

// f(n, acc): n = 0, acc; else f(n - 1, acc * 3 + n), its locals kept
	.proc f
f:
	alloc r34 = ar.pfs, 2, 8, 2, 0
	mov r35 = b0
	mov r36 = r32
	mov r37 = r33
	;;
	cmp.eq p6, p7 = r0, r32
	;;
(p6)	br.cond.dpnt.few 1f
	adds r42 = -1, r32
	shladd r43 = r33, 1, r33
	;;
	add r43 = r43, r32
	br.call.sptk.many b0 = f
	;;
	mov r32 = r42
	;;
	// the locals survived the callees
	sub r33 = r36, r32
	;;
	add r33 = r33, r37
	;;
1:	mov r8 = r32
	mov b0 = r35
	mov ar.pfs = r34
	;;
	// the result in the caller's outputs: r32 here is its r42
	add r32 = r33, r0
	br.ret.sptk.many b0
	.endp f
