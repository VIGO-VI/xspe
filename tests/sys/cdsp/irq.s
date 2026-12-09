// irq.s - the L2VIC and the QTimer, their interrupts to thread 0 (src/sys/adsp/dev.lisp).
// GIE, SSR.IE, IMASK 0; each interrupt's handler (CPU interrupts 2 and 4, the L2VIC's VID
// groups 0 and 2) logs VID, VID1, ELR, the cause, INT_STATUS, INT_ENABLE and INT_PENDING,
// stops timer frame 0 (CNTP_CTL 0: its level then leaves the L2VIC's pending bit), ends the
// interrupt with ciad and logs INT_STATUS again. Then:
//   A  irq 10, edge, group 0: TYPE, ENABLE_SET, SOFT_INT -> CPU interrupt 2, irq 10 disabled
//   B  irq 33, edge, group 2 (INT_GRPn_0's field): the fast L2VIC's enable and soft interrupt
//      -> CPU interrupt 4, VID1's low half 33
//   C  irq 40, level: SOFT_INT pends only edge-triggered interrupts, nothing happens
//   D  the QTimer's access-control frame and frame 0's constants
//   E  frame 0 (L2VIC input 2, level): TVAL 1920 (100 us), CTL enable, wait -> CPU interrupt
//      2 with VID 2; afterwards the count has reached CVAL, CTL reads ISTAT, TIMERLO moved
// Each trigger's packet jumps, so that QEMU's translation block ends where the interrupt is
// taken, and ELR is the same in both. Thread 0 then prints the log, a word a line, and exits 7.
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
	{ r24 = ##log }
	{ r16 = ##0x0a390000 }          // the L2VIC
	{ r17 = ##0x0a3a0000 }          // the QTimer's access-control frame
	{ r18 = ##0x0a3a1000 }          // timer frame 0
	{ r19 = ##0x099e0000 }          // the fast L2VIC
	// A
	{ r2 = ##0x400 }
	{ memw(r16+#0x280) = r2 }       // INT_TYPE[0]: edge
	{ memw(r16+#0x200) = r2 }       // INT_ENABLE_SET[0]
	{ memw(r16+#0x480) = r2; jump 1f }  // SOFT_INT[0]
1:	{ r2 = memw(r16+#0x100) }       // INT_ENABLE[0]: 10 disabled by its delivery
	{ memw(r24++#4) = r2 }
	// B
	{ r2 = #0xa0 }                  // irq 33's field (bits 7-4): enable (8), group 2
	{ memw(r16+#0x604) = r2 }       // INT_GRPn_0[1]
	{ r2 = #2 }
	{ memw(r16+#0x284) = r2 }       // INT_TYPE[1]: 33 edge
	{ r2 = #33 }
	{ memw(r19+#0) = r2 }           // fast: enable 33
	{ r2 = ##0x20021 }
	{ memw(r19+#0) = r2; jump 2f }  // fast: soft interrupt 33
2:	{ r2 = s22 }                    // VID1
	{ memw(r24++#4) = r2 }
	// C
	{ r2 = ##0x100 }
	{ memw(r16+#0x204) = r2 }       // enable 40, level
	{ memw(r16+#0x484) = r2; jump 3f }
3:	{ r2 = memw(r16+#0x504) }       // INT_PENDING[1]: 0
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r16+#0x104) }       // INT_ENABLE[1]: 0x100
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r16+#0x384) }       // INT_STATUS[1]: 0
	{ memw(r24++#4) = r2 }
	{ r2 = ##0x100 }
	{ memw(r16+#0x184) = r2 }       // INT_ENABLE_CLEAR[1]
	{ r2 = memw(r16+#0x104) }
	{ memw(r24++#4) = r2 }
	// D
	{ r2 = memw(r17+#0) }           // CNTFRQ
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r17+#4) }           // CNTSR
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r17+#8) }           // CNTTID
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r17+#0x40) }        // CNTACR0
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r17+#0xfd0) }       // the version
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r18+#0x10) }        // frame 0's CNT_FREQ
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r18+#0xfd0) }
	{ memw(r24++#4) = r2 }
	{ r2 = memw(r18+#0x2c) }        // CNTP_CTL: 0
	{ memw(r24++#4) = r2 }
	// E
	{ r2 = #4 }
	{ memw(r16+#0x200) = r2 }       // enable irq 2 (level)
	{ r6 = s56 }                    // TIMERLO
	{ r2 = #1920 }
	{ memw(r18+#0x28) = r2 }        // TVAL
	{ r2 = #1 }
	{ memw(r18+#0x2c) = r2 }        // CTL: enable
	{ r2 = memw(r18+#0x2c) }
	{ memw(r24++#4) = r2 }          // 1
	{ r0 = #1 }
	{ wait(r0) }
	{ r2 = memw(r18+#0) }           // CNTPCT_LO
	{ r3 = memw(r18+#0x20) }        // CVAL_LO
	{ p0 = cmp.gtu(r3, r2) }
	{ r4 = mux(p0, #0, #1) }
	{ memw(r24++#4) = r4 }          // 1: the count reached CVAL
	{ r2 = memw(r18+#0x2c) }
	{ memw(r24++#4) = r2 }          // 4: ISTAT, the level kept
	{ r7 = s56 }
	{ p0 = cmp.gtu(r6, r7) }
	{ r4 = mux(p0, #0, #1) }
	{ memw(r24++#4) = r4 }          // 1: TIMERLO moved on
	{ r2 = s21 }
	{ memw(r24++#4) = r2 }          // VID: group 0's last, 2
	// print the log
	{ r10 = ##log }
4:	{ p0 = cmp.eq(r10, r24) }
	{ if (p0) jump 5f }
	{ r12 = memw(r10++#4); call hex8 }
	{ jump 4b }
5:	{ r0 = #0x18; r2 = #7 }
	{ trap0(#0) }
6:	{ jump 6b }

// an interrupt: log, stop timer frame 0, ciad, log, rte
int_h:
	{ r20 = s21 }                   // VID
	{ memw(r24++#4) = r20 }
	{ r20 = s22 }                   // VID1
	{ memw(r24++#4) = r20 }
	{ r20 = elr }
	{ memw(r24++#4) = r20 }
	{ r20 = ssr }
	{ r20 = and(r20, #0xff) }       // the cause
	{ memw(r24++#4) = r20 }
	{ r21 = add(r20, #-0xc0) }
	{ r20 = memw(r16+#0x380) }      // INT_STATUS[0]
	{ memw(r24++#4) = r20 }
	{ r20 = memw(r16+#0x384) }      // INT_STATUS[1]
	{ memw(r24++#4) = r20 }
	{ r20 = memw(r16+#0x100) }      // INT_ENABLE[0]
	{ memw(r24++#4) = r20 }
	{ r20 = memw(r16+#0x500) }      // INT_PENDING[0]
	{ memw(r24++#4) = r20 }
	{ r20 = memw(r18+#0x2c) }       // CNTP_CTL
	{ memw(r24++#4) = r20 }
	{ r20 = #0 }
	{ memw(r18+#0x2c) = r20 }       // the timer stops: its level leaves the L2VIC
	{ r22 = #1 }
	{ r22 = asl(r22, r21) }
	{ ciad(r22) }
	{ r20 = memw(r16+#0x380) }      // INT_STATUS[0] after ciad
	{ memw(r24++#4) = r20 }
	{ rte }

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
	{ jump vec }        // 0x00 reset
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
	{ jump vec }        // 0x44 interrupt 1
	{ jump int_h }      // 0x48 interrupt 2
	{ jump vec }        // 0x4c interrupt 3
	{ jump int_h }      // 0x50 interrupt 4

	.data
	.p2align 2
hexbuf:
	.ascii "00000000\n"
	.byte 0
	.p2align 2
log:
	.space 256
