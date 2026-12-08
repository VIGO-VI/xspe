// alu.s - integer instructions (qemu.cmake): add and its forms, the
// logic, shladd, addp4, compares of each type, tbit, dep, extr, shrp,
// the shifts, sxt, zxt, czx, popcnt, movl, mov pr, mov ar.ccv and the
// semaphores.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r39 = ar.pfs, 0, 8, 0, 0
	movl r32 = 0x8899aabbccddeeff
	movl r33 = 0x0123456789abcdef
	;;
	add r2 = r32, r33
	sub r3 = r32, r33, 1
	adds r4 = -1000, r32
	addl r5 = 0x1fffff, r0
	and r6 = r32, r33
	andcm r7 = 0x5a, r33
	or r8 = r32, r33
	xor r9 = -3, r32
	shladd r10 = r32, 3, r33
	addp4 r11 = r32, r33
	;;
	// compares: normal, unc, and, or, or.andcm
	cmp.lt p6, p7 = r32, r33
	cmp.ltu p8, p9 = r32, r33
	cmp4.lt.unc p10, p11 = -5, r33
	cmp.eq p12, p13 = r0, r0
	;;
	cmp.ne.and p12, p13 = r32, r33
	cmp.eq.or p14, p15 = r32, r32
	tbit.nz p16, p17 = r32, 63
	;;
	cmp.ge.or.andcm p18, p19 = r0, r32	// r0 >= r32 (negative): p18 = 1, p19 = 0
	tbit.z.and p14, p15 = r33, 1
	;;
	// deposit, extract, shifts
	dep r14 = r32, r33, 8, 12
	dep.z r15 = r33, 40, 16
	dep r16 = -1, r32, 4, 9
	extr r17 = r32, 50, 13
	extr.u r18 = r32, 60, 10
	shrp r19 = r32, r33, 24
	;;
	mov r20 = 70
	mov r21 = 13
	;;
	shl r22 = r33, r21
	shr r23 = r32, r21
	shr.u r24 = r32, r20
	sxt2 r25 = r32
	zxt4 r26 = r32
	czx1.l r27 = r33
	czx2.r r28 = r32
	popcnt r29 = r32
	;;
	// predicates by mask, the rotating ones
	mov pr = r33, 0x1ff00
	;;
	mov pr.rot = 0x5550000
	;;
	// semaphores
	adds r34 = -64, r12
	;;
	st8 [r34] = r32
	mov ar.ccv = r32
	;;
	cmpxchg8.acq r30 = [r34], r33, ar.ccv
	;;
	fetchadd4.rel r31 = [r34], -16
	;;
	xchg2 r21 = [r34], r33
	;;
	ld8 r20 = [r34]
	mov ar.pfs = r39
	;;
	br.ret.sptk.many b0
	.endp body
