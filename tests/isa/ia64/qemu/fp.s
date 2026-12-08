// fp.s - floating point (qemu.cmake): the fma family in each precision and
// rounding mode, a divide by frcpa, a square root by frsqrta, conversions,
// compares, classes, minimum and maximum, the FR loads and stores, getf
// and setf, xma, fmerge, fselect and the FPSR's flags.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r39 = ar.pfs, 0, 8, 0, 0
	// the FPSR the ABI starts a program with (sf0: double extended,
	// nearest; sf1: register range; all traps disabled)
	movl r14 = 0x0009804c0270033f
	;;
	mov ar.fpsr = r14
	adds r18 = -512, r12
	;;
	// 1/3, 2/3 in single, double, double extended and register range
	movl r14 = 0x4000000000000000	// 2.0
	movl r15 = 0x4008000000000000	// 3.0
	;;
	setf.d f6 = r14
	setf.d f7 = r15
	;;
	frcpa.s0 f8, p6 = f6, f7
	;;
	// a divide (the Itanium's sequence for double extended)
	fnma.s1 f9 = f7, f8, f1
	fma.s1 f10 = f6, f8, f0
	;;
	fma.s1 f10 = f9, f10, f10
	fma.s1 f11 = f9, f9, f0
	;;
	fma.s1 f8 = f9, f8, f8
	;;
	fma.s1 f8 = f11, f8, f8
	fnma.s1 f12 = f7, f10, f6
	;;
	fma.s0 f13 = f12, f8, f10
	fma.s.s0 f14 = f6, f8, f0
	fma.d.s0 f15 = f6, f8, f0
	;;
	// directed rounding in sf2
	fsetc.s2 0x7f, 0x30		// rc toward zero
	;;
	fma.d.s2 f16 = f6, f8, f0
	fsetc.s2 0x4f, 0x10		// rc toward -inf
	;;
	fnma.d.s2 f17 = f6, f8, f0
	// frsqrta of 2
	frsqrta.s0 f18, p7 = f6
	;;
	// conversions
	movl r16 = -7
	;;
	setf.sig f19 = r16
	;;
	fcvt.xf f20 = f19		// -7.0
	;;
	fma.s0 f21 = f20, f13, f0	// -7 * 2/3
	;;
	fcvt.fx.s0 f22 = f21		// nearest: -5
	fcvt.fx.trunc.s0 f23 = f21	// -4
	fcvt.fxu.s0 f24 = f21		// invalid: indefinite
	;;
	// compares and classes
	fcmp.lt.s0 p8, p9 = f20, f6
	fcmp.eq.unc.s0 p10, p11 = f6, f6
	fclass.m p12, p13 = f24, @nat|@qnan|@snan
	fclass.m p14, p15 = f20, @neg|@norm
	;;
	fmin.s0 f25 = f6, f20
	fmax.s0 f26 = f6, f20
	famax.s0 f27 = f6, f20
	fmerge.ns f28 = f6, f6
	;;
	// xma and fselect
	movl r17 = 0xfedcba9876543210
	;;
	setf.sig f29 = r17
	;;
	xma.hu f30 = f29, f29, f0
	xma.h f31 = f29, f29, f0
	fselect f2 = f29, f19, f22
	;;
	// memory formats: single, double, double extended, spill
	stfs [r18] = f13
	;;
	ldfs f3 = [r18]
	;;
	stfd [r18] = f13
	;;
	ldfd f4 = [r18]
	;;
	stfe [r18] = f13
	;;
	ldfe f5 = [r18]
	;;
	stf.spill [r18] = f21
	;;
	ldf.fill f9 = [r18]
	;;
	getf.s r8 = f14
	getf.d r9 = f15
	getf.exp r10 = f20
	getf.sig r11 = f22
	;;
	// a denormal single, and the flags
	movl r20 = 0x00000001
	;;
	setf.s f11 = r20
	;;
	fma.s.s0 f12 = f11, f6, f0
	fma.s0 f7 = f11, f11, f0
	;;
	mov r21 = ar.fpsr
	mov ar.pfs = r39
	mov r18 = r0
	;;
	br.ret.sptk.many b0
	.endp body
