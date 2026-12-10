/* fegexpr.c - the C e-graph that rules.c's ctil_rules_derived uses, and the expression type's helper.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * What is left of feg.c, the flat-array e-graph of ucas src/egraph.c: the e-graph is now the engine
 * src/isel/fegcore.lisp (docs/ctil.md, "Engines"), which feg.lisp calls. rules.c and holes.c keep the
 * C of feg.h until they are engines too: the expression type (struct ctil_feg_expr, ctil_feg_expr_free)
 * and, for ctil_rules_derived and its test, the e-graph without its extraction. Remove this file with
 * them. The steps are those of fegcore.lisp.
 */
#include "feg.h"

#include <limits.h>
#include <stdlib.h>
#include <string.h>

#ifndef CTIL_FEG_STANDALONE
#include "lisp.h"
#endif

static void *feg_malloc(size_t sz)
{
	void *p = malloc(sz ? sz : 1);
	if (!p) {
#ifndef CTIL_FEG_STANDALONE
		ctil_error(ABSENT, "feg: out of memory");
#else
		abort();
#endif
	}
	return p;
}

static void *feg_calloc(size_t n, size_t sz)
{
	void *p = calloc(n ? n : 1, sz ? sz : 1);
	if (!p) {
#ifndef CTIL_FEG_STANDALONE
		ctil_error(ABSENT, "feg: out of memory");
#else
		abort();
#endif
	}
	return p;
}

static void *feg_realloc(void *ptr, size_t sz)
{
	void *p = realloc(ptr, sz ? sz : 1);
	if (!p) {
#ifndef CTIL_FEG_STANDALONE
		ctil_error(ABSENT, "feg: out of memory");
#else
		abort();
#endif
	}
	return p;
}

static int feg_arity(uint8_t op)
{
	switch (op) {
	case FEG_CONST:
	case FEG_VAR:
		return 0;
	case FEG_NEG:
	case FEG_NOT:
		return 1;
	case FEG_ADD:
	case FEG_SUB:
	case FEG_MUL:
	case FEG_AND:
	case FEG_OR:
	case FEG_XOR:
	case FEG_SHL:
	case FEG_SHR:
	case FEG_SAR:
	case FEG_ANDN:
	case FEG_WRAP:
	case FEG_SEXT:
		return 2;
	default:
		return 0;
	}
}

static int feg_first_is_imm(uint8_t op)
{
	return op == FEG_WRAP || op == FEG_SEXT;
}

int64_t ctil_feg_norm(int width, int64_t v)
{
	if (width <= 0 || width >= 64)
		return v;
	return (int64_t)((uint64_t)v & ((1ULL << width) - 1ULL));
}

int64_t ctil_feg_sext(int width, int64_t v)
{
	uint64_t u, sign;
	if (width <= 0 || width >= 64)
		return v;
	u = (uint64_t)v & ((1ULL << width) - 1ULL);
	sign = 1ULL << (width - 1);
	if (u & sign)
		u |= ~((1ULL << width) - 1ULL);
	return (int64_t)u;
}

static uint32_t feg_hash(uint8_t op, int32_t a, int32_t b, int64_t ki)
{
	uint64_t h = 1469598103934665603ULL;
	h = (h ^ (uint64_t)op) * 1099511628211ULL;
	h = (h ^ (uint64_t)(uint32_t)a) * 1099511628211ULL;
	h = (h ^ (uint64_t)(uint32_t)b) * 1099511628211ULL;
	if (op == FEG_CONST)
		h = (h ^ (uint64_t)ki) * 1099511628211ULL;
	h ^= h >> 33;
	return (uint32_t)h;
}

static void feg_ht_grow(struct ctil_feg *g)
{
	uint32_t ncap = g->htcap ? g->htcap * 2 : 1024;
	int32_t *nht = feg_calloc(ncap, sizeof *nht);
	uint32_t i, mask = ncap - 1;

	for (i = 0; i < g->htcap; i++) {
		int32_t e = g->ht[i];
		if (e > 0) {
			const struct ctil_feg_node *nd = &g->nd[e - 1];
			uint32_t s = feg_hash(nd->op, nd->a, nd->b, nd->ki) & mask;
			while (nht[s])
				s = (s + 1) & mask;
			nht[s] = e;
		}
	}
	free(g->ht);
	g->ht = nht;
	g->htcap = ncap;
}

static int32_t feg_ht_find(const struct ctil_feg *g, uint8_t op, int32_t a, int32_t b, int64_t ki)
{
	uint32_t mask = g->htcap - 1;
	uint32_t s = feg_hash(op, a, b, ki) & mask;
	int32_t e;

	while ((e = g->ht[s]) != 0) {
		const struct ctil_feg_node *nd = &g->nd[e - 1];
		if (nd->op == op && nd->a == a && nd->b == b && (op != FEG_CONST || nd->ki == ki))
			return e - 1;
		s = (s + 1) & mask;
	}
	return -1;
}

static void feg_ht_put(struct ctil_feg *g, int32_t idx)
{
	const struct ctil_feg_node *nd;
	uint32_t mask, s;

	if (g->htused * 2 >= g->htcap)
		feg_ht_grow(g);
	nd = &g->nd[idx];
	mask = g->htcap - 1;
	s = feg_hash(nd->op, nd->a, nd->b, nd->ki) & mask;
	while (g->ht[s])
		s = (s + 1) & mask;
	g->ht[s] = idx + 1;
	g->htused++;
}

void ctil_feg_init(struct ctil_feg *g, int width, int32_t max_nodes)
{
	memset(g, 0, sizeof *g);
	g->width = (width > 0 && width <= 64) ? width : 64;
	g->mask = g->width == 64 ? ~0ULL : (1ULL << g->width) - 1ULL;
	g->shift_to_mul = 1;
	g->max_nodes = max_nodes > 0 ? max_nodes : FEG_DEF_NODES;
	g->match_cap = FEG_DEF_MATCH;
	g->capnd = 256;
	g->nd = feg_malloc((size_t)g->capnd * sizeof *g->nd);
	g->capcls = 256;
	g->uf = feg_malloc((size_t)g->capcls * sizeof *g->uf);
	g->head = feg_malloc((size_t)g->capcls * sizeof *g->head);
	g->tail = feg_malloc((size_t)g->capcls * sizeof *g->tail);
	g->has_k = feg_calloc((size_t)g->capcls, sizeof *g->has_k);
	g->kv = feg_calloc((size_t)g->capcls, sizeof *g->kv);
	g->htcap = 1024;
	g->ht = feg_calloc(g->htcap, sizeof *g->ht);
}

void ctil_feg_free(struct ctil_feg *g)
{
	free(g->nd);
	free(g->uf);
	free(g->head);
	free(g->tail);
	free(g->has_k);
	free(g->kv);
	free(g->ht);
	memset(g, 0, sizeof *g);
}

int32_t ctil_feg_find(struct ctil_feg *g, int32_t c)
{
	int32_t r = c;
	while (g->uf[r] != r)
		r = g->uf[r];
	while (g->uf[c] != r) {
		int32_t p = g->uf[c];
		g->uf[c] = r;
		c = p;
	}
	return r;
}

static int32_t feg_new_class(struct ctil_feg *g)
{
	int32_t c = g->ncls;
	if (c == g->capcls) {
		int32_t nc = g->capcls * 2;
		g->uf = feg_realloc(g->uf, (size_t)nc * sizeof *g->uf);
		g->head = feg_realloc(g->head, (size_t)nc * sizeof *g->head);
		g->tail = feg_realloc(g->tail, (size_t)nc * sizeof *g->tail);
		g->has_k = feg_realloc(g->has_k, (size_t)nc * sizeof *g->has_k);
		g->kv = feg_realloc(g->kv, (size_t)nc * sizeof *g->kv);
		memset(g->has_k + g->capcls, 0, (size_t)(nc - g->capcls) * sizeof *g->has_k);
		memset(g->kv + g->capcls, 0, (size_t)(nc - g->capcls) * sizeof *g->kv);
		g->capcls = nc;
	}
	g->uf[c] = c;
	g->head[c] = -1;
	g->tail[c] = -1;
	g->has_k[c] = 0;
	g->kv[c] = 0;
	g->ncls++;
	return c;
}

static int feg_fold_const(int width, uint8_t op, int64_t ka, int64_t kb, int32_t wparam, int64_t *out)
{
	uint64_t ua = (uint64_t)ctil_feg_norm(width, ka);
	uint64_t ub = (uint64_t)ctil_feg_norm(width, kb);
	int64_t r = 0;

	switch (op) {
	case FEG_ADD:  r = (int64_t)(ua + ub); break;
	case FEG_SUB:  r = (int64_t)(ua - ub); break;
	case FEG_MUL:  r = (int64_t)(ua * ub); break;
	case FEG_AND:  r = (int64_t)(ua & ub); break;
	case FEG_OR:   r = (int64_t)(ua | ub); break;
	case FEG_XOR:  r = (int64_t)(ua ^ ub); break;
	case FEG_ANDN: r = (int64_t)((~ua) & ub); break;
	case FEG_NEG:  r = (int64_t)(0ULL - ua); break;
	case FEG_NOT:  r = (int64_t)(~ua); break;
	case FEG_SHL:
		if (ub >= (uint64_t)width)
			return 0;
		r = (int64_t)(ua << ub);
		break;
	case FEG_SHR:
		if (ub >= (uint64_t)width)
			return 0;
		r = (int64_t)(ua >> ub);
		break;
	case FEG_SAR:
		if (ub >= (uint64_t)width)
			return 0;
		r = ctil_feg_sext(width, (int64_t)ua) >> ub;
		break;
	case FEG_WRAP:
		if (wparam <= 0 || wparam > 64)
			return 0;
		r = ctil_feg_norm(wparam, kb);
		break;
	case FEG_SEXT:
		if (wparam <= 0 || wparam > 64)
			return 0;
		r = ctil_feg_sext(wparam, kb);
		break;
	default:
		return 0;
	}
	*out = ctil_feg_norm(width, r);
	return 1;
}

int32_t ctil_feg_add_node(struct ctil_feg *g, uint8_t op, int32_t a, int32_t b, int64_t ki)
{
	int ar = feg_arity(op);
	int32_t hit, idx, c;

	if (op == FEG_CONST) {
		a = 0;
		b = 0;
		ki = ctil_feg_norm(g->width, ki);
	} else if (op == FEG_VAR) {
		b = 0;
		ki = 0;
	} else {
		ki = 0;
		if (ar >= 1 && !feg_first_is_imm(op))
			a = ctil_feg_find(g, a);
		if (ar >= 2)
			b = ctil_feg_find(g, b);
		else
			b = -1;
	}

	hit = feg_ht_find(g, op, a, b, ki);
	if (hit >= 0)
		return ctil_feg_find(g, g->nd[hit].cid);

	if (g->nnd >= g->max_nodes)
		return -1;
	if (g->nnd == g->capnd) {
		g->capnd *= 2;
		g->nd = feg_realloc(g->nd, (size_t)g->capnd * sizeof *g->nd);
	}

	c = feg_new_class(g);
	idx = g->nnd++;
	g->nd[idx].op = op;
	g->nd[idx].a = a;
	g->nd[idx].b = b;
	g->nd[idx].ki = ki;
	g->nd[idx].cid = c;
	g->nd[idx].next = -1;
	g->head[c] = idx;
	g->tail[c] = idx;
	feg_ht_put(g, idx);

	if (op == FEG_CONST) {
		g->has_k[c] = 1;
		g->kv[c] = ki;
	} else if (ar >= 1) {
		int64_t fv = 0;
		int folded = 0;
		if (feg_first_is_imm(op)) {
			if (g->has_k[b])
				folded = feg_fold_const(g->width, op, 0, g->kv[b], a, &fv);
		} else if (ar == 1) {
			if (g->has_k[a])
				folded = feg_fold_const(g->width, op, g->kv[a], 0, 0, &fv);
		} else {
			if (g->has_k[a] && g->has_k[b])
				folded = feg_fold_const(g->width, op, g->kv[a], g->kv[b], 0, &fv);
		}
		if (folded) {
			int32_t kc = ctil_feg_add_const(g, fv);
			if (kc >= 0)
				ctil_feg_union(g, c, kc);
			c = ctil_feg_find(g, c);
		}
	}
	return c;
}

int32_t ctil_feg_add_const(struct ctil_feg *g, int64_t v)
{
	return ctil_feg_add_node(g, FEG_CONST, 0, 0, v);
}

int32_t ctil_feg_add_var(struct ctil_feg *g, int32_t var_id)
{
	return ctil_feg_add_node(g, FEG_VAR, var_id, 0, 0);
}

int ctil_feg_union(struct ctil_feg *g, int32_t a, int32_t b)
{
	if (a < 0 || b < 0)
		return 0;
	a = ctil_feg_find(g, a);
	b = ctil_feg_find(g, b);
	if (a == b)
		return 0;
	if (b < a) {
		int32_t t = a;
		a = b;
		b = t;
	}
	g->uf[b] = a;
	if (g->head[b] >= 0) {
		if (g->head[a] < 0) {
			g->head[a] = g->head[b];
			g->tail[a] = g->tail[b];
		} else {
			g->nd[g->tail[a]].next = g->head[b];
			g->tail[a] = g->tail[b];
		}
		g->head[b] = -1;
		g->tail[b] = -1;
	}
	if (g->has_k[b] && !g->has_k[a]) {
		g->has_k[a] = 1;
		g->kv[a] = g->kv[b];
	}
	return 1;
}

/* Rebuild congruence closure & hash-cons table (matches ucas/src/egraph.c). */
int ctil_feg_rebuild(struct ctil_feg *g)
{
	int any = 0, changed;

	do {
		int32_t i;
		changed = 0;
		memset(g->ht, 0, g->htcap * sizeof *g->ht);
		g->htused = 0;

		for (i = 0; i < g->nnd; i++) {
			struct ctil_feg_node *nd = &g->nd[i];
			int ar = feg_arity(nd->op);
			int32_t hit;

			nd->cid = ctil_feg_find(g, nd->cid);
			if (ar >= 1 && !feg_first_is_imm(nd->op))
				nd->a = ctil_feg_find(g, nd->a);
			if (ar >= 2)
				nd->b = ctil_feg_find(g, nd->b);

			hit = feg_ht_find(g, nd->op, nd->a, nd->b, nd->ki);
			if (hit >= 0) {
				if (ctil_feg_union(g, g->nd[hit].cid, nd->cid)) {
					changed = 1;
					any = 1;
				}
			} else {
				feg_ht_put(g, i);
			}
		}

		/* Constant folding & shift-to-mul on merged classes */
		{
			int32_t ncur = g->nnd;
			for (i = 0; i < ncur; i++) {
				uint8_t op = g->nd[i].op;
				int32_t a = g->nd[i].a, b = g->nd[i].b;
				int32_t cid = ctil_feg_find(g, g->nd[i].cid);
				int ar = feg_arity(op);
				int64_t fv = 0;

				if (op == FEG_CONST || op == FEG_VAR)
					continue;
				if (!g->has_k[cid]) {
					int folded = 0;
					if (feg_first_is_imm(op)) {
						if (g->has_k[b])
							folded = feg_fold_const(g->width, op, 0, g->kv[b], a, &fv);
					} else if (ar == 1) {
						if (g->has_k[a])
							folded = feg_fold_const(g->width, op, g->kv[a], 0, 0, &fv);
					} else if (ar == 2) {
						if (g->has_k[a] && g->has_k[b])
							folded = feg_fold_const(g->width, op, g->kv[a], g->kv[b], 0, &fv);
					}
					if (folded) {
						int32_t kc = ctil_feg_add_const(g, fv);
						if (kc >= 0 && ctil_feg_union(g, cid, kc)) {
							changed = 1;
							any = 1;
						}
					}
				}
				/* ucas/src/egraph.c: x << k == x * 2^k for constant 0 <= k < width */
				if (g->shift_to_mul && op == FEG_SHL && g->has_k[b]) {
					int64_t sh = g->kv[b];
					if (sh >= 0 && sh < g->width && sh < 63) {
						int32_t k2 = ctil_feg_add_const(g, (int64_t)(1ULL << (unsigned)sh));
						if (k2 >= 0) {
							int32_t mc = ctil_feg_add_node(g, FEG_MUL, a, k2, 0);
							if (mc >= 0 && ctil_feg_union(g, cid, mc)) {
								changed = 1;
								any = 1;
							}
						}
					}
				}
			}
		}
	} while (changed);

	return any;
}

/* ---- pattern matching and instantiation ---- */

struct feg_match {
	int32_t root_c;
	int32_t bind[FEG_MAXPVAR];
};

struct feg_mlist {
	struct feg_match *v;
	int n, cap, lim;
};

static void feg_mlist_push(struct feg_mlist *ml, int32_t root_c, const int32_t *bind)
{
	if (ml->n >= ml->lim)
		return;
	if (ml->n == ml->cap) {
		ml->cap = ml->cap ? ml->cap * 2 : 64;
		ml->v = feg_realloc(ml->v, (size_t)ml->cap * sizeof *ml->v);
	}
	ml->v[ml->n].root_c = root_c;
	memcpy(ml->v[ml->n].bind, bind, sizeof ml->v[ml->n].bind);
	ml->n++;
}

static void feg_match_rec(struct ctil_feg *g, const struct ctil_feg_pnode *pat, int32_t p,
                          int32_t c, int32_t root_c, int32_t *bind, struct feg_mlist *ml,
                          void (*cont)(struct ctil_feg *, const struct ctil_feg_pnode *, int32_t,
                                       int32_t, int32_t *, struct feg_mlist *, void *),
                          void *ctx);

struct bin_ctx {
	int32_t pb;
	int32_t cb;
	void (*cont)(struct ctil_feg *, const struct ctil_feg_pnode *, int32_t,
	             int32_t, int32_t *, struct feg_mlist *, void *);
	void *ctx;
};

static void bin_cont(struct ctil_feg *g, const struct ctil_feg_pnode *pat, int32_t root_c,
                     int32_t unused, int32_t *bind, struct feg_mlist *ml, void *vctx)
{
	struct bin_ctx *bc = (struct bin_ctx *)vctx;
	(void)unused;
	feg_match_rec(g, pat, bc->pb, bc->cb, root_c, bind, ml, bc->cont, bc->ctx);
}

static void leaf_done(struct ctil_feg *g, const struct ctil_feg_pnode *pat, int32_t root_c,
                      int32_t unused, int32_t *bind, struct feg_mlist *ml, void *ctx)
{
	(void)g;
	(void)pat;
	(void)unused;
	(void)ctx;
	feg_mlist_push(ml, root_c, bind);
}

static void feg_match_rec(struct ctil_feg *g, const struct ctil_feg_pnode *pat, int32_t p,
                          int32_t c, int32_t root_c, int32_t *bind, struct feg_mlist *ml,
                          void (*cont)(struct ctil_feg *, const struct ctil_feg_pnode *, int32_t,
                                       int32_t, int32_t *, struct feg_mlist *, void *),
                          void *ctx)
{
	uint8_t op = pat[p].op;
	int32_t idx;

	if (ml->n >= ml->lim)
		return;
	c = ctil_feg_find(g, c);

	if (op == FEG_PAT_VAR) {
		int32_t v = pat[p].a;
		int32_t prev;
		if (v < 0 || v >= FEG_MAXPVAR)
			return;
		prev = bind[v];
		if (prev >= 0) {
			if (ctil_feg_find(g, prev) == c)
				cont(g, pat, root_c, 0, bind, ml, ctx);
			return;
		}
		bind[v] = c;
		cont(g, pat, root_c, 0, bind, ml, ctx);
		bind[v] = -1;
		return;
	}

	if (op == FEG_CONST) {
		int64_t want = ctil_feg_norm(g->width, pat[p].ki);
		if (g->has_k[c] && g->kv[c] == want)
			cont(g, pat, root_c, 0, bind, ml, ctx);
		return;
	}

	for (idx = g->head[c]; idx >= 0 && ml->n < ml->lim; idx = g->nd[idx].next) {
		const struct ctil_feg_node *nd = &g->nd[idx];
		int ar;
		if (nd->op != op)
			continue;
		ar = feg_arity(op);
		if (ar == 0) {
			if (op == FEG_VAR && nd->a != pat[p].a)
				continue;
			cont(g, pat, root_c, 0, bind, ml, ctx);
		} else if (ar == 1) {
			feg_match_rec(g, pat, pat[p].a, nd->a, root_c, bind, ml, cont, ctx);
		} else if (feg_first_is_imm(op)) {
			if (nd->a != pat[p].a)
				continue;
			feg_match_rec(g, pat, pat[p].b, nd->b, root_c, bind, ml, cont, ctx);
		} else {
			struct bin_ctx bc;
			bc.pb = pat[p].b;
			bc.cb = nd->b;
			bc.cont = cont;
			bc.ctx = ctx;
			feg_match_rec(g, pat, pat[p].a, nd->a, root_c, bind, ml, bin_cont, &bc);
		}
	}
}

static int32_t feg_instantiate(struct ctil_feg *g, const struct ctil_feg_pnode *pat,
                               int32_t p, const int32_t *bind)
{
	uint8_t op = pat[p].op;
	int ar;

	if (op == FEG_PAT_VAR) {
		int32_t v = pat[p].a;
		if (v < 0 || v >= FEG_MAXPVAR || bind[v] < 0)
			return -1;
		return ctil_feg_find(g, bind[v]);
	}
	if (op == FEG_CONST)
		return ctil_feg_add_const(g, pat[p].ki);
	if (op == FEG_VAR)
		return ctil_feg_add_var(g, pat[p].a);

	ar = feg_arity(op);
	if (ar == 1) {
		int32_t a = feg_instantiate(g, pat, pat[p].a, bind);
		return a < 0 ? -1 : ctil_feg_add_node(g, op, a, -1, 0);
	}
	if (feg_first_is_imm(op)) {
		int32_t b = feg_instantiate(g, pat, pat[p].b, bind);
		return b < 0 ? -1 : ctil_feg_add_node(g, op, pat[p].a, b, 0);
	}
	{
		int32_t a = feg_instantiate(g, pat, pat[p].a, bind);
		int32_t b;
		if (a < 0)
			return -1;
		b = feg_instantiate(g, pat, pat[p].b, bind);
		return b < 0 ? -1 : ctil_feg_add_node(g, op, a, b, 0);
	}
}

static void feg_apply_dir(struct ctil_feg *g, const struct ctil_feg_pnode *lhs, int32_t lroot,
                          const struct ctil_feg_pnode *rhs, int32_t rroot,
                          struct feg_mlist *ml, int *changed)
{
	int32_t c;
	int i;
	int32_t bind[FEG_MAXPVAR];

	ml->n = 0;
	ml->lim = g->match_cap;
	for (c = 0; c < g->ncls && ml->n < ml->lim; c++) {
		if (g->uf[c] != c || g->head[c] < 0)
			continue;
		for (i = 0; i < FEG_MAXPVAR; i++)
			bind[i] = -1;
		feg_match_rec(g, lhs, lroot, c, c, bind, ml, leaf_done, NULL);
	}
	for (i = 0; i < ml->n; i++) {
		int32_t rc;
		if (g->nnd >= g->max_nodes)
			break;
		rc = feg_instantiate(g, rhs, rroot, ml->v[i].bind);
		if (rc >= 0 && ctil_feg_union(g, ml->v[i].root_c, rc))
			*changed = 1;
	}
}

int ctil_feg_saturate(struct ctil_feg *g, const struct ctil_feg_rule *rules,
                      int nrules, int max_rounds)
{
	struct feg_mlist ml;
	int round, r;

	memset(&ml, 0, sizeof ml);
	ctil_feg_rebuild(g);

	for (round = 0; round < max_rounds; round++) {
		int changed = 0;
		for (r = 0; r < nrules; r++) {
			if (!rules[r].enabled)
				continue;
			feg_apply_dir(g, rules[r].lhs, rules[r].lhs_root,
			              rules[r].rhs, rules[r].rhs_root, &ml, &changed);
			if (rules[r].both)
				feg_apply_dir(g, rules[r].rhs, rules[r].rhs_root,
				              rules[r].lhs, rules[r].lhs_root, &ml, &changed);
			if (g->nnd >= g->max_nodes)
				break;
		}
		if (ctil_feg_rebuild(g))
			changed = 1;
		if (!changed || g->nnd >= g->max_nodes) {
			round++;
			break;
		}
	}
	free(ml.v);
	return round;
}

void ctil_feg_expr_free(struct ctil_feg_expr *e)
{
	free(e->op);
	free(e->a);
	free(e->b);
	free(e->ki);
	memset(e, 0, sizeof *e);
}
