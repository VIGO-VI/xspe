// prio.s - an interrupt goes to the thread of the lowest priority (src/isa/hexagon/sys.lisp check-int).
// SCHEDCFG.EN set: of the threads that may take an interrupt, the one whose STID.PRIO is the
// largest (lower values are higher priorities) takes it ([QEMUHEX] hex_interrupts.c is_lowest_prio).
// Thread 0 starts threads 1-3; each writes its STID.PRIO (1: 0x10, 2: 0x30, 3: 0x20), clears
// IMASK, sets SSR.IE and waits. Thread 0 (SSR.IE clear: never a candidate) then raises
// interrupts 1, 2 and 3 with swi, one at a time: each is taken by the waiting thread of the
// lowest priority, whose handler logs its HTID and SSR's cause and stops. Thread 0 prints the
// log, a word a line ((cause << 8) | HTID): 2, 3, then 1. The run ends with thread 0's R2 (9).
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##vec }
	{ evb = r0 }
	{ r0 = #0 }
	{ ssr = r0 }
	{ imask = r0 }
	{ r0 = syscfg }
	{ r0 = setbit(r0, #4) }         // GIE
	{ syscfg = r0 }
	{ r0 = ##0x100 }
	{ s25 = r0 }                    // SCHEDCFG.EN
	{ isync }
	{ r0 = #0xe }
	{ start(r0) }
	// wait until threads 1-3 wait (MODECTL.W bits 17-19)
1:	{ r1 = modectl }
	{ r2 = and(r1, ##0xe0000) }
	{ p0 = cmp.eq(r2, ##0xe0000) }
	{ if (!p0) jump 1b }
	{ r10 = ##log; r11 = #2 }
	// interrupts 1, 2, 3: each after the last one's log
2:	{ swi(r11) }
3:	{ r1 = memw(r10+#0) }
	{ p0 = cmp.eq(r1, #0) }
	{ if (p0) jump 3b }
	{ r10 = add(r10, #4); r11 = asl(r11, #1) }
	{ p0 = cmp.eq(r11, #16) }
	{ if (!p0) jump 2b }
	// print the log
	{ r10 = ##log; r11 = #3 }
4:	{ r12 = memw(r10++#4); call hex8 }
	{ r11 = add(r11, #-1) }
	{ p0 = cmp.eq(r11, #0) }
	{ if (!p0) jump 4b }
	{ r2 = #9 }
	{ stop(r0) }
5:	{ jump 5b }

// a started thread (from EVB + 0): its priority, IMASK 0, SSR.IE, then wait
thread:
	{ r1 = htid }
	{ r3 = ##prios }
	{ r2 = memw(r3+r1<<#2) }
	{ stid = r2 }
	{ r0 = #0 }
	{ imask = r0 }
	{ r0 = ##0x40000 }
	{ ssr = r0 }
	{ isync }
	{ wait(r0) }
6:	{ jump 6b }

// an interrupt (1, 2 or 3): log (cause << 8) | HTID at the next free word, stop
int_h:
	{ r1 = htid }
	{ r2 = ssr }
	{ r2 = and(r2, #255) }
	{ r1 = insert(r2, #8, #8) }
	{ r3 = ##log }
7:	{ r4 = memw(r3+#0) }
	{ p0 = cmp.eq(r4, #0) }
	{ if (!p0) r3 = add(r3, #4) }
	{ if (!p0) jump 7b }
	{ memw(r3+#0) = r1 }
	{ stop(r0) }
8:	{ jump 8b }

// hex8: print r12 as 8 hex digits and a newline
hex8:
	{ r20 = ##hexbuf; loop0(9f, #8) }
9:	{ r25 = extractu(r12, #4, #28); r12 = asl(r12, #4) }
	{ r26 = add(r25, #48); p2 = cmp.gtu(r25, #9) }
	{ if (p2) r26 = add(r25, #87) }
	{ memb(r20++#1) = r26 }:endloop0
	{ r0 = #4; r1 = ##hexbuf }
	{ trap0(#0) }
	{ jumpr r31 }

	.p2align 8
vec:
	{ jump thread }     // 0x00 reset
	{ jump vec }        // 0x04
	{ jump vec }        // 0x08 precise
	{ jump vec }        // 0x0c
	{ jump vec }        // 0x10
	{ jump vec }        // 0x14
	{ jump vec }        // 0x18
	{ jump vec }        // 0x1c
	{ rte }             // 0x20 trap0
	{ jump vec }        // 0x24 trap1
	{ jump vec }        // 0x28
	{ jump vec }        // 0x2c
	{ jump vec }        // 0x30
	{ jump vec }        // 0x34
	{ jump vec }        // 0x38
	{ jump vec }        // 0x3c
	{ jump vec }        // 0x40 interrupt 0
	{ jump int_h }      // 0x44 interrupt 1
	{ jump int_h }      // 0x48 interrupt 2
	{ jump int_h }      // 0x4c interrupt 3

	.data
	.p2align 2
prios:
	.word 0, 0x100000, 0x300000, 0x200000
log:
	.word 0, 0, 0, 0
hexbuf:
	.ascii "00000000"
	.string "\n"
