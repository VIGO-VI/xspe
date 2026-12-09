// sys.s - system mode from reset (Monitor, SSR.EX): EVB, the TLB and a translated load,
// tlbp, a TLB miss, rte to User, trap0. Each handler copies the S registers it checks into
// R20-R24 (QEMU's log shows the GPRs). Not here, as qemu-system-hexagon 11.1.2 has QEMU
// idiosyncrasies there (src/isa/hexagon/README.md): a privileged instruction in User mode
// runs, an interrupt goes to EVB + 8.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##vec }
	{ evb = r0 }
	// the code's pages, global, X W R U, identity: entries 0 and 1
	{ r1 = ##_start }
	{ r1 = lsr(r1, #12) }
	{ r3 = or(r1, ##0xC0000000); r2 = asl(r1, #1) }
	{ r2 = or(r2, ##0xF0000001); r4 = #0 }
	{ tlbw(r3:2, r4) }
	{ r3 = add(r3, #1); r2 = add(r2, #2); r4 = #1 }
	{ tlbw(r3:2, r4) }
	// VA 0x40000000 -> the data's page, ASID 0, R W: entry 2
	{ r1 = ##data }
	{ r1 = lsr(r1, #12) }
	{ r2 = asl(r1, #1); r3 = ##0x80040000 }
	{ r2 = or(r2, ##0x60000001); r4 = #2 }
	{ tlbw(r3:2, r4) }
	{ isync }
	// SSR <- 0: Monitor without EX; SYSCFG.MMUEN
	{ r0 = #0 }
	{ ssr = r0 }
	{ r0 = syscfg }
	{ r0 = setbit(r0, #0) }
	{ syscfg = r0 }
	{ isync }
	{ r5 = ##data }
	{ r5 = extractu(r5, #12, #0); r6 = ##0x40000000 }
	{ r10 = memw(r6 + r5 << #0) }
	{ r12 = ##0x40000 }
	{ r11 = tlbp(r12) }
	// a load without an entry: event 6
	{ r6 = ##0x60000008 }
	{ r13 = memw(r6 + #0) }
	{ jump halt }
miss_h:
	{ r20 = ssr }
	{ r21 = elr }
	{ r22 = badva }
	// to User: ELR, SSR.UM with EX, rte
	{ r0 = ##user }
	{ elr = r0 }
	{ r0 = ##0x30000 }
	{ ssr = r0 }
	{ rte }
user:
	{ r14 = #14 }
	{ trap0(#9) }
	{ jump halt }
trap_h:
	{ r23 = ssr }
	{ r24 = elr }
halt:
1:	{ jump 1b }

	.p2align 8
vec:
	{ jump halt }       // 0x00 reset
	{ jump halt }       // 0x04 imprecise
	{ jump halt }       // 0x08 precise
	{ jump halt }       // 0x0c
	{ jump halt }       // 0x10 TLB miss X
	{ jump halt }       // 0x14
	{ jump miss_h }     // 0x18 TLB miss RW
	{ jump halt }       // 0x1c
	{ jump trap_h }     // 0x20 trap0
	{ jump halt }       // 0x24 trap1
	{ jump halt }       // 0x28
	{ jump halt }       // 0x2c
	{ jump halt }       // 0x30
	{ jump halt }       // 0x34
	{ jump halt }       // 0x38
	{ jump halt }       // 0x3c
	{ jump halt }       // 0x40 interrupt 0
	{ jump halt }       // 0x44 interrupt 1
	{ jump halt }       // 0x48
	.p2align 2
data:
	.word 0x13579bdf
