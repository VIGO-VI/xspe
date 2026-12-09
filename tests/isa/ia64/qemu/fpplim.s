// fpplim.s - fprcpa and fprsqrta at the limits (qemu.cmake): operands whose
// reciprocal, quotient or reciprocal square root leaves the normal single
// range clear p2 and still give the approximation, a denormal or an
// infinity where it does not fit. The manual leaves the limits unsaid.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.global body
	.proc body
body:
	movl r22 = 0x0009804c0270033f
	;;
	mov ar.fpsr = r22
	mov r22 = r0
	movl r14 = 0x3f8000003f800000
	movl r15 = 0x7e8000007d800000
	movl r16 = 0x088000003f800000
	movl r17 = 0x7180000071800000
	movl r18 = 0x3200000032800000
	movl r19 = 0x0d80000008800000
	movl r20 = 0x7e8000007f000000
	movl r21 = 0x0080000000000001
	;;
	setf.sig f32 = r14
	setf.sig f33 = r15
	setf.sig f34 = r16
	setf.sig f35 = r17
	setf.sig f36 = r18
	setf.sig f37 = r19
	setf.sig f38 = r20
	setf.sig f39 = r21
	;;
	fprcpa.s0 f2, p6 = f32, f33
	fprcpa.s0 f3, p7 = f34, f32
	fprcpa.s0 f4, p8 = f35, f36
	fprsqrta.s0 f5, p9 = f37
	fprsqrta.s0 f6, p10 = f38
	fprcpa.s0 f7, p11 = f32, f39
	fprsqrta.s0 f8, p12 = f39
	fprcpa.s0 f9, p13 = f32, f37
	;;
	fprcpa.s0 f10, p14 = f37, f32
	;;
	mov r14 = ar.fpsr
	mov r15 = r0
	mov r16 = r0
	mov r17 = r0
	mov r18 = r0
	mov r19 = r0
	mov r20 = r0
	mov r21 = r0
	br.ret.sptk.many b0
	.endp body
