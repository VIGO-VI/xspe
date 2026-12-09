/* hidgame.c - hidgame.lisp's cases through the dos back end's C (tools/ctil/resolute/hid/hid.h
 * ctil_hid_gameport_axis, _lo, _hi): the same lines, against the same golden (tests/golden/lib_hidgame.out).
 * SPDX-License-Identifier: GPL-3.0-or-later */
#include <stdio.h>
#include <inttypes.h>

#include "../../tools/ctil/resolute/hid/hid.h"

int main(void)
{
	static const uint64_t mids[] = {574200, 578000, 1000};
	unsigned i, k;
	for (i = 0; i < 3; i++) {
		uint64_t mid = mids[i], lo = ctil_hid_gameport_lo(mid), hi = ctil_hid_gameport_hi(mid);
		uint64_t raws[] = {0, 1, lo, lo + 1, (lo + mid) / 2, mid - 1, mid, mid + 1, (mid + hi) / 2, hi - 1, hi, hi + 1,
				   hi * 2};
		printf("mid %" PRIu64 ": lo %" PRIu64 " hi %" PRIu64 "\n", mid, lo, hi);
		for (k = 0; k < sizeof raws / sizeof raws[0]; k++)
			printf("  %" PRIu64 " -> %d\n", raws[k], ctil_hid_gameport_axis(raws[k], lo, mid, hi));
	}
	printf("no centre: %d %d\n", ctil_hid_gameport_axis(500, 600, 600, 900), ctil_hid_gameport_axis(500, 100, 600, 600));
	return 0;
}
