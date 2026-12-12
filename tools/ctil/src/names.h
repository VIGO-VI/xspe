/* names.h - the names of ctil: views into one immutable pool with no duplicates (docs/ctil.md, "Names").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * A name is a view {pos, size} into the pool. pos 0 is no name: NV_NONE, {0, 0}, whose np_str is "". The pool
 * keeps each byte string once (a hash set over the bytes), so two names are equal exactly when their views are:
 * NV_EQ is one compare of integers, with no strcmp. The pool never moves or frees a byte: np_str's pointer stays
 * valid for the run, and a NUL follows each name, for the C functions that print one.
 *
 * The names that ctil's C tests for are in names.def, interned once at the start (nm_init): NV(LET) is the view
 * of "LET".
 */
#ifndef CTIL_NAMES_H
#define CTIL_NAMES_H

#include <stddef.h>
#include <stdint.h>
#include <string.h>

typedef struct {
	uint32_t pos, size;
} nview;

#define NP_CHUNK_BITS 20u                     /* a chunk of the pool: 1 MiB, a name in one chunk */
#define NP_MAX_CHUNKS 4096u                   /* 4 GiB of names: pos is 32 bits */
extern char *np_chunk[NP_MAX_CHUNKS];

/* the bytes of V, a NUL after them */
static inline const char *np_str(nview v)
{
	return np_chunk[v.pos >> NP_CHUNK_BITS] + (v.pos & ((1u << NP_CHUNK_BITS) - 1u));
}

/* the hash of V's bytes and their count, kept before them in the pool: 4-aligned u32s */
static inline uint32_t np_hash(uint32_t pos)
{
	uint32_t h;
	memcpy(&h, np_str((nview){pos, 0}) - 8, sizeof h);
	return h;
}
static inline uint32_t np_size(uint32_t pos)
{
	uint32_t n;
	memcpy(&n, np_str((nview){pos, 0}) - 4, sizeof n);
	return n;
}

#define NV_EQ(a, b) ((a).pos == (b).pos)
#define NV_NONE ((nview){0, 0})

nview np_intern(const char *s, size_t n);      /* the view of S, added once */
int np_find(const char *s, size_t n, nview *v); /* the view of S if the pool has it: 1, else 0 */
uint32_t np_hash_bytes(const char *s, size_t n);

/* V is one of LITS, a table that a NULL ends: 1. CACHE, as long as LITS and all zero at the start, keeps their
   views from the first call: then each call compares integers only */
int nv_member(nview v, const char *const *lits, nview *cache);

/* the names that ctil's C tests for */
enum {
#define NM(id, s) NM_##id,
#include "names.def"
#undef NM
	NM_COUNT_
};
extern nview nm_tab[NM_COUNT_];
#define NV(id) (nm_tab[NM_##id])
void nm_init(void);

#endif
