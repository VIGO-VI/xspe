// fpp.s - parallel floating point (qemu.cmake): fpma, fpms, fpnma and
// their f0 forms, the specials (NaNs, infinities, overflow, underflow,
// denormals), rounding by the status field, fpcvt, fpcmp, fpmin, fpmax,
// fpamin, fpamax, fprcpa, fprsqrta, fpmerge, fpack, fmix, fsxt, fswap and
// the flags each sets in the FPSR.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	alloc r39 = ar.pfs, 0, 8, 0, 0
	// the FPSR the ABI starts a program with
	movl r14 = 0x0009804c0270033f
	;;
	mov ar.fpsr = r14
	// the operands: pairs of singles (high, low)
	movl r14 = 0x3fc000003dcccccd	// 1.5, 0.1
	movl r15 = 0x4000000040400000	// 2, 3
	movl r16 = 0x3e8000003f800000	// 0.25, 1
	movl r17 = 0x7f8000007f7fffff	// +inf, max
	movl r18 = 0x0000000040000000	// 0, 2
	;;
	setf.sig f32 = r14
	setf.sig f33 = r15
	setf.sig f34 = r16
	setf.sig f35 = r17
	setf.sig f36 = r18
	movl r14 = 0x7fc000013f800000	// qnan, 1
	movl r15 = 0x3f8000007f800005	// 1, snan
	movl r16 = 0x7f8000077fc00002	// snan, qnan
	movl r17 = 0x0080000000000001	// least normal, least denormal
	movl r18 = 0x3f0000003f000000	// 0.5, 0.5
	;;
	setf.sig f37 = r14
	setf.sig f38 = r15
	setf.sig f39 = r16
	setf.sig f40 = r17
	setf.sig f41 = r18
	movl r14 = 0x40600000c0600000	// 3.5, -3.5
	movl r15 = 0x4f6e6b28becccccd	// 4e9, -0.4
	movl r16 = 0x501502f97fc00000	// 1e10, qnan
	movl r17 = 0xc020000040e00000	// -2.5, 7
	movl r18 = 0x3f80000040000000	// 1, 2
	;;
	setf.sig f42 = r14
	setf.sig f43 = r15
	setf.sig f44 = r16
	setf.sig f45 = r17
	setf.sig f46 = r18
	movl r14 = 0x3f8000007fc00000	// 1, qnan
	movl r15 = 0x7f80000580000000	// snan, -0
	movl r16 = 0x3f80000000000000	// 1, 0
	movl r17 = 0xc04000007fc00000	// -3, qnan
	movl r18 = 0x400000003f800000	// 2, 1
	;;
	setf.sig f47 = r14
	setf.sig f48 = r15
	setf.sig f49 = r16
	setf.sig f50 = r17
	setf.sig f51 = r18
	movl r14 = 0x4040000040800000	// 3, 4
	movl r15 = 0x80000000ff800000	// -0, -inf
	movl r16 = 0xbf8000007f800000	// -1, +inf
	movl r17 = 0x0000000040400000	// 0, 3
	;;
	setf.sig f52 = r14
	setf.sig f53 = r15
	setf.sig f54 = r16
	setf.sig f55 = r17
	;;
	// the fma family: f6 = f3 x f4 + f2 and its forms
	fpma.s0 f2 = f32, f33, f34
	fpma.s0 f3 = f32, f33, f0	// fpmpy
	fpms.s0 f4 = f32, f33, f34
	fpnma.s0 f5 = f32, f33, f34
	;;
	fpnma.s0 f6 = f32, f33, f0	// fpnmpy
	fpma.s0 f7 = f1, f33, f0	// f1: -0.0 and +0.0
	;;
	mov r14 = ar.fpsr
	fclrf.s0
	;;
	// inf x 0, an overflow; NaNs in the order f4, f2, f3; an underflow
	fpma.s0 f8 = f35, f36, f0
	fpma.s0 f9 = f37, f38, f39
	fpma.s0 f10 = f40, f41, f0
	;;
	mov r15 = ar.fpsr
	fclrf.s0
	// rounding toward zero in sf2
	fsetc.s2 0x7f, 0x30
	;;
	fpma.s2 f11 = f32, f33, f34
	fpcvt.fx.s2 f12 = f42
	fpcvt.fx.s0 f13 = f42
	fpcvt.fxu.s0 f14 = f43
	fpcvt.fx.trunc.s0 f15 = f44
	fpcvt.fxu.trunc.s0 f16 = f45
	;;
	mov r16 = ar.fpsr
	fclrf.s0
	fclrf.s2
	;;
	// compares: (1, 2) with (1, qnan)
	fpcmp.eq.s0 f17 = f46, f47
	fpcmp.lt.s0 f18 = f46, f47
	fpcmp.le.s0 f19 = f46, f47
	fpcmp.unord.s0 f20 = f46, f47
	;;
	mov r17 = ar.fpsr
	fclrf.s0
	;;
	fpcmp.neq.s0 f21 = f46, f47
	fpcmp.nlt.s0 f22 = f46, f47
	fpcmp.nle.s0 f23 = f46, f47
	fpcmp.ord.s1 f24 = f46, f47
	fpcmp.gt.s0 f25 = f51, f46
	fpcmp.eq.s3 f26 = f48, f49	// snan, -0 with 1, 0
	;;
	// minimum and maximum: (-3, qnan) with (2, 1)
	fpmin.s0 f27 = f50, f51
	fpmax.s0 f28 = f50, f51
	fpamin.s0 f29 = f50, f51
	fpamax.s0 f30 = f50, f51
	;;
	mov r19 = ar.fpsr
	fclrf.s0
	fclrf.s1
	fclrf.s3
	;;
	// approximations: 1/3 and 1/4, 1/2 and 1; the specials
	fprcpa.s0 f31, p6 = f46, f52
	fprsqrta.s0 f56, p7 = f52
	;;
	fprcpa.s0 f57, p8 = f53, f55	// -0 / 0, -inf / 3
	fprcpa.s0 f58, p9 = f46, f36	// 1 / 0, 2 / 2
	fprsqrta.s0 f59, p10 = f53	// -0, -inf
	fprsqrta.s0 f60, p11 = f54	// -1, +inf
	fprsqrta.s0 f61, p12 = f37	// qnan, 1
	;;
	mov r20 = ar.fpsr
	fclrf.s0
	getf.sig r21 = f56
	getf.sig r22 = f57
	getf.sig r23 = f58
	getf.sig r24 = f59
	getf.sig r25 = f60
	getf.sig r26 = f61
	// a qp of 0 clears p2
	cmp.eq p13, p0 = r0, r0
	cmp.ne p14, p0 = r0, r0
	;;
(p14)	fprcpa.s0 f62, p13 = f46, f52
	// the moves
	fpmerge.s f63 = f50, f51
	fpmerge.ns f64 = f50, f51
	fpmerge.se f65 = f50, f51
	fpack f66 = f1, f35
	;;
	fmix.l f67 = f50, f51
	fmix.r f68 = f50, f51
	fmix.lr f69 = f50, f51
	fsxt.l f70 = f50, f51
	fsxt.r f71 = f50, f51
	;;
	fswap f72 = f50, f51
	fswap.nl f73 = f50, f51
	fswap.nr f74 = f50, f51
	;;
	getf.sig r27 = f63
	getf.sig r28 = f64
	getf.sig r29 = f65
	getf.sig r30 = f66
	getf.sig r31 = f67
	getf.sig r8 = f68
	getf.sig r9 = f69
	getf.sig r10 = f70
	getf.sig r11 = f71
	;;
	getf.sig r2 = f72
	getf.sig r3 = f73
	getf.sig r18 = f74
	;;
	mov ar.pfs = r39
	;;
	br.ret.sptk.many b0
	.endp body
