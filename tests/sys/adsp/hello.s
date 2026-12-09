// hello.s - the aDSP machine's first program: from reset, EVB and a trap0 vector
// that returns, SSR cleared, then semihosting: SYS_WRITE0, SYS_WRITE to stdout,
// Hexagon's EXCEPTION call with status 3 (src/sys/adsp/README.md).
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##vec }
	{ evb = r0 }
	{ r0 = #0 }
	{ ssr = r0 }
	{ r0 = #4; r1 = ##msg }
	{ trap0(#0) }
	{ r0 = #5; r1 = ##blk }
	{ trap0(#0) }
	{ r9 = r0 }
	{ r0 = #0x18; r2 = #3 }
	{ trap0(#0) }
1:	{ jump 1b }

	.p2align 8
vec:
	{ jump vec }        // 0x00 reset
	{ jump vec }        // 0x04
	{ jump vec }        // 0x08 precise
	{ jump vec }        // 0x0c
	{ jump vec }        // 0x10
	{ jump vec }        // 0x14
	{ jump vec }        // 0x18
	{ jump vec }        // 0x1c
	{ rte }             // 0x20 trap0

	.p2align 2
msg:
	.string "hello from the aDSP\n"
	.p2align 2
msg2:
	.ascii "SYS_WRITE: 20 bytes\n"
	.p2align 2
blk:
	.word 1, msg2, 20
