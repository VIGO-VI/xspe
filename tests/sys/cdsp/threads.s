// threads.s - six threads: thread 0 starts 1-5 (start), each adds its HTID + 1 to a counter
// with memw_locked, writes its slot, and stops; thread 1 first waits until thread 0 resumes it.
// Thread 0 then prints the counter and the slots, and stops: the run ends with its R2 (5).
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##vec }
	{ evb = r0 }
	{ r0 = #0 }
	{ ssr = r0 }
	{ r0 = #0x3e }
	{ start(r0) }
	// wait until thread 1 waits (MODECTL.W bit 17), then resume it
1:	{ r1 = modectl }
	{ p0 = tstbit(r1, #17) }
	{ if (!p0) jump 1b }
	{ r0 = #2 }
	{ resume(r0) }
	// wait until the counter is 1+2+3+4+5+6-1 = 20 (threads 1-5 add 2..6)
	{ r3 = ##count }
2:	{ r1 = memw(r3+#0) }
	{ p0 = cmp.eq(r1, #20) }
	{ if (!p0) jump 2b }
	// print the counter and the five slots
	{ r10 = ##count; r11 = #7 }
3:	{ r12 = memw(r10++#4); call hex8 }
	{ r11 = add(r11, #-1) }
	{ p0 = cmp.eq(r11, #0) }
	{ if (!p0) jump 3b }
	{ r2 = #5 }
	{ stop(r0) }
4:	{ jump 4b }

// a started thread (from EVB + 0): r1 its HTID
thread:
	{ r1 = htid }
	{ p0 = cmp.eq(r1, #1) }
	{ if (p0) jump wt }
add:
	{ r3 = ##count; r4 = add(r1, #1) }
5:	{ r5 = memw_locked(r3) }
	{ r5 = add(r5, r4) }
	{ memw_locked(r3, p1) = r5 }
	{ if (!p1) jump 5b }
	{ r6 = ##slots; r7 = mpyi(r1, r1) }
	{ r7 = add(r7, #0x100) }
	{ memw(r6+r1<<#2) = r7 }
	{ stop(r0) }
6:	{ jump 6b }
wt:
	{ wait(r0) }
	{ jump add }

// hex8: print r12 as 8 hex digits and a newline
hex8:
	{ r20 = ##hexbuf; loop0(7f, #8) }
7:	{ r25 = extractu(r12, #4, #28); r12 = asl(r12, #4) }
	{ r26 = add(r25, #48); p2 = cmp.gtu(r25, #9) }
	{ if (p2) r26 = add(r25, #87) }
	{ memb(r20++#1) = r26 }:endloop0
	{ r0 = #4; r1 = ##hexbuf }
	{ trap0(#0) }
	{ jumpr r31 }

	.p2align 8
vec:
	{ jump thread }     // 0x00 reset
	{ jump vec }
	{ jump vec }        // 0x08 precise
	{ jump vec }
	{ jump vec }
	{ jump vec }
	{ jump vec }
	{ jump vec }
	{ rte }             // 0x20 trap0

	.data
	.p2align 2
count:
	.word 0
slots:
	.word 0, 0, 0, 0, 0, 0
hexbuf:
	.ascii "00000000"
	.string "\n"
