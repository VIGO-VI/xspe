// rot.s - loops with register rotation (qemu.cmake): br.cloop, a
// software-pipelined br.ctop over 16 words, br.cexit, br.wtop and br.wexit.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r48 = ar.pfs, 0, 24, 0, 16
	adds r18 = -512, r12
	;;
	// a[i] = 3i + 1, i < 16 (br.cloop)
	mov r19 = r18
	mov r20 = 1
	mov ar.lc = 15
	;;
1:	st8 [r19] = r20, 8
	adds r20 = 3, r20
	br.cloop.sptk.few 1b
	;;
	// sum of a[i] and b[i] = 2 a[i] + i, three stages (br.ctop)
	mov r19 = r18
	adds r21 = 128, r18
	mov r9 = r0
	mov r10 = r0
	mov ar.lc = 15
	mov ar.ec = 3
	mov pr.rot = 0x10000
	;;
2:
(p16)	ld8 r32 = [r19], 8
(p17)	shladd r36 = r33, 1, r10
(p18)	add r9 = r9, r34
(p18)	st8 [r21] = r37, 8
(p17)	adds r10 = 1, r10
	br.ctop.sptk.few 2b
	;;
	mov r24 = r32
	mov r25 = r33
	mov r26 = r34
	mov r27 = r37
	adds r21 = 128, r18
	;;
	ld8 r28 = [r21], 8
	;;
	ld8 r29 = [r21], 112
	;;
	ld8 r30 = [r21]
	clrrrb
	;;
	// br.cexit: falls through while LC counts down, then leaves
	mov ar.lc = 3
	mov ar.ec = 1
	mov r11 = r0
	;;
3:	adds r11 = 1, r11
	nop.i 0
	br.cexit.spnt.few 4f
	;;
	br.sptk.few 3b
	;;
4:	// br.wtop: while r22 != 0
	mov r22 = 5
	mov r23 = r0
	mov ar.ec = 1
	;;
5:	adds r22 = -1, r22
	adds r23 = 1, r23
	;;
	cmp.ne p6, p7 = r0, r22
	;;
(p6)	br.wtop.sptk.few 5b
	;;
	// br.wexit
	mov r14 = 3
	mov ar.ec = 2
	;;
6:	adds r14 = -1, r14
	;;
	cmp.lt p8, p9 = r0, r14
	;;
	mov r15 = r32
(p8)	br.wexit.spnt.few 7f
	;;
	br.sptk.few 6b
	;;
7:	mov r31 = r33
	mov ar.pfs = r48
	// no addresses in the record
	mov r18 = r0
	mov r19 = r0
	mov r21 = r0
	;;
	br.ret.sptk.many b0
	.endp body
