// sysprv.s - a privileged instruction in User mode (r15 = sgp0): the precise exception 0x1B
// at EVB + 0x08, then trap0 from the handler's User return. The handler copies SSR, ELR
// into R20-R21. QEMU 11.1.2's package runs the instruction (a QEMU idiosyncrasy); the
// 11.2.0-rc1 build raises it ([QEMUHEX-RUN]).
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##vec }
	{ evb = r0 }
	{ r0 = ##user }
	{ elr = r0 }
	{ r0 = ##0x30000 }
	{ ssr = r0 }
	{ rte }
user:
	{ r14 = #14 }
	{ r15 = sgp0 }
	{ r16 = #16 }
	{ jump halt }
prec_h:
	{ r20 = ssr }
	{ r21 = elr }
halt:
1:	{ jump 1b }

	.p2align 8
vec:
	{ jump halt }       // 0x00 reset
	{ jump halt }       // 0x04 imprecise
	{ jump prec_h }     // 0x08 precise
	{ jump halt }       // 0x0c
	{ jump halt }       // 0x10
	{ jump halt }       // 0x14
	{ jump halt }       // 0x18
	{ jump halt }       // 0x1c
	{ jump halt }       // 0x20 trap0
