// wrap.s - the program around a body (qemu.cmake): r2-r31, f2-f31, the
// predicates, AR.LC and AR.EC cleared, the body called (br.call b0), then
// the state it leaves written to stdout as one record, and exit 0.
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The record (768 bytes, little-endian; qemu.lisp writes the same one):
//   0    GR0-GR31 as st8.spill stores them, GR1 GR12 GR13 as 0 (the
//        program's gp, sp and tp are the system's), a NaT register's value
//        as 0 (the implementation's)
//   256  AR.UNAT after them: bit k the NaT of GRk (the record is 512-aligned)
//   264  the predicates, 272 AR.LC, 280 AR.EC
//   288  FR2-FR31 as stf.spill stores them, 16 bytes each
// SYS_WRITE and SYS_EXIT: the reference's numbers (--defsym, qemu.cmake); a
// system call is break 0x100000 with its number in r15. FreeBSD reads the
// arguments from the frame's r32 up, Linux from its outputs (r32 + SOL): a
// frame of outputs only (SOL 0) suits both.

	.text
	.global _start
	.proc _start
_start:
	alloc r40 = ar.pfs, 0, 9, 0, 0
	movl r32 = rec
	;;
	mov r2 = r0
	mov r3 = r0
	mov r4 = r0
	mov r5 = r0
	mov r6 = r0
	mov r7 = r0
	mov r8 = r0
	mov r9 = r0
	mov r10 = r0
	mov r11 = r0
	mov r14 = r0
	mov r15 = r0
	mov r16 = r0
	mov r17 = r0
	mov r18 = r0
	mov r19 = r0
	mov r20 = r0
	mov r21 = r0
	mov r22 = r0
	mov r23 = r0
	mov r24 = r0
	mov r25 = r0
	mov r26 = r0
	mov r27 = r0
	mov r28 = r0
	mov r29 = r0
	mov r30 = r0
	mov r31 = r0
	mov ar.unat = r0
	mov ar.lc = r0
	mov.i ar.ec = r0
	mov pr = r0, -1
	;;
	mov f2 = f0
	mov f3 = f0
	mov f4 = f0
	mov f5 = f0
	mov f6 = f0
	mov f7 = f0
	mov f8 = f0
	mov f9 = f0
	mov f10 = f0
	mov f11 = f0
	mov f12 = f0
	mov f13 = f0
	mov f14 = f0
	mov f15 = f0
	mov f16 = f0
	mov f17 = f0
	mov f18 = f0
	mov f19 = f0
	mov f20 = f0
	mov f21 = f0
	mov f22 = f0
	mov f23 = f0
	mov f24 = f0
	mov f25 = f0
	mov f26 = f0
	mov f27 = f0
	mov f28 = f0
	mov f29 = f0
	mov f30 = f0
	mov f31 = f0
	;;
	br.call.sptk.many b0 = body
	;;
	// the record: r32 walks it
	st8.spill [r32] = r0, 8
	;;
	st8.spill [r32] = r0, 8
	;;
	st8.spill [r32] = r2, 8
	;;
	st8.spill [r32] = r3, 8
	;;
	st8.spill [r32] = r4, 8
	;;
	st8.spill [r32] = r5, 8
	;;
	st8.spill [r32] = r6, 8
	;;
	st8.spill [r32] = r7, 8
	;;
	st8.spill [r32] = r8, 8
	;;
	st8.spill [r32] = r9, 8
	;;
	st8.spill [r32] = r10, 8
	;;
	st8.spill [r32] = r11, 8
	;;
	st8.spill [r32] = r0, 8
	;;
	st8.spill [r32] = r0, 8
	;;
	st8.spill [r32] = r14, 8
	;;
	st8.spill [r32] = r15, 8
	;;
	st8.spill [r32] = r16, 8
	;;
	st8.spill [r32] = r17, 8
	;;
	st8.spill [r32] = r18, 8
	;;
	st8.spill [r32] = r19, 8
	;;
	st8.spill [r32] = r20, 8
	;;
	st8.spill [r32] = r21, 8
	;;
	st8.spill [r32] = r22, 8
	;;
	st8.spill [r32] = r23, 8
	;;
	st8.spill [r32] = r24, 8
	;;
	st8.spill [r32] = r25, 8
	;;
	st8.spill [r32] = r26, 8
	;;
	st8.spill [r32] = r27, 8
	;;
	st8.spill [r32] = r28, 8
	;;
	st8.spill [r32] = r29, 8
	;;
	st8.spill [r32] = r30, 8
	;;
	st8.spill [r32] = r31, 8
	;;
	mov r33 = ar.unat
	mov r34 = pr
	mov r35 = ar.lc
	mov r36 = ar.ec
	;;
	st8 [r32] = r33, 8
	;;
	st8 [r32] = r34, 8
	;;
	st8 [r32] = r35, 8
	;;
	st8 [r32] = r36, 8
	;;
	// the values of the NaT registers are the implementation's: 0 in the record
	movl r37 = rec
	mov r38 = r33
	mov ar.lc = 31
	;;
1:	tbit.nz p6, p7 = r38, 0
	;;
(p6)	st8 [r37] = r0
	shr.u r38 = r38, 1
	adds r37 = 8, r37
	br.cloop.sptk.few 1b
	;;
	stf.spill [r32] = f2, 16
	;;
	stf.spill [r32] = f3, 16
	;;
	stf.spill [r32] = f4, 16
	;;
	stf.spill [r32] = f5, 16
	;;
	stf.spill [r32] = f6, 16
	;;
	stf.spill [r32] = f7, 16
	;;
	stf.spill [r32] = f8, 16
	;;
	stf.spill [r32] = f9, 16
	;;
	stf.spill [r32] = f10, 16
	;;
	stf.spill [r32] = f11, 16
	;;
	stf.spill [r32] = f12, 16
	;;
	stf.spill [r32] = f13, 16
	;;
	stf.spill [r32] = f14, 16
	;;
	stf.spill [r32] = f15, 16
	;;
	stf.spill [r32] = f16, 16
	;;
	stf.spill [r32] = f17, 16
	;;
	stf.spill [r32] = f18, 16
	;;
	stf.spill [r32] = f19, 16
	;;
	stf.spill [r32] = f20, 16
	;;
	stf.spill [r32] = f21, 16
	;;
	stf.spill [r32] = f22, 16
	;;
	stf.spill [r32] = f23, 16
	;;
	stf.spill [r32] = f24, 16
	;;
	stf.spill [r32] = f25, 16
	;;
	stf.spill [r32] = f26, 16
	;;
	stf.spill [r32] = f27, 16
	;;
	stf.spill [r32] = f28, 16
	;;
	stf.spill [r32] = f29, 16
	;;
	stf.spill [r32] = f30, 16
	;;
	stf.spill [r32] = f31, 16
	;;
	// write(1, rec, 768), exit(0)
	alloc r2 = ar.pfs, 0, 0, 3, 0
	;;
	mov r32 = 1
	movl r33 = rec
	mov r34 = 768
	mov r15 = SYS_WRITE
	;;
	break 0x100000
	;;
	mov r32 = r0
	mov r15 = SYS_EXIT
	;;
	break 0x100000
	;;
	.endp _start

	.data
	.align 512
rec:	.skip 768
