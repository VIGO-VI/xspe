/* names.c - the pool of names (names.h, docs/ctil.md, "Names").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * A record of the pool: the hash (u32), the size (u32), the bytes and a NUL, 4-aligned. A view's pos is the
 * position of the bytes, so 0 is never one (the pool's first 8 bytes are zero: np_str of pos 0 is ""). The set
 * of names is a table of u32 positions, 0 an empty slot.
 */
#include "names.h"

#include <stdio.h>
#include <stdlib.h>

char *np_chunk[NP_MAX_CHUNKS];
static uint32_t np_nchunks, np_used; /* the chunks, and the bytes of the last one in use */

static uint32_t *np_slot; /* a power of 2 of positions, open addressing */
static uint32_t np_cap, np_count;

nview nm_tab[NM_COUNT_];

static void np_die(const char *what)
{
	fprintf(stderr, "ctil: the pool of names: %s\n", what);
	exit(2);
}

/* FNV-1a */
uint32_t np_hash_bytes(const char *s, size_t n)
{
	uint32_t h = 2166136261u;
	size_t i;
	for (i = 0; i < n; i++)
		h = (h ^ (unsigned char)s[i]) * 16777619u;
	return h;
}

static void np_grow(void)
{
	uint32_t *old = np_slot, oc = np_cap, i;
	np_cap = np_cap ? np_cap * 2 : 4096;
	if (!(np_slot = calloc(np_cap, sizeof *np_slot)))
		np_die("no memory");
	for (i = 0; i < oc; i++)
		if (old[i]) {
			uint32_t m = np_cap - 1, j = np_hash(old[i]) & m;
			while (np_slot[j])
				j = (j + 1) & m;
			np_slot[j] = old[i];
		}
	free(old);
}

/* the slot of S, or the empty slot where it goes */
static uint32_t np_probe(const char *s, size_t n, uint32_t h)
{
	uint32_t m = np_cap - 1, j = h & m;
	for (; np_slot[j]; j = (j + 1) & m)
		if (np_hash(np_slot[j]) == h && np_size(np_slot[j]) == n &&
		    !memcmp(np_str((nview){np_slot[j], 0}), s, n))
			break;
	return j;
}

int np_find(const char *s, size_t n, nview *v)
{
	uint32_t j;
	if (!np_cap)
		return 0;
	j = np_probe(s, n, np_hash_bytes(s, n));
	if (!np_slot[j])
		return 0;
	v->pos = np_slot[j];
	v->size = (uint32_t)n;
	return 1;
}

nview np_intern(const char *s, size_t n)
{
	uint32_t h = np_hash_bytes(s, n), j, need, off, sz = (uint32_t)n;
	char *p;
	nview v;
	if ((np_count + 1) * 2 > np_cap)
		np_grow();
	j = np_probe(s, n, h);
	if (np_slot[j]) {
		v.pos = np_slot[j];
		v.size = sz;
		return v;
	}
	if (n >= (1u << NP_CHUNK_BITS) - 16)
		np_die("a name of 1 MiB or more");
	need = (uint32_t)((8 + n + 1 + 3) & ~(size_t)3);
	if (!np_nchunks || np_used + need > (1u << NP_CHUNK_BITS)) {
		if (np_nchunks == NP_MAX_CHUNKS)
			np_die("4 GiB of names");
		if (!(np_chunk[np_nchunks++] = malloc(1u << NP_CHUNK_BITS)))
			np_die("no memory");
		np_used = 0;
		if (np_nchunks == 1) {
			/* pos 0, no name: 8 zero bytes, so that its np_str is "" */
			memset(np_chunk[0], 0, 8);
			np_used = 8;
		}
	}
	off = np_used;
	np_used += need;
	p = np_chunk[np_nchunks - 1] + off;
	memcpy(p, &h, 4);
	memcpy(p + 4, &sz, 4);
	memcpy(p + 8, s, n);
	p[8 + n] = 0;
	v.pos = (np_nchunks - 1) << NP_CHUNK_BITS | (off + 8);
	v.size = sz;
	np_slot[j] = v.pos;
	np_count++;
	return v;
}

int nv_member(nview v, const char *const *lits, nview *cache)
{
	size_t i;
	if (!v.pos)
		return 0;
	if (!cache[0].pos)
		for (i = 0; lits[i]; i++)
			cache[i] = np_intern(lits[i], strlen(lits[i]));
	for (i = 0; lits[i]; i++)
		if (NV_EQ(cache[i], v))
			return 1;
	return 0;
}

void nm_init(void)
{
	static const char *const lits[NM_COUNT_] = {
#define NM(id, s) s,
#include "names.def"
#undef NM
	};
	int i;
	if (np_cap)
		return;
	for (i = 0; i < NM_COUNT_; i++)
		nm_tab[i] = np_intern(lits[i], strlen(lits[i]));
}
