// spec.s - speculation (qemu.cmake): a NaT made by ld8.fill, carried by
// the ALU and by ld8.s, caught by chk.s, tnat and cmp; data speculation
// with ld8.a, ld8.c and chk.a around stores that do and do not overlap.
// Whether an ALAT entry is still there is the implementation's (one may
// drop any entry at any time): the record holds only the values, which
// the recovery code makes the same either way.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r39 = ar.pfs, 0, 8, 0, 0
	adds r18 = -512, r12
	;;
	adds r19 = 64, r18
	mov r20 = 0x1234
	;;
	st8 [r18] = r20
	st8 [r19] = r20
	;;
	// a NaT: ld8.fill with its AR.UNAT bit set
	mov r21 = -1
	;;
	mov ar.unat = r21
	;;
	ld8.fill r2 = [r18]
	;;
	mov ar.unat = r0
	add r3 = r2, r20
	;;
	// ld8.s through a NaT address defers; through a good one loads
	ld8.s r4 = [r3]
	ld8.s r5 = [r19]
	;;
	tnat.nz p6, p7 = r4
	tnat.z p8, p9 = r5
	;;
	// a compare with a NaT clears both targets
	cmp.eq p10, p11 = r3, r0
	mov r8 = 1
	;;
	chk.s r4, 1f
	mov r8 = 2
	;;
2:	mov r9 = r0
	chk.s r5, 3f
	;;
	mov r9 = 4
	br.sptk.few 4f
	;;
1:	// the recovery code: the load again, without speculation
	mov r8 = 3
	ld8 r4 = [r19]
	br.sptk.few 2b
	;;
3:	mov r9 = 5
	;;
4:	// data speculation: a store elsewhere keeps the entry
	ld8.a r6 = [r18]
	;;
	adds r22 = 8, r18
	;;
	st8 [r22] = r0
	;;
	ld8.c.nc r6 = [r18]
	;;
	chk.a.nc r6, 5f
	;;
6:	// a store over it drops it: ld8.c loads again
	st8 [r18] = r21
	;;
	ld8.c.clr r6 = [r18]
	;;
	ld8.a r7 = [r19]
	;;
	st4 [r19] = r0
	;;
	chk.a.clr r7, 7f
	;;
8:	mov r14 = r6
	mov r15 = r7
	mov r17 = r4
	mov ar.pfs = r39
	// no addresses in the record
	mov r18 = r0
	mov r19 = r0
	mov r22 = r0
	;;
	br.ret.sptk.many b0
5:	ld8 r6 = [r18]
	br.sptk.few 6b
	;;
7:	ld8 r7 = [r19]
	br.sptk.few 8b
	;;
	.endp body
