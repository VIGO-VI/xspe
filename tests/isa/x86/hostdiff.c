/* hostdiff.c - x86's integer, AES, carry-less and F16C vector forms on this machine's CPU: the cases of x86_hostdiff.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Writes, as Lisp (hostcases.lisp, loaded before hostdiff.lisp), each form
 * of the table below run by the host CPU (through its C intrinsic) on
 * random 256-bit operands and a random immediate, with the result: the
 * reference the generated semantics (src/isa/x86/gen) are checked against.
 * The forms are those sdmgen read from override pages (PHMINPOSUW,
 * PMINSB_PMINSW, PMADDUBSW, VCVTPH2PS, VCVTPS2PH, AESENC, AESENCLAST,
 * AESDEC, AESDECLAST, AESKEYGENASSIST, PCLMULQDQ) and AESIMC. The F16C
 * forms run under a random MXCSR (rounding control, DAZ, FTZ; every
 * exception masked) on random single and binary16 values (zeros,
 * infinities, NaNs, denormals, values near overflow and underflow), and
 * their MXCSR after is the case's too. Needs an x86-64 host with AES,
 * PCLMULQDQ, F16C and AVX2 (the build's -march=native); the VEX.256 AES and
 * carry-less forms (VAES, VPCLMULQDQ) are not in the table.
 *
 * A case: (host-case "FORM" mxcsr a b imm result mxcsr-after), a, b and
 * result 256-bit values. The operands are registers 0 and 1 holding a and
 * b: the destination register 0, the sources from register 1 (from 0 for a
 * VEX form whose destination is not a source: VPMINSB's ymm1 ymm2 ymm3 is
 * a b), as in fpdiff.c. Only the destination's width of the result is
 * compared (a legacy form keeps the bits above it, a VEX form zeroes them).
 *
 * usage: hostdiff CASES-PER-FORM SEED
 */
#include <immintrin.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint64_t state;
static uint64_t rnd(void)
{
	state ^= state << 13;
	state ^= state >> 7;
	state ^= state << 17;
	return state;
}

static uint64_t mask(int n) { return n >= 64 ? ~(uint64_t)0 : ((uint64_t)1 << n) - 1; }

/* a random value of an IEEE format of WE exponent and WM fraction bits (as fpdiff.c's) */
static uint64_t gen(int we, int wm)
{
	uint64_t emax = mask(we), bias = mask(we - 1), sign = rnd() & 1, frac = rnd() & mask(wm), e;
	switch (rnd() % 10) {
	case 0: e = 0, frac = 0; break;
	case 1: e = emax, frac = 0; break;
	case 2: e = emax, frac |= (uint64_t)1 << (wm - 1); break;
	case 3: e = emax, frac = (frac & mask(wm - 1)) | 1; break;
	case 4: e = 0, frac |= frac == 0; break;
	case 5: e = 1 + rnd() % 3; break;
	case 6: e = emax - 1 - rnd() % 2; break;
	default: e = bias - 4 + rnd() % 9; break;
	}
	return sign << (we + wm) | e << wm | frac;
}

/* a 256-bit value of lanes of W bits: 32 singles, 16 binary16 values, or (0) random bytes, half of the cases
   with lanes of the extremes (0, 1, the signed and unsigned bounds) */
static void genv(int w, uint64_t v[4])
{
	int i, k;
	for (i = 0; i < 4; i++) {
		v[i] = 0;
		if (w == 32)
			v[i] = gen(8, 23) | gen(8, 23) << 32;
		else if (w == 16)
			for (k = 0; k < 4; k++)
				v[i] |= gen(5, 10) << (16 * k);
		else if (rnd() & 1)
			v[i] = rnd();
		else
			for (k = 0; k < 8; k++) {
				static const uint8_t ext[] = {0x00, 0x01, 0x7F, 0x80, 0xFF, 0x81, 0xFE, 0x40};
				v[i] |= (uint64_t)ext[rnd() % 8] << (8 * k);
			}
	}
}

static int g_imm;
typedef __m256i (*fn)(__m256i, __m256i);
#define LO(x) _mm256_castsi256_si128(x)
#define W(x) _mm256_castsi128_si256(x)
#define F(name, expr) static __m256i name(__m256i a, __m256i b) { (void)a; (void)b; return expr; }
F(phminposuw, W(_mm_minpos_epu16(LO(b))))
F(pminsb, W(_mm_min_epi8(LO(a), LO(b)))) F(pminsw, W(_mm_min_epi16(LO(a), LO(b))))
F(vpminsb256, _mm256_min_epi8(a, b)) F(vpminsw256, _mm256_min_epi16(a, b))
F(pmaddubsw, W(_mm_maddubs_epi16(LO(a), LO(b)))) F(vpmaddubsw256, _mm256_maddubs_epi16(a, b))
F(vcvtph2ps, W(_mm_castps_si128(_mm_cvtph_ps(LO(b))))) F(vcvtph2ps256, _mm256_castps_si256(_mm256_cvtph_ps(LO(b))))
F(aesenc, W(_mm_aesenc_si128(LO(a), LO(b)))) F(aesenclast, W(_mm_aesenclast_si128(LO(a), LO(b))))
F(aesdec, W(_mm_aesdec_si128(LO(a), LO(b)))) F(aesdeclast, W(_mm_aesdeclast_si128(LO(a), LO(b))))
F(aesimc, W(_mm_aesimc_si128(LO(b))))
/* the forms with an immediate (a constant in the intrinsic: a switch over every value the form reads) */
#define C1(e, i) case i: return e(i);
#define C4(e, i) C1(e, i) C1(e, i + 1) C1(e, i + 2) C1(e, i + 3)
#define C16(e, i) C4(e, i) C4(e, i + 4) C4(e, i + 8) C4(e, i + 12)
#define C64(e, i) C16(e, i) C16(e, i + 16) C16(e, i + 32) C16(e, i + 48)
#define C256(e) C64(e, 0) C64(e, 64) C64(e, 128) C64(e, 192)
#define IMM(name, cases, e) static __m256i name(__m256i a, __m256i b) { (void)a; (void)b; switch (g_imm) { cases(e) } abort(); }
#define CVTPS2PH(i) W(_mm_cvtps_ph(_mm_castsi128_ps(LO(b)), i))
#define CVTPS2PH256(i) W(_mm256_cvtps_ph(_mm256_castsi256_ps(b), i))
#define KEYGEN(i) W(_mm_aeskeygenassist_si128(LO(b), i))
#define CLMUL(i) W(_mm_clmulepi64_si128(LO(a), LO(b), i))
IMM(vcvtps2ph, C256, CVTPS2PH) IMM(vcvtps2ph256, C256, CVTPS2PH256) IMM(aeskeygenassist, C256, KEYGEN)
IMM(pclmulqdq, C256, CLMUL)

static const struct {
	const char *form;
	int w;	 /* the operands' lanes: 32 singles, 16 binary16, 0 bytes */
	int imm; /* 1: an immediate */
	fn f;
} forms[] = {
	{"PHMINPOSUW.XMM.XMM/M128", 0, 0, phminposuw},
	{"VPHMINPOSUW.XMM.XMM/M128", 0, 0, phminposuw},
	{"PMINSB.XMM.XMM/M128", 0, 0, pminsb},
	{"VPMINSB.XMM.XMM.XMM/M128", 0, 0, pminsb},
	{"VPMINSB.YMM.YMM.YMM/M256", 0, 0, vpminsb256},
	{"PMINSW.XMM.XMM/M128", 0, 0, pminsw},
	{"VPMINSW.XMM.XMM.XMM/M128", 0, 0, pminsw},
	{"VPMINSW.YMM.YMM.YMM/M256", 0, 0, vpminsw256},
	{"PMADDUBSW.XMM.XMM/M128", 0, 0, pmaddubsw},
	{"VPMADDUBSW.XMM.XMM.XMM/M128", 0, 0, pmaddubsw},
	{"VPMADDUBSW.YMM.YMM.YMM/M256", 0, 0, vpmaddubsw256},
	{"VCVTPH2PS.XMM.XMM/M64", 16, 0, vcvtph2ps},
	{"VCVTPH2PS.YMM.XMM/M128", 16, 0, vcvtph2ps256},
	{"VCVTPS2PH.XMM/M64.XMM.IMM8", 32, 1, vcvtps2ph},
	{"VCVTPS2PH.XMM/M128.YMM.IMM8", 32, 1, vcvtps2ph256},
	{"AESENC.XMM.XMM/M128", 0, 0, aesenc},
	{"VAESENC.XMM.XMM.XMM/M128", 0, 0, aesenc},
	{"AESENCLAST.XMM.XMM/M128", 0, 0, aesenclast},
	{"VAESENCLAST.XMM.XMM.XMM/M128", 0, 0, aesenclast},
	{"AESDEC.XMM.XMM/M128", 0, 0, aesdec},
	{"VAESDEC.XMM.XMM.XMM/M128", 0, 0, aesdec},
	{"AESDECLAST.XMM.XMM/M128", 0, 0, aesdeclast},
	{"VAESDECLAST.XMM.XMM.XMM/M128", 0, 0, aesdeclast},
	{"AESIMC.XMM.XMM/M128", 0, 0, aesimc},
	{"VAESIMC.XMM.XMM/M128", 0, 0, aesimc},
	{"AESKEYGENASSIST.XMM.XMM/M128.IMM8", 0, 1, aeskeygenassist},
	{"VAESKEYGENASSIST.XMM.XMM/M128.IMM8", 0, 1, aeskeygenassist},
	{"PCLMULQDQ.XMM.XMM/M128.IMM8", 0, 1, pclmulqdq},
	{"VPCLMULQDQ.XMM.XMM.XMM/M128.IMM8", 0, 1, pclmulqdq},
};

static volatile uint64_t va[4], vb[4];

int main(int argc, char **argv)
{
	int n = argc > 1 ? atoi(argv[1]) : 20, i, k, total = 0;
	unsigned csr0 = _mm_getcsr();
	state = argc > 2 ? strtoull(argv[2], NULL, 0) * 0x9E3779B97F4A7C15ull | 1 : 1;
	printf(";; generated by tests/isa/x86/hostdiff.c (seed %s) on this machine's CPU: see there\n",
	       argc > 2 ? argv[2] : "1");
	printf("(in-package :isa.x86)\n(defparameter *host-cases* nil)\n");
	printf("(defmacro host-case (&rest c) `(push ',c *host-cases*))\n");
	for (k = 0; k < (int)(sizeof forms / sizeof forms[0]); k++)
		for (i = 0; i < n; i++) {
			uint64_t a[4], b[4], r[4];
			/* rounding control, DAZ, FTZ at random; every exception masked, no flag set */
			unsigned csr = 0x1F80u | (unsigned)(rnd() % 4) << 13 | (unsigned)(rnd() & 1) << 6 |
				       (unsigned)(rnd() & 1) << 15, after;
			__m256i x, y, z;
			genv(forms[k].w, a);
			genv(forms[k].w, b);
			g_imm = forms[k].imm ? (int)(rnd() % 256) : 0;
			va[0] = a[0], va[1] = a[1], va[2] = a[2], va[3] = a[3];
			vb[0] = b[0], vb[1] = b[1], vb[2] = b[2], vb[3] = b[3];
			memcpy(&x, (const void *)va, 32);
			memcpy(&y, (const void *)vb, 32);
			_mm_setcsr(csr);
			z = forms[k].f(x, y);
			after = _mm_getcsr();
			_mm_setcsr(csr0);
			memcpy(r, &z, 32);
			printf("(host-case \"%s\" #x%X #x%016llX%016llX%016llX%016llX #x%016llX%016llX%016llX%016llX %d "
			       "#x%016llX%016llX%016llX%016llX #x%X)\n",
			       forms[k].form, csr, (unsigned long long)a[3], (unsigned long long)a[2],
			       (unsigned long long)a[1], (unsigned long long)a[0], (unsigned long long)b[3],
			       (unsigned long long)b[2], (unsigned long long)b[1], (unsigned long long)b[0], g_imm,
			       (unsigned long long)r[3], (unsigned long long)r[2], (unsigned long long)r[1],
			       (unsigned long long)r[0], after);
			total++;
		}
	printf(";; %d cases\n", total);
	return 0;
}
