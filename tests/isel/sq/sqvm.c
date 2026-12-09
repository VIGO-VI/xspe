/* SPDX-License-Identifier: GPL-3.0-or-later */
/* a SUBLEQ interpreter in C, lowered to SUBLEQ (tests/isel/sq): SUBLEQ on SUBLEQ
 * through the C bitcode. It runs [ESO-SUBLEQ]'s "Hello, world!" (CC0, docs/refs.md)
 * with [MK2011]'s I/O: B = -1 writes Mem[A]; a jump to a negative address halts.
 * run(steps) gives the instructions it ran, at most STEPS. */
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

static int64_t mem[64] = {
	12, 12, 3, 36, 37, 6, 37, 12, 9, 37, 37, 12, 0, -1, 15, 38, 36, 18, 12, 12, 21, 53, 37, 24,
	37, 12, 27, 37, 37, 30, 36, 12, -1, 37, 37, 0, 39, 0, -1, 72, 101, 108, 108, 111, 44, 32, 87, 111,
	114, 108, 100, 33, 10, 53};

int64_t
run(int64_t steps)
{
	int64_t pc = 0, n = 0;

	while (pc >= 0 && n < steps) {
		int64_t a = mem[pc], b = mem[pc + 1], c = mem[pc + 2];

		n++;
		if (b == -1) {
			char ch = (char)mem[a];

			out(&ch, 1);
			pc += 3;
		} else if ((mem[b] -= mem[a]) <= 0)
			pc = c;
		else
			pc += 3;
	}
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
