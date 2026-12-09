// sysswi.s - interrupt 1 by swi: SYSCFG.GIE, SSR.IE, IMASK 0, then swi(r0 = 2): the thread
// takes interrupt 1 at EVB + 0x44, the handler copies SSR, ELR, IPENDAD into R20-R22.
// QEMU 11.1.2's package goes to EVB + 8 (a QEMU idiosyncrasy); the 11.2.0-rc1 build to
// EVB + 0x44 ([QEMUHEX-RUN]).
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##vec }
	{ evb = r0 }
	{ r0 = #0 }
	{ imask = r0 }
	{ r0 = ##0x40000 }
	{ ssr = r0 }
	{ r0 = syscfg }
	{ r0 = setbit(r0, #4) }
	{ syscfg = r0 }
	{ isync }
	{ r0 = #2 }
	{ swi(r0) }
	{ r14 = #14 }
	{ jump halt }
int1_h:
	{ r20 = ssr }
	{ r21 = elr }
	{ r22 = s20 }       // IPENDAD
halt:
1:	{ jump 1b }

	.p2align 8
vec:
	{ jump halt }       // 0x00 reset
	{ jump halt }       // 0x04 imprecise
	{ jump halt }       // 0x08 precise
	{ jump halt }       // 0x0c
	{ jump halt }       // 0x10
	{ jump halt }       // 0x14
	{ jump halt }       // 0x18
	{ jump halt }       // 0x1c
	{ jump halt }       // 0x20 trap0
	{ jump halt }       // 0x24 trap1
	{ jump halt }       // 0x28
	{ jump halt }       // 0x2c
	{ jump halt }       // 0x30
	{ jump halt }       // 0x34
	{ jump halt }       // 0x38
	{ jump halt }       // 0x3c
	{ jump halt }       // 0x40 interrupt 0
	{ jump int1_h }     // 0x44 interrupt 1
	{ jump halt }       // 0x48
