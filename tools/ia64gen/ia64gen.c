/* SPDX-License-Identifier: GPL-3.0-or-later */
/* ia64gen: the IA-64 opcode tables of GNU binutils as Lisp for src/isa/ia64/gen.

   ia64gen -v VERSION -o FILE

   ia64gen is linked with binutils' own tables (GPL-3.0-or-later), compiled
   as they are: opcodes/ia64-opc-{a,i,m,b,f,x}.c, the instruction tables of
   the assembler and the disassembler, and bfd/cpu-ia64-opc.c, the operand
   table (each operand's bit fields). bfd.h is ours: what include/opcode/ia64.h
   needs of BFD. It writes FILE, one

     (defia64enc add/r1.r2.r3.c1 "00- 1000 - 00 0 0000 01 r3:7 r2:7 r1:7 qp:6"
       :type :a :ops (:r1 :r2 :r3 :c1) :syntax "add r1=r2,r3,1")

   per encoding (a key: a unit, a match and a mask). The encoding is 44 bits
   MSB first in the notation of definsn (src/core/isa.lisp): 3 bits of the
   execution unit the slot is decoded for (src/isa/ia64/README.md, "Slots"),
   then the 41-bit instruction slot. The unit bits: 000 the I-unit, 001 the
   M-unit, 00- either (binutils' A type: the integer ALU instructions that
   both units run, [ITANIUM] Vol. 3, 3.2), 010 the F-unit, 011 the B-unit,
   100 the X slot of an MLX bundle (binutils' X type; the L slot's bits are
   no field of the word, :lslot names them). In the slot: runs of 0/1 for
   the bits of the entry's mask, name:width for an operand field, - for a
   bit that is neither (an ignored field).

   Fields. qp:6 (bits 5-0, the qualifying predicate) for every entry whose
   mask leaves those bits. The others are the pieces of each operand's bit
   fields in elf64_ia64_operands[] (bfd/cpu-ia64-opc.c), each named as the
   instruction formats of [ITANIUM] Vol. 3, 4.1 name it (PIECE_NAMES below:
   r1 r2 r3, f1-f4, p1 p2, b1 b2, ar3 cr3, imm7b imm6d imm9d imm5c s i ...).
   Three operands lie partly in the L slot (their table entry has no field:
   binutils inserts them by hand): IMMU62 (break.x, nop.x, hint.x: imm20a
   and i in the X slot, imm41 the whole L slot), IMMU64 (movl: imm7b imm9d
   imm5c ic i, and imm41) and TGT64 (brl: imm20b and i, and imm39 the L
   slot's bits 40-2) [ITANIUM] Vol. 3, 4.7 (X1-X5).

   Names. An encoding is named by binutils' mnemonic, its completers
   included (ld8.s.nta), and, where two encodings have one mnemonic, by the
   mnemonic, '/' and its operand kinds joined by '.' (add/r1.r2.r3,
   add/r1.r2.r3.c1). An entry whose words all belong to another entry's
   (a PSEUDO entry of binutils, which is another spelling: mov f1=f3 for
   fmerge.s f1=f3,f3; or one whose mask is a superset of the other's, which
   fixes an operand: mov r1=r3 for adds r1=0,r3) is no encoding of its own:
   :also lists its syntax under the general entry. The general entry of a
   key is the first in table order that is not a PSEUDO entry.

   Two encodings that overlap without one holding the other are an error,
   as is an operand the generator does not name. The output depends only on
   the tables, so a rerun gives identical bytes. */
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>

#include "opcode/ia64.h"

extern struct ia64_opcode ia64_opcodes_x[];

static void die(const char *fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);
	fprintf(stderr, "ia64gen: ");
	vfprintf(stderr, fmt, ap);
	fprintf(stderr, "\n");
	va_end(ap);
	exit(1);
}

/* ---- operands ----------------------------------------------------------- */

/* the kind names of the operands, in enum ia64_opnd order (include/opcode/ia64.h) */
static const char *const kind_names[IA64_OPND_COUNT] = {
	"nil", "ar.csd", "ar.ccv", "ar.pfs", "c1", "c8", "c16", "gr0", "ip", "pr", "pr.rot", "psr", "psr.l",
	"psr.um",
	"ar3", "b1", "b2", "cr3", "f1", "f2", "f3", "f4", "p1", "p2", "r1", "r2", "r3", "r3_2", "dahr3",
	"mr3",
	"cpuid_r3", "dbr_r3", "dtr_r3", "itr_r3", "ibr_r3", "msr_r3", "pkr_r3", "pmc_r3", "pmd_r3", "dahr_r3",
	"rr_r3",
	"ccnt5", "cnt2a", "cnt2b", "cnt2c", "cnt5", "cnt6", "cpos6a", "cpos6b", "cpos6c", "imm1", "immu2",
	"immu5b", "immu7a", "immu7b", "sof", "sol", "sor", "imm8", "imm8u4", "imm8m1", "imm8m1u4", "imm8m1u8",
	"immu9", "imm9a", "imm9b", "imm14", "immu16", "imm17", "immu19", "immu21", "imm22", "immu24", "imm44",
	"immu62", "immu64", "inc3", "len4", "len6", "mbtype4", "mhtype8", "pos6", "tag13", "tag13b", "tgt25",
	"tgt25b", "tgt25c", "tgt64", "ldxmov", "cnt6a", "strd5b",
};

/* the names of each operand's pieces (elf64_ia64_operands[k].field[0..3], in
   that order), as [ITANIUM] Vol. 3, 4.1 names the fields; an operand absent
   here has no field (a constant) or is refused */
static const struct {
	enum ia64_opnd kind;
	const char *names[4];
} PIECE_NAMES[] = {
	{IA64_OPND_AR3, {"ar3"}}, {IA64_OPND_B1, {"b1"}}, {IA64_OPND_B2, {"b2"}}, {IA64_OPND_CR3, {"cr3"}},
	{IA64_OPND_F1, {"f1"}}, {IA64_OPND_F2, {"f2"}}, {IA64_OPND_F3, {"f3"}}, {IA64_OPND_F4, {"f4"}},
	{IA64_OPND_P1, {"p1"}}, {IA64_OPND_P2, {"p2"}}, {IA64_OPND_R1, {"r1"}}, {IA64_OPND_R2, {"r2"}},
	{IA64_OPND_R3, {"r3"}}, {IA64_OPND_R3_2, {"r3"}}, {IA64_OPND_DAHR3, {"dahr3"}},
	{IA64_OPND_MR3, {"r3"}}, {IA64_OPND_CPUID_R3, {"r3"}}, {IA64_OPND_DBR_R3, {"r3"}},
	{IA64_OPND_DTR_R3, {"r3"}}, {IA64_OPND_ITR_R3, {"r3"}}, {IA64_OPND_IBR_R3, {"r3"}},
	{IA64_OPND_MSR_R3, {"r3"}}, {IA64_OPND_PKR_R3, {"r3"}}, {IA64_OPND_PMC_R3, {"r3"}},
	{IA64_OPND_PMD_R3, {"r3"}}, {IA64_OPND_DAHR_R3, {"r3"}}, {IA64_OPND_RR_R3, {"r3"}},
	{IA64_OPND_CCNT5, {"ccount5c"}}, {IA64_OPND_CNT2a, {"ct2d"}}, {IA64_OPND_CNT2b, {"ct2d"}},
	{IA64_OPND_CNT2c, {"ct2d"}}, {IA64_OPND_CNT5, {"count5b"}}, {IA64_OPND_CNT6, {"count6d"}},
	{IA64_OPND_CPOS6a, {"cpos6c"}}, {IA64_OPND_CPOS6b, {"cpos6b"}}, {IA64_OPND_CPOS6c, {"cpos6d"}},
	{IA64_OPND_IMM1, {"s"}}, {IA64_OPND_IMMU2, {"i2b"}}, {IA64_OPND_IMMU5b, {"imm5b"}},
	{IA64_OPND_IMMU7a, {"amask7b"}}, {IA64_OPND_IMMU7b, {"omask7c"}}, {IA64_OPND_SOF, {"sof"}},
	{IA64_OPND_SOL, {"sol"}}, {IA64_OPND_SOR, {"sor"}}, {IA64_OPND_IMM8, {"imm7b", "s"}},
	{IA64_OPND_IMM8U4, {"imm7b", "s"}}, {IA64_OPND_IMM8M1, {"imm7b", "s"}},
	{IA64_OPND_IMM8M1U4, {"imm7b", "s"}}, {IA64_OPND_IMM8M1U8, {"imm7b", "s"}},
	{IA64_OPND_IMMU9, {"fc2", "fclass7c"}}, {IA64_OPND_IMM9a, {"imm7a", "i", "s"}},
	{IA64_OPND_IMM9b, {"imm7b", "i", "s"}}, {IA64_OPND_IMM14, {"imm7b", "imm6d", "s"}},
	{IA64_OPND_IMMU16, {"imm4a", "imm11a", "i"}}, {IA64_OPND_IMM17, {"mask7a", "mask8c", "s"}},
	{IA64_OPND_IMMU19, {"imm4a", "imm14a", "i"}}, {IA64_OPND_IMMU21, {"imm20a", "i"}},
	{IA64_OPND_IMM22, {"imm7b", "imm9d", "imm5c", "s"}}, {IA64_OPND_IMMU24, {"imm21a", "i2d", "i"}},
	{IA64_OPND_IMM44, {"imm27a", "s"}}, {IA64_OPND_INC3, {"inc3"}}, {IA64_OPND_LEN4, {"len4d"}},
	{IA64_OPND_LEN6, {"len6d"}}, {IA64_OPND_MBTYPE4, {"mbt4c"}}, {IA64_OPND_MHTYPE8, {"mht8c"}},
	{IA64_OPND_POS6, {"pos6b"}}, {IA64_OPND_TAG13, {"timm7a", "t2e"}}, {IA64_OPND_TAG13b, {"timm9c"}},
	{IA64_OPND_TGT25, {"imm20a", "s"}}, {IA64_OPND_TGT25b, {"imm7a", "imm13c", "s"}},
	{IA64_OPND_TGT25c, {"imm20b", "s"}}, {IA64_OPND_CNT6a, {"cnt6a"}}, {IA64_OPND_STRD5b, {"strd5b"}},
};

/* the X-slot pieces of the three operands that binutils inserts by hand,
   and their L-slot field ([ITANIUM] Vol. 3, 4.7) */
static const struct {
	enum ia64_opnd kind;
	struct { const char *name; int bits, shift; } x[5];
	const char *lname;
	int lbits, lshift;
} LONG_OPNDS[] = {
	{IA64_OPND_IMMU62, {{"imm20a", 20, 6}, {"i", 1, 36}}, "imm41", 41, 0},
	{IA64_OPND_IMMU64, {{"imm7b", 7, 13}, {"imm9d", 9, 27}, {"imm5c", 5, 22}, {"ic", 1, 21}, {"i", 1, 36}},
	 "imm41", 41, 0},
	{IA64_OPND_TGT64, {{"imm20b", 20, 13}, {"i", 1, 36}}, "imm39", 39, 2},
};

#define NLONG ((int)(sizeof LONG_OPNDS / sizeof LONG_OPNDS[0]))
#define NPIECE ((int)(sizeof PIECE_NAMES / sizeof PIECE_NAMES[0]))

/* ---- entries ---------------------------------------------------------------- */

/* the units an entry decodes in: bits of U_I U_M U_F U_B U_X */
enum { U_I = 1, U_M = 2, U_F = 4, U_B = 8, U_X = 16 };

struct entry {
	const struct ia64_opcode *op;
	int units;
	unsigned long long match, mask;
	char enc[256];       /* the 44-bit word as definsn's string */
	char sig[128];       /* the operand kinds joined by '.' */
	char syntax[256];
	const char *lname;   /* the L slot's field, or NULL */
	int lbits, lshift;
	int canon;           /* 1: an encoding of its own */
	int owner;           /* a non-canonical entry: the canonical one holding its words */
	char name[192];
};

static struct entry *entries;
static int nentries, maxentries;

static int units_of(enum ia64_insn_type t)
{
	switch (t) {
	case IA64_TYPE_A: return U_I | U_M;
	case IA64_TYPE_I: return U_I;
	case IA64_TYPE_M: return U_M;
	case IA64_TYPE_F: return U_F;
	case IA64_TYPE_B: return U_B;
	case IA64_TYPE_X: return U_X;
	default: die("an entry of type %d", (int)t);
	}
	return 0;
}

static const char *unit_bits(int u)
{
	switch (u) {
	case U_I: return "000";
	case U_M: return "001";
	case U_I | U_M: return "00-";
	case U_F: return "010";
	case U_B: return "011";
	case U_X: return "100";
	default: die("units %d", u);
	}
	return NULL;
}

static const char *const *piece_names(enum ia64_opnd k)
{
	int i;
	for (i = 0; i < NPIECE; i++)
		if (PIECE_NAMES[i].kind == k)
			return PIECE_NAMES[i].names;
	return NULL;
}

static void append(char *dst, size_t size, const char *fmt, ...)
{
	va_list ap;
	size_t n = strlen(dst);
	va_start(ap, fmt);
	if ((size_t)vsnprintf(dst + n, size - n, fmt, ap) >= size - n)
		die("a string too long: %s", dst);
	va_end(ap);
}

/* the operand's text in the syntax: a constant's own, a register's file and
   field, an immediate's kind */
static void operand_text(char *dst, size_t size, enum ia64_opnd k)
{
	const struct ia64_operand *o = &elf64_ia64_operands[k];
	const char *const *pn = piece_names(k);
	switch (o->op_class) {
	case IA64_OPND_CLASS_CST:
		append(dst, size, "%s", o->str);
		break;
	case IA64_OPND_CLASS_REG:
		append(dst, size, "%s", pn ? pn[0] : kind_names[k]);
		break;
	case IA64_OPND_CLASS_IND:
		append(dst, size, "%s[r3]", o->str);
		break;
	default:
		append(dst, size, "%s", kind_names[k]);
		break;
	}
}

static void build(struct entry *e, const struct ia64_opcode *op)
{
	/* owner of each bit of the slot: NULL free, "0"/"1" fixed, else a field name */
	const char *own[41];
	int width[41];
	int b, i, j, nout;
	memset(e, 0, sizeof *e);
	e->op = op;
	e->units = units_of(op->type);
	e->match = op->opcode;
	e->mask = op->mask;
	if ((e->match & ~e->mask) != 0)
		die("%s: opcode bits outside its mask", op->name);
	for (b = 0; b < 41; b++) {
		own[b] = (e->mask >> b & 1) ? ((e->match >> b & 1) ? "1" : "0") : NULL;
		width[b] = 0;
	}
	/* the operands' fields */
	for (i = 0; i < 5 && op->operands[i] != IA64_OPND_NIL; i++) {
		enum ia64_opnd k = op->operands[i];
		const struct ia64_operand *o = &elf64_ia64_operands[k];
		const char *const *pn = piece_names(k);
		int p;
		for (j = 0; j < NLONG; j++)
			if (LONG_OPNDS[j].kind == k)
				break;
		if (j < NLONG) {
			int q;
			for (q = 0; q < 5 && LONG_OPNDS[j].x[q].name; q++) {
				int s = LONG_OPNDS[j].x[q].shift, w = LONG_OPNDS[j].x[q].bits;
				for (b = s; b < s + w; b++) {
					if (own[b])
						die("%s: %s over bit %d", op->name, LONG_OPNDS[j].x[q].name, b);
					own[b] = LONG_OPNDS[j].x[q].name;
				}
				width[s + w - 1] = w;
			}
			e->lname = LONG_OPNDS[j].lname;
			e->lbits = LONG_OPNDS[j].lbits;
			e->lshift = LONG_OPNDS[j].lshift;
			continue;
		}
		if (o->op_class == IA64_OPND_CLASS_CST || k == IA64_OPND_LDXMOV)
			continue;
		if (!pn)
			die("%s: operand %s has no field names", op->name, kind_names[k]);
		for (p = 0; p < 4 && o->field[p].bits > 0; p++) {
			int s = o->field[p].shift, w = o->field[p].bits;
			if (!pn[p])
				die("%s: operand %s piece %d has no name", op->name, kind_names[k], p);
			for (b = s; b < s + w; b++) {
				if (own[b] && !(own[b][0] != '0' && own[b][0] != '1' && strcmp(own[b], pn[p]) == 0))
					die("%s: %s over bit %d (%s)", op->name, pn[p], b, own[b]);
				own[b] = pn[p];
			}
			width[s + w - 1] = w;
		}
	}
	/* the qualifying predicate: bits 5-0 when the mask and the operands leave
	   them all (brp's and the counted branches' hold other fields) */
	for (b = 0; b < 6 && !own[b]; b++)
		;
	if (b == 6) {
		for (b = 0; b < 6; b++)
			own[b] = "qp";
		width[5] = 6;
	}
	/* a name twice in one word is an error (definsn's) */
	for (b = 0; b < 41; b++)
		if (width[b])
			for (j = b + 1; j < 41; j++)
				if (width[j] && strcmp(own[b], own[j]) == 0)
					die("%s: field %s twice", op->name, own[b]);
	/* the word, MSB first */
	snprintf(e->enc, sizeof e->enc, "%s", unit_bits(e->units));
	b = 40;
	while (b >= 0) {
		append(e->enc, sizeof e->enc, " ");
		if (!own[b]) {
			while (b >= 0 && !own[b]) {
				append(e->enc, sizeof e->enc, "-");
				b--;
			}
		} else if (own[b][0] == '0' || own[b][0] == '1') {
			while (b >= 0 && own[b] && (own[b][0] == '0' || own[b][0] == '1') && own[b][1] == 0) {
				append(e->enc, sizeof e->enc, "%c", own[b][0]);
				b--;
			}
		} else {
			if (!width[b])
				die("%s: field %s has no top bit at %d", op->name, own[b], b);
			append(e->enc, sizeof e->enc, "%s:%d", own[b], width[b]);
			b -= width[b];
		}
	}
	/* the operand kinds and the syntax */
	nout = op->num_outputs;
	snprintf(e->syntax, sizeof e->syntax, "%s", op->name);
	for (i = 0; i < 5 && op->operands[i] != IA64_OPND_NIL; i++) {
		enum ia64_opnd k = op->operands[i];
		append(e->sig, sizeof e->sig, "%s%s", i ? "." : "", kind_names[k]);
		append(e->syntax, sizeof e->syntax, "%s", i == 0 ? " " : (i == nout ? "=" : ","));
		if (k == IA64_OPND_MR3)
			append(e->syntax, sizeof e->syntax, "[r3]");
		else
			operand_text(e->syntax, sizeof e->syntax, k);
	}
}

/* every word of A is a word of B */
static int within(const struct entry *a, const struct entry *b)
{
	return (a->units & ~b->units) == 0 && (b->mask & ~a->mask) == 0 && (a->match & b->mask) == b->match;
}

static int overlap(const struct entry *a, const struct entry *b)
{
	return (a->units & b->units) != 0 && ((a->match ^ b->match) & a->mask & b->mask) == 0;
}

static int general_p(const struct entry *e)
{
	return !(e->op->flags & IA64_OPCODE_PSEUDO);
}

static void add_table(struct ia64_opcode *t)
{
	for (; t->name; t++) {
		if (nentries == maxentries) {
			maxentries = maxentries ? 2 * maxentries : 1024;
			entries = realloc(entries, (size_t)maxentries * sizeof *entries);
			if (!entries)
				die("out of memory");
		}
		build(&entries[nentries++], t);
	}
}

static void lisp_string(FILE *out, const char *s)
{
	fputc('"', out);
	for (; *s; s++) {
		if (*s == '"' || *s == '\\')
			fputc('\\', out);
		fputc(*s, out);
	}
	fputc('"', out);
}

static const char *type_keyword(enum ia64_insn_type t)
{
	switch (t) {
	case IA64_TYPE_A: return ":a";
	case IA64_TYPE_I: return ":i";
	case IA64_TYPE_M: return ":m";
	case IA64_TYPE_F: return ":f";
	case IA64_TYPE_B: return ":b";
	case IA64_TYPE_X: return ":x";
	default: return ":nil";
	}
}

int main(int argc, char **argv)
{
	const char *version = NULL, *outpath = NULL;
	FILE *out;
	int i, j;

	for (i = 1; i < argc; i++) {
		if (strcmp(argv[i], "-v") == 0 && i + 1 < argc)
			version = argv[++i];
		else if (strcmp(argv[i], "-o") == 0 && i + 1 < argc)
			outpath = argv[++i];
		else
			die("usage: ia64gen -v VERSION -o FILE");
	}
	if (!version || !outpath)
		die("usage: ia64gen -v VERSION -o FILE");

	add_table(ia64_opcodes_a);
	add_table(ia64_opcodes_i);
	add_table(ia64_opcodes_m);
	add_table(ia64_opcodes_b);
	add_table(ia64_opcodes_f);
	add_table(ia64_opcodes_x);

	/* canonical: a general entry whose words no earlier general entry holds,
	   and that no other general entry holds with fewer fixed bits */
	for (i = 0; i < nentries; i++) {
		struct entry *e = &entries[i];
		e->canon = general_p(e);
		e->owner = -1;
		if (!e->canon)
			continue;
		for (j = 0; j < nentries; j++) {
			const struct entry *f = &entries[j];
			if (j == i || !general_p(f) || !within(e, f))
				continue;
			/* F holds E: E is F's spelling unless they are one key and E is first */
			if (within(f, e) && j > i)
				continue;
			e->canon = 0;
			break;
		}
	}
	/* the owner of each other entry: the canonical entry that holds it */
	for (i = 0; i < nentries; i++) {
		struct entry *e = &entries[i];
		if (e->canon)
			continue;
		for (j = 0; j < nentries; j++)
			if (entries[j].canon && within(e, &entries[j])) {
				e->owner = j;
				break;
			}
		if (e->owner < 0)
			die("%s (%s): no encoding holds its words", e->op->name, e->sig);
	}
	/* no two encodings overlap */
	for (i = 0; i < nentries; i++)
		for (j = i + 1; j < nentries; j++)
			if (entries[i].canon && entries[j].canon && overlap(&entries[i], &entries[j]))
				die("%s (%s) and %s (%s) overlap", entries[i].op->name, entries[i].sig,
				    entries[j].op->name, entries[j].sig);
	/* names: the mnemonic, with the operand kinds where two encodings share it */
	for (i = 0; i < nentries; i++) {
		struct entry *e = &entries[i];
		int shared = 0;
		if (!e->canon)
			continue;
		for (j = 0; j < nentries; j++)
			if (j != i && entries[j].canon && strcmp(entries[j].op->name, e->op->name) == 0)
				shared = 1;
		if (shared)
			snprintf(e->name, sizeof e->name, "%s/%s", e->op->name, e->sig);
		else
			snprintf(e->name, sizeof e->name, "%s", e->op->name);
		for (j = 0; e->name[j]; j++)
			e->name[j] = (char)tolower((unsigned char)e->name[j]);
	}
	for (i = 0; i < nentries; i++)
		for (j = i + 1; j < nentries; j++)
			if (entries[i].canon && entries[j].canon && strcmp(entries[i].name, entries[j].name) == 0)
				die("two encodings named %s", entries[i].name);

	out = fopen(outpath, "w");
	if (!out)
		die("cannot write %s", outpath);
	fprintf(out, ";;;; opcodes.lisp - IA-64 instruction encodings (generated, do not edit).\n");
	fprintf(out, ";;;; SPDX-License-Identifier: GPL-3.0-or-later\n;;;;\n");
	fprintf(out, ";;;; GENERATED by tools/ia64gen (ia64gen) from GNU binutils %s, opcodes/ia64-opc-*.c\n", version);
	fprintf(out, ";;;; and bfd/cpu-ia64-opc.c (GPL-3.0-or-later) [BINUTILS]. Do not edit: build with\n");
	fprintf(out, ";;;; -DXSPE_REGEN=ON and run the target ia64-regen (src/isa/ia64/README.md). Each\n");
	fprintf(out, ";;;; line: the name, the 44-bit word MSB first (the unit, then the slot;\n");
	fprintf(out, ";;;; tools/ia64gen/ia64gen.c gives the field names), binutils' type, the operand\n");
	fprintf(out, ";;;; kinds, binutils' flags, the L slot's field, the syntax and the other\n");
	fprintf(out, ";;;; spellings of the same words.\n\n");
	fprintf(out, "(in-package :isa.ia64)\n\n");
	for (i = 0; i < nentries; i++) {
		const struct entry *e = &entries[i];
		unsigned fl = e->op->flags;
		int also = 0, k;
		if (!e->canon)
			continue;
		fprintf(out, "(defia64enc %s \"%s\" :type %s\n  :ops (", e->name, e->enc, type_keyword(e->op->type));
		for (k = 0; k < 5 && e->op->operands[k] != IA64_OPND_NIL; k++)
			fprintf(out, "%s:%s", k ? " " : "", kind_names[e->op->operands[k]]);
		fprintf(out, ")");
		if (fl & (IA64_OPCODE_FIRST | IA64_OPCODE_LAST | IA64_OPCODE_PRIV | IA64_OPCODE_SLOT2 |
			  IA64_OPCODE_NO_PRED | IA64_OPCODE_MOD_RRBS | IA64_OPCODE_POSTINC | IA64_OPCODE_X_IN_MLX)) {
			int first = 1;
			fprintf(out, " :flags (");
#define FLAG(b, s) if (fl & (b)) { fprintf(out, "%s%s", first ? "" : " ", s); first = 0; }
			FLAG(IA64_OPCODE_FIRST, ":first");
			FLAG(IA64_OPCODE_LAST, ":last");
			FLAG(IA64_OPCODE_PRIV, ":priv");
			FLAG(IA64_OPCODE_SLOT2, ":slot2");
			FLAG(IA64_OPCODE_NO_PRED, ":no-pred");
			FLAG(IA64_OPCODE_MOD_RRBS, ":mod-rrbs");
			FLAG(IA64_OPCODE_POSTINC, ":postinc");
			FLAG(IA64_OPCODE_X_IN_MLX, ":x-in-mlx");
#undef FLAG
			fprintf(out, ")");
		}
		if (e->lname)
			fprintf(out, " :lslot (%s %d %d)", e->lname, e->lbits, e->lshift);
		fprintf(out, "\n  :syntax ");
		lisp_string(out, e->syntax);
		for (j = 0; j < nentries; j++) {
			if (entries[j].canon || entries[j].owner != i)
				continue;
			fprintf(out, also ? " " : "\n  :also (");
			lisp_string(out, entries[j].syntax);
			also = 1;
		}
		fprintf(out, "%s)\n", also ? ")" : "");
	}
	if (fclose(out) != 0)
		die("cannot write %s", outpath);
	return 0;
}
