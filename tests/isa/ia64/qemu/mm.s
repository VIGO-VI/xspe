// mm.s - multimedia instructions (qemu.cmake): each of padd, psub, pavg,
// pavgsub, pcmp, pmpy, pmpyshr, pshladd, pshradd, pmin, pmax, psad, the
// parallel shifts, mix, mux, pack and unpack on two words.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r39 = ar.pfs, 0, 8, 0, 0
	movl r32 = 0x80ff7f0102fe7ff0
	movl r33 = 0x7f01ff80fe0380a5
	;;
	padd1.sss r2 = r32, r33
	padd2.uuu r3 = r32, r33
	padd1.uus r4 = r32, r33
	psub2.sss r5 = r32, r33
	psub1.uuu r6 = r32, r33
	padd4 r7 = r32, r33
	pavg1 r8 = r32, r33
	pavg2.raz r9 = r32, r33
	pavgsub1 r10 = r32, r33
	pcmp2.gt r11 = r32, r33
	;;
	pcmp1.eq r14 = r32, r32
	pmpy2.l r15 = r32, r33
	pmpyshr2.u r16 = r32, r33, 15
	pmpyshr2 r17 = r32, r33, 7
	pshladd2 r18 = r32, 2, r33
	pshradd2 r19 = r32, 3, r33
	pmin1.u r20 = r32, r33
	pmax2 r21 = r32, r33
	psad1 r22 = r32, r33
	;;
	pshl2 r23 = r32, 5
	pshr4 r24 = r32, 9
	pshr2.u r25 = r32, 3
	mix1.l r26 = r32, r33
	mix2.r r27 = r32, r33
	mux1 r28 = r32, @shuf
	mux2 r29 = r32, 0x1b
	pack2.sss r30 = r32, r33
	unpack1.h r31 = r32, r33
	;;
	mov ar.pfs = r39
	;;
	br.ret.sptk.many b0
	.endp body
