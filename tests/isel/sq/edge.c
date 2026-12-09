/* SPDX-License-Identifier: GPL-3.0-or-later */
/* the edges of src/isel/sq.lisp's operations, lowered to SUBLEQ (tests/isel/sq): the
 * zero and sign tests at -2^63, compares across the sign, unsigned quotients by
 * divisors of 2^63 and more, shifts by 0 and 63, products that wrap. Each line is
 * a value in hexadecimal; the native build's lines are the reference. */
#include <stdint.h>

#ifdef __xspe_cc__
#include <xcc/sys.h>
static void
out(const char *p, long n)
{
	__xcc_sys(XCC_SYS_WRITE, 1, (long long)(uintptr_t)p, n, 0, 0, 0);
}
#else
#include <unistd.h>
static void
out(const char *p, long n)
{
	(void)!write(1, p, (size_t)n);
}
#endif

static char buf[16384];
static int n;

static void
hex(uint64_t v)
{
	int i;

	for (i = 60; i >= 0; i -= 4)
		buf[n++] = "0123456789abcdef"[(v >> i) & 15];
	buf[n++] = '\n';
}

static volatile uint64_t vals[] = {0, 1, 2, 0x7fffffffffffffffull, 0x8000000000000000ull,
	0x8000000000000001ull, 0xffffffffffffffffull, 0xfffffffffffffffeull, 0x123456789abcdef0ull, 10};

int64_t
run(int64_t arg)
{
	unsigned i, j;

	(void)arg;
	for (i = 0; i < sizeof vals / sizeof vals[0]; i++) {
		uint64_t a = vals[i];
		int64_t s = (int64_t)a;

		hex((uint64_t)(a == 0) | (uint64_t)(s < 0) << 1 | (uint64_t)(s <= 0) << 2 | (uint64_t)(s > 0) << 3);
		hex(a >> 63 | (uint64_t)(s >> 63) << 8 | (a << 63) >> 4);
		for (j = 0; j < sizeof vals / sizeof vals[0]; j++) {
			uint64_t b = vals[j];
			int64_t t = (int64_t)b;

			hex((uint64_t)(a < b) | (uint64_t)(s < t) << 1 | (uint64_t)(a == b) << 2 | (uint64_t)(s <= t) << 3);
			hex(a * b);
			if (b)
				hex(a / b ^ a % b << 1);
			if (t && !(s == INT64_MIN && t == -1))
				hex((uint64_t)(s / t) ^ (uint64_t)(s % t) << 1);
			hex((a & b) ^ (a | b) << 1 ^ (a ^ b) << 2);
		}
	}
	out(buf, n);
	return n;
}

#ifndef __xspe_cc__
int
main(void)
{
	run(ARG);
	return 0;
}
#endif
