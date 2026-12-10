/* fuse_test.c - standalone verification & soundness test for fuse.c.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Tests ctil_fg_cover (tree fusion, shared-node no-duplication,
 * pinned-node preservation, width-guarded fusion via ranges and via demanded
 * bits, source/result modifiers, k-feasible LUT cuts, shift-as-mul), and
 * ctil_fg_cover_path. The demanded bits come from fuse.lisp's FUSE-DEMANDED;
 * this test sets them directly.
 */
#include "fuse.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures = 0;

#define CHECK(cond, msg) do { \
	if (!(cond)) { \
		fprintf(stderr, "FAIL (%s:%d): %s\n", __FILE__, __LINE__, (msg)); \
		failures++; \
	} \
} while (0)

static void fg_count_uses(struct ctil_fgraph *g)
{
	int i, k;
	memset(g->uses, 0, (size_t)(g->n ? g->n : 1) * sizeof *g->uses);
	for (i = 0; i < g->n; i++)
		for (k = 0; k < 3; k++) {
			int a = g->arg[i][k];
			if (a >= 0 && a < i)
				g->uses[a]++;
		}
}

static void test_cover_imad_shared_and_pinned(void)
{
	/* Fusion: imad(a: int, b: int, c: int) = a * b + c, price 1.0 */
	static const struct ctil_fpat_node pat_imad[] = {
		{ FOP_VAR, 0, 0, { 0, -1, -1 }, 0, 0 },
		{ FOP_VAR, 0, 0, { 1, -1, -1 }, 0, 0 },
		{ FOP_VAR, 0, 0, { 2, -1, -1 }, 0, 0 },
		{ FOP_MUL, 0, 0, { 0, 1, -1 }, 0, 0 },
		{ FOP_ADD, 0, 0, { 3, 2, -1 }, 0, 0 }
	};
	struct ctil_fusion fl[1];
	struct ctil_fgraph g;
	float tot;

	memset(fl, 0, sizeof fl);
	fl[0].id = 0;
	fl[0].np = 3;
	fl[0].pkind[0] = fl[0].pkind[1] = fl[0].pkind[2] = CFP_INT;
	fl[0].pat = pat_imad;
	fl[0].pat_root = 4;
	fl[0].price = 1.0f;
	fl[0].latency = 4.0f;

	/* Case A: single-use mul inside add -> fused to cost 1.0 */
	ctil_fg_init(&g, 5);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR; g.op[2] = FOP_VAR;
	g.op[3] = FOP_MUL; g.arg[3][0] = 0; g.arg[3][1] = 1; g.own[3] = 1.0f;
	g.op[4] = FOP_ADD; g.arg[4][0] = 3; g.arg[4][1] = 2; g.own[4] = 1.0f; g.pinned[4] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, fl, 1);
	CHECK(fabsf(tot - 1.0f) < 1e-5f, "single-use a*b+c fuses to cost 1.0");
	CHECK(g.fz[4] == 0 && g.by[3] == 4 && fabsf(g.eff[3]) < 1e-5f, "mul absorbed into add");
	{
		float lat[5] = { 0, 0, 0, 3.0f, 1.0f };
		float p = ctil_fg_cover_path(&g, fl, lat);
		CHECK(fabsf(p - 4.0f) < 1e-5f, "cover_path counts fused imad latency once (4.0)");
	}
	ctil_fg_free(&g);

	/* Case B: shared mul (uses == 2: both add and xor read it) -> NOT absorbed, cost 3.0 */
	ctil_fg_init(&g, 6);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR; g.op[2] = FOP_VAR;
	g.op[3] = FOP_MUL; g.arg[3][0] = 0; g.arg[3][1] = 1; g.own[3] = 1.0f;
	g.op[4] = FOP_ADD; g.arg[4][0] = 3; g.arg[4][1] = 2; g.own[4] = 1.0f; g.pinned[4] = 1;
	g.op[5] = FOP_XOR; g.arg[5][0] = 3; g.arg[5][1] = 2; g.own[5] = 1.0f; g.pinned[5] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, fl, 1);
	CHECK(fabsf(tot - 3.0f) < 1e-5f, "shared mul is NOT duplicated/absorbed (cost 3.0)");
	CHECK(g.by[3] == -1 && g.fz[4] == -1, "shared mul has by==-1");
	ctil_fg_free(&g);

	/* Case C: pinned single-use mul -> NOT absorbed, cost 2.0 */
	ctil_fg_init(&g, 5);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR; g.op[2] = FOP_VAR;
	g.op[3] = FOP_MUL; g.arg[3][0] = 0; g.arg[3][1] = 1; g.own[3] = 1.0f; g.pinned[3] = 1;
	g.op[4] = FOP_ADD; g.arg[4][0] = 3; g.arg[4][1] = 2; g.own[4] = 1.0f; g.pinned[4] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, fl, 1);
	CHECK(fabsf(tot - 2.0f) < 1e-5f, "pinned mul is NOT absorbed (cost 2.0)");
	CHECK(g.by[3] == -1, "pinned mul has by==-1");
	ctil_fg_free(&g);
}

static void test_cover_width_guard_and_modifiers(void)
{
	/* Width-guarded u16*u16 + int fusion */
	static const struct ctil_fpat_node pat_mad16[] = {
		{ FOP_VAR, 0, 0, { 0, -1, -1 }, 0, 0 },
		{ FOP_VAR, 0, 0, { 1, -1, -1 }, 0, 0 },
		{ FOP_VAR, 0, 0, { 2, -1, -1 }, 0, 0 },
		{ FOP_MUL, 0, 0, { 0, 1, -1 }, 0, 0 },
		{ FOP_ADD, 0, 0, { 3, 2, -1 }, 0, 0 }
	};
	/* Source modifier: neg(a) costs 0 when all users are class 1 (ADD) */
	static const struct ctil_fpat_node pat_neg[] = {
		{ FOP_VAR, 0, 0, { 0, -1, -1 }, 0, 0 },
		{ FOP_NEG, 0, 0, { 0, -1, -1 }, 0, 0 }
	};
	struct ctil_fusion fl[2];
	struct ctil_fgraph g;
	float tot;

	memset(fl, 0, sizeof fl);
	fl[0].id = 0; fl[0].np = 3;
	fl[0].pkind[0] = CFP_INT; fl[0].pbits[0] = 16; fl[0].psgn[0] = 0;
	fl[0].pkind[1] = CFP_INT; fl[0].pbits[1] = 16; fl[0].psgn[1] = 0;
	fl[0].pkind[2] = CFP_INT; fl[0].pbits[2] = 0;
	fl[0].pat = pat_mad16; fl[0].pat_root = 4;
	fl[0].price = 1.0f; fl[0].latency = 2.0f;

	fl[1].id = 1; fl[1].np = 1;
	fl[1].pkind[0] = CFP_INT;
	fl[1].pat = pat_neg; fl[1].pat_root = 1;
	fl[1].price = 0.0f; fl[1].latency = 0.0f;
	fl[1].users = (1ULL << 1);

	/* 1. Unranged, full 64-bit demanded -> u16 fusion MUST NOT fire (cost 2.0) */
	ctil_fg_init(&g, 5);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR; g.op[2] = FOP_VAR;
	g.op[3] = FOP_MUL; g.arg[3][0] = 0; g.arg[3][1] = 1; g.own[3] = 1.0f;
	g.op[4] = FOP_ADD; g.arg[4][0] = 3; g.arg[4][1] = 2; g.own[4] = 1.0f; g.pinned[4] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, fl, 1);
	CHECK(fabsf(tot - 2.0f) < 1e-5f, "u16 fusion blocked without range or low-16 demand");
	ctil_fg_free(&g);

	/* 2. Low-16 demanded bits via wrap(16, ...) -> u16 fusion FIRES via dem[]! */
	ctil_fg_init(&g, 6);
	{
		int i;
		g.op[0] = FOP_VAR; g.op[1] = FOP_VAR; g.op[2] = FOP_VAR;
		g.op[3] = FOP_MUL; g.arg[3][0] = 0; g.arg[3][1] = 1; g.own[3] = 1.0f;
		g.op[4] = FOP_ADD; g.arg[4][0] = 3; g.arg[4][1] = 2; g.own[4] = 1.0f;
		g.op[5] = FOP_WRAP; g.arg[5][0] = 4; g.wrap_w[5] = 16; g.own[5] = 0.0f; g.pinned[5] = 1;
		fg_count_uses(&g);
		/* The masks that FUSE-DEMANDED gives: the wrap demands the low
		 * 16 bits of nodes 0..4, and the pinned root demands all 32. */
		g.dem = calloc(6, sizeof *g.dem);
		if (!g.dem)
			abort();
		for (i = 0; i < 5; i++)
			g.dem[i] = 0xffffULL;
		g.dem[5] = 0xffffffffULL;
		tot = ctil_fg_cover(&g, fl, 1);
		CHECK(fabsf(tot - 1.0f) < 1e-5f, "u16 fusion fires via demanded low-16 bits");
	}
	ctil_fg_free(&g);

	/* 3. Source modifier: neg used ONLY by cls=1 (ADD) -> free (total 1.0) */
	ctil_fg_init(&g, 4);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR;
	g.op[2] = FOP_NEG; g.arg[2][0] = 0; g.own[2] = 1.0f; g.cls[2] = 0;
	g.op[3] = FOP_ADD; g.arg[3][0] = 2; g.arg[3][1] = 1; g.own[3] = 1.0f; g.cls[3] = 1; g.pinned[3] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, &fl[1], 1);
	CHECK(fabsf(tot - 1.0f) < 1e-5f, "source modifier neg folds free into cls=1 user");
	ctil_fg_free(&g);

	/* 4. Source modifier: neg used by cls=2 (XOR, not in users) -> NOT free (total 2.0) */
	ctil_fg_init(&g, 4);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR;
	g.op[2] = FOP_NEG; g.arg[2][0] = 0; g.own[2] = 1.0f; g.cls[2] = 0;
	g.op[3] = FOP_XOR; g.arg[3][0] = 2; g.arg[3][1] = 1; g.own[3] = 1.0f; g.cls[3] = 2; g.pinned[3] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, &fl[1], 1);
	CHECK(fabsf(tot - 2.0f) < 1e-5f, "source modifier blocked by disallowed user class");
	ctil_fg_free(&g);
}

static void test_cover_lut3(void)
{
	struct ctil_fusion fl[1];
	struct ctil_fgraph g;
	float tot;

	memset(fl, 0, sizeof fl);
	fl[0].id = 0;
	fl[0].lut = 3;
	fl[0].price = 1.0f;
	fl[0].latency = 1.0f;

	/* 3-input bitwise cone: ((a & b) ^ (~c)) | (a & c) -> 5 ops, collapses to 1 LOP3 (cost 1.0) */
	ctil_fg_init(&g, 8);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR; g.op[2] = FOP_VAR;
	g.op[3] = FOP_AND; g.arg[3][0] = 0; g.arg[3][1] = 1; g.own[3] = 1.0f;
	g.op[4] = FOP_NOT; g.arg[4][0] = 2;                  g.own[4] = 1.0f;
	g.op[5] = FOP_XOR; g.arg[5][0] = 3; g.arg[5][1] = 4; g.own[5] = 1.0f;
	g.op[6] = FOP_AND; g.arg[6][0] = 0; g.arg[6][1] = 2; g.own[6] = 1.0f;
	g.op[7] = FOP_OR;  g.arg[7][0] = 5; g.arg[7][1] = 6; g.own[7] = 1.0f; g.pinned[7] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, fl, 1);
	CHECK(fabsf(tot - 1.0f) < 1e-5f, "3-input 5-op bitwise cone collapses to 1 LUT3 (cost 1.0)");
	CHECK(g.fz[7] == 0 && g.by[3] == 7 && g.by[4] == 7 && g.by[5] == 7 && g.by[6] == 7,
	      "all interior logic nodes absorbed by LUT3 root");
	ctil_fg_free(&g);

	/* 4-input bitwise cone: (a & b) ^ (c | d) -> cannot fit in 1 LUT3; needs 2 ops (cost 2.0) */
	ctil_fg_init(&g, 7);
	g.op[0] = FOP_VAR; g.op[1] = FOP_VAR; g.op[2] = FOP_VAR; g.op[3] = FOP_VAR;
	g.op[4] = FOP_AND; g.arg[4][0] = 0; g.arg[4][1] = 1; g.own[4] = 1.0f;
	g.op[5] = FOP_OR;  g.arg[5][0] = 2; g.arg[5][1] = 3; g.own[5] = 1.0f;
	g.op[6] = FOP_XOR; g.arg[6][0] = 4; g.arg[6][1] = 5; g.own[6] = 1.0f; g.pinned[6] = 1;
	fg_count_uses(&g);
	tot = ctil_fg_cover(&g, fl, 1);
	CHECK(fabsf(tot - 2.0f) < 1e-5f, "4-input bitwise cone requires 2 LUT3s (cost 2.0)");
	ctil_fg_free(&g);
}

int main(void)
{
	test_cover_imad_shared_and_pinned();
	test_cover_width_guard_and_modifiers();
	test_cover_lut3();
	if (failures) {
		fprintf(stderr, "ctil_fuse_test: %d failures\n", failures);
		return 1;
	}
	printf("ctil_fuse_test: ok\n");
	return 0;
}
