// fp.s - single and double precision: arithmetic, NaNs, min/max, compares, conversions,
// USR's rounding (FPRND) and sticky flags. The FP trap enables stay 0.
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r2 = ##0x3fc00000; r3 = ##0x40100000 }
	{ r0 = sfadd(r2, r3) }
	{ r4 = ##0x3f800000; r5 = ##0x33800000 }
	{ r1 = sfadd(r4, r5) }
	{ r6 = ##0x7f800000; r7 = #0 }
	{ r8 = sfmpy(r6, r7) }
	{ r9 = ##0x7fc00000 }
	{ r10 = sfmax(r9, r3); r11 = sfmin(r2, r3) }
	{ r12 = ##0xc0200000 }
	{ r13 = convert_sf2w(r12) }
	{ r14 = convert_sf2w(r12):chop }
	{ r15 = convert_sf2uw(r12) }
	{ r16 = ##16777217 }
	{ r16 = convert_w2sf(r16) }
	{ p0 = sfcmp.gt(r3, r2); p1 = sfcmp.eq(r9, r9) }
	{ p2 = sfcmp.uo(r9, r2); p3 = sfclass(r5, #2) }
	{ r17 = p3:0 }
	{ r19:18 = convert_sf2df(r2) }
	{ r21:20 = dfadd(r19:18, r19:18) }
	{ r22 = convert_df2sf(r21:20) }
	{ r24 = r12; r25 = r12 }
	{ r23 = usr }
	// FPRND upward, flags cleared
	{ r0 = ##0x00c00000 }
	{ usr = r0 }
	{ r26 = sfadd(r4, r5) }
	{ r27 = convert_sf2w(r12) }
	{ r28 = sfmpy(r5, r5) }
	{ r30 = ##0x7f000000 }
	{ r31 = sfmpy(r30, r30) }
	{ r29 = usr }
1:	{ jump 1b }
