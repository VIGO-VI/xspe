/* SPDX-License-Identifier: GPL-3.0-or-later */
/* nirfold: NIR's constant folding of the ALU operations a GPU's Mesa compiler maps to its instructions, as Lisp
   forms for tests/isa/alujudge.lisp (the judge every GPU ISA's ALU semantics share: adreno's, mali's).

     nirfold OPS.txt OUT.lisp FP32-FLUSH FP16-FLUSH

   Linked with Mesa's libnir.a (src/compiler/nir: nir_eval_const_opcode, nir_op_infos), built from the tarball
   cpmfile.json pins. OPS.txt names the operations, one a line: NAME WIDTH... : KIND... (# begins a comment),
   WIDTH each width the operation is folded at (the width its unsized operands have; 1 for a boolean's), KIND
   each operand's (enum kind below). For each operation and width the inputs are a fixed set of edge values of
   each operand's kind and pseudo-random ones (xorshift32 from a fixed seed, in the file's order: an ISA's
   folds depend on its own file alone), folded with 32-bit and 16-bit denormals flushed where FP32-FLUSH and
   FP16-FLUSH are 1, as the ISA's driver runs its shaders. Writes

     (nir-fold-mode FP32-FLUSH FP16-FLUSH)       first: the mode the folds were made in
     (nir-fold "op" WIDTH '(SRC ...) RESULT)     RESULT the folded bits (a boolean as 0 or 1)
     (nir-fold "op" WIDTH '(SRC ...) :poison)    NIR calls the result poison (no value)

   in the package :nir-judge (tests/isa/alujudge.lisp). */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "nir.h"
#include "nir_constant_expressions.h"

enum kind { F, I, SH, B, F16, I16, I32, F32, SH8 }; /* F/I: the op's width; SH: a shift amount (32-bit); B: a bool;
							F16, I16, F32, I32: a fixed width; SH8: an 8-bit shift
							amount (panfrost's *shift_*_pan) */
static const char *const kind_names[] = {"F", "I", "SH", "B", "F16", "I16", "I32", "F32", "SH8"};

struct op {
	const char *name;
	int widths[2];
	enum kind src[3];
};

#define MAXOPS 256
static struct op ops[MAXOPS];
static char names[MAXOPS][64];
static size_t nops;

static const uint32_t edge_f32[] = {
	0x00000000, 0x80000000, 0x3f800000, 0xbf800000, 0x3f000000, 0xbfc00000, 0x40000000, 0x40400000, 0xc0700000,
	0x00800000, 0x80800000, 0x7f7fffff, 0xff7fffff, 0x00000001, 0x80000001, 0x007fffff, 0x807fffff, 0x7f800000,
	0xff800000, 0x7fc00000, 0xffc00000, 0x7f800001, 0x3dcccccd, 0x40490fdb, 0xc0490fdb, 0x4b800001, 0x4f000000,
	0xcf000000, 0x4f800000, 0x3effffff, 0x3f7fffff, 0x447a0000, 0x477fe000, 0x38800000, 0x33800000, 0x3fc00000,
	0x40200000, 0xc0200000, 0x4b000001, 0x4effffff,
};
static const uint16_t edge_f16[] = {
	0x0000, 0x8000, 0x3c00, 0xbc00, 0x3800, 0xbe00, 0x4000, 0x4200, 0xc380, 0x0400, 0x8400, 0x7bff, 0xfbff,
	0x0001, 0x8001, 0x03ff, 0x83ff, 0x7c00, 0xfc00, 0x7e00, 0xfe00, 0x7c01, 0x2e66, 0x4248, 0xc248, 0x3bff,
	0x3e00, 0x4100, 0xc100, 0x6400, 0x7800, 0x1400,
};
static const uint32_t edge_i32[] = {
	0, 1, 2, 3, 0xffffffff, 0xfffffffe, 0x7fffffff, 0x80000000, 0x80000001, 0x7ffffffe, 0x55555555, 0xaaaaaaaa,
	0x0000ffff, 0xffff0000, 0x00008000, 0x00007fff, 0x00ffffff, 0x00800000, 0xff800000, 0x01000000, 0x12345678,
	0xfedcba98, 0x00010001, 0x0f0f0f0f, 31, 32, 0x10,
};
static const uint16_t edge_i16[] = {
	0, 1, 2, 3, 0xffff, 0xfffe, 0x7fff, 0x8000, 0x8001, 0x7ffe, 0x5555, 0xaaaa, 0x00ff, 0xff00, 0x0080, 0x007f,
	0x1234, 0xfedc, 0x0f0f, 15, 16, 0x10,
};
static const uint32_t edge_sh[] = {0, 1, 2, 7, 8, 15, 16, 17, 31, 32, 33, 47, 63, 64, 255, 0xffffffff};
static const uint8_t edge_sh8[] = {0, 1, 2, 7, 8, 15, 16, 17, 31, 32, 33, 47, 63, 64, 255};

#define NEDGE(a) (sizeof(a) / sizeof((a)[0]))

static uint32_t rng = 0x2545f491;
static uint32_t next(void)
{
	rng ^= rng << 13;
	rng ^= rng >> 17;
	rng ^= rng << 5;
	return rng;
}

/* the edge values of a kind at width W: count, and value K */
static unsigned edges(enum kind k, int w)
{
	switch (k) {
	case F: return w == 16 ? NEDGE(edge_f16) : NEDGE(edge_f32);
	case F16: return NEDGE(edge_f16);
	case F32: return NEDGE(edge_f32);
	case I: return w == 16 ? NEDGE(edge_i16) : NEDGE(edge_i32);
	case I16: return NEDGE(edge_i16);
	case I32: return NEDGE(edge_i32);
	case SH: return NEDGE(edge_sh);
	case SH8: return NEDGE(edge_sh8);
	case B: return 2;
	}
	return 0;
}

static uint64_t edge(enum kind k, int w, unsigned i)
{
	switch (k) {
	case F: return w == 16 ? edge_f16[i] : edge_f32[i];
	case F16: return edge_f16[i];
	case F32: return edge_f32[i];
	case I: return w == 16 ? edge_i16[i] : edge_i32[i];
	case I16: return edge_i16[i];
	case I32: return edge_i32[i];
	case SH: return edge_sh[i];
	case SH8: return edge_sh8[i];
	case B: return i;
	}
	return 0;
}

/* a pseudo-random value of a kind: a float's exponent kept near 1.0 half of the time, so sums and products
   stay finite and round */
static uint64_t random_value(enum kind k, int w)
{
	uint32_t r = next();
	switch (k) {
	case F:
	case F16:
	case F32:
		if ((k == F && w == 16) || k == F16)
			return (r & 1) ? (r >> 16) : (((r >> 16) & 0x83ff) | ((12 + (r >> 28) % 8) << 10));
		return (r & 1) ? next() : ((next() & 0x807fffff) | ((uint32_t)(120 + (r >> 27) % 16) << 23));
	case I:
		return w == 16 ? (r & 0xffff) : r;
	case I16: return r & 0xffff;
	case I32: return r;
	case SH: return (r & 1) ? (r >> 27) : (r >> 26);
	case SH8: return (r & 1) ? (r >> 27) : (r >> 24);
	case B: return r & 1;
	}
	return 0;
}

static int width_of(enum kind k, int w)
{
	switch (k) {
	case F16:
	case I16: return 16;
	case F32:
	case I32:
	case SH: return 32;
	case SH8: return 8;
	case B: return 1;
	default: return w;
	}
}

static void set(nir_const_value *v, int bits, uint64_t x)
{
	memset(v, 0, sizeof *v);
	switch (bits) {
	case 1: v->b = x & 1; break;
	case 8: v->u8 = x; break;
	case 16: v->u16 = x; break;
	case 32: v->u32 = x; break;
	default: v->u64 = x; break;
	}
}

static uint64_t get(const nir_const_value *v, int bits)
{
	switch (bits) {
	case 1: return v->b;
	case 8: return v->u8;
	case 16: return v->u16;
	case 32: return v->u32;
	default: return v->u64;
	}
}

/* OPS.txt: NAME WIDTH... : KIND..., # to the line's end a comment */
static int read_ops(const char *path)
{
	FILE *f = fopen(path, "r");
	char line[512];
	int n = 0;
	if (!f) {
		fprintf(stderr, "nirfold: %s: cannot open\n", path);
		return -1;
	}
	while (fgets(line, sizeof line, f)) {
		char *p = strchr(line, '#'), *tok, *save;
		int colon = 0, nw = 0, nk = 0;
		n++;
		if (p)
			*p = 0;
		tok = strtok_r(line, " \t\r\n", &save);
		if (!tok)
			continue;
		if (nops == MAXOPS || strlen(tok) >= sizeof names[0]) {
			fprintf(stderr, "nirfold: %s:%d: too many operations or too long a name\n", path, n);
			return -1;
		}
		strcpy(names[nops], tok);
		ops[nops].name = names[nops];
		while ((tok = strtok_r(NULL, " \t\r\n", &save))) {
			if (!strcmp(tok, ":")) {
				colon = 1;
			} else if (!colon) {
				int w = atoi(tok);
				if (nw == 2 || (w != 1 && w != 8 && w != 16 && w != 32 && w != 64)) {
					fprintf(stderr, "nirfold: %s:%d: width %s\n", path, n, tok);
					return -1;
				}
				ops[nops].widths[nw++] = w;
			} else {
				unsigned k;
				for (k = 0; k < sizeof kind_names / sizeof kind_names[0]; k++)
					if (!strcmp(tok, kind_names[k]))
						break;
				if (nk == 3 || k == sizeof kind_names / sizeof kind_names[0]) {
					fprintf(stderr, "nirfold: %s:%d: kind %s\n", path, n, tok);
					return -1;
				}
				ops[nops].src[nk++] = (enum kind)k;
			}
		}
		if (!nw || !nk) {
			fprintf(stderr, "nirfold: %s:%d: NAME WIDTH... : KIND... expected\n", path, n);
			return -1;
		}
		nops++;
	}
	fclose(f);
	return 0;
}

static FILE *out;
static unsigned mode;
static long rows;

static void fold(const nir_op_info *info, nir_op o, const struct op *op, int w, const uint64_t *x)
{
	nir_const_value src[3], dst;
	nir_const_value *srcs[3] = {&src[0], &src[1], &src[2]};
	uint16_t poison = 0;
	for (unsigned i = 0; i < info->num_inputs; i++)
		set(&src[i], width_of(op->src[i], w), x[i]);
	memset(&dst, 0, sizeof dst);
	nir_eval_const_opcode(o, &dst, &poison, 1, w, srcs, mode);
	int ow = nir_alu_type_get_type_size(info->output_type);
	if (nir_alu_type_get_base_type(info->output_type) == nir_type_bool)
		ow = 1;
	else if (!ow)
		ow = w;
	fprintf(out, "(nir-fold \"%s\" %d '(", op->name, w);
	for (unsigned i = 0; i < info->num_inputs; i++)
		fprintf(out, "%s#x%llx", i ? " " : "", (unsigned long long)x[i]);
	if (poison & 1)
		fprintf(out, ") :poison)\n");
	else
		fprintf(out, ") #x%llx)\n", (unsigned long long)get(&dst, ow));
	rows++;
}

int main(int argc, char **argv)
{
	if (argc != 5 || (strcmp(argv[3], "0") && strcmp(argv[3], "1")) || (strcmp(argv[4], "0") && strcmp(argv[4], "1"))) {
		fprintf(stderr, "usage: nirfold OPS.txt OUT.lisp FP32-FLUSH FP16-FLUSH (each 0 or 1)\n");
		return 1;
	}
	if (read_ops(argv[1]))
		return 1;
	mode = (argv[3][0] == '1' ? FLOAT_CONTROLS_DENORM_FLUSH_TO_ZERO_FP32 : 0) |
	       (argv[4][0] == '1' ? FLOAT_CONTROLS_DENORM_FLUSH_TO_ZERO_FP16 : 0);
	out = fopen(argv[2], "w");
	if (!out) {
		fprintf(stderr, "nirfold: %s: cannot open\n", argv[2]);
		return 1;
	}
	fprintf(out, "(in-package :nir-judge)\n(nir-fold-mode %s %s)\n", argv[3], argv[4]);
	for (size_t n = 0; n < nops; n++) {
		const struct op *op = &ops[n];
		int found = -1;
		for (unsigned o = 0; o < nir_num_opcodes; o++)
			if (nir_op_infos[o].name && !strcmp(nir_op_infos[o].name, op->name))
				found = o;
		if (found < 0) {
			fprintf(stderr, "nirfold: NIR has no operation %s\n", op->name);
			return 1;
		}
		const nir_op_info *info = &nir_op_infos[found];
		for (int k = 0; k < 2 && op->widths[k]; k++) {
			int w = op->widths[k];
			uint64_t x[3] = {0, 0, 0};
			unsigned na = info->num_inputs;
			/* every pair of edge values (every edge value alone for one operand, the first operand's edges
			   against the others' for three), then random ones */
			unsigned e0 = edges(op->src[0], w), e1 = na > 1 ? edges(op->src[1], w) : 1;
			for (unsigned i = 0; i < e0; i++)
				for (unsigned j = 0; j < e1; j++) {
					x[0] = edge(op->src[0], w, i);
					if (na > 1)
						x[1] = edge(op->src[1], w, j);
					if (na > 2)
						x[2] = edge(op->src[2], w, (i + j) % edges(op->src[2], w));
					fold(info, found, op, w, x);
				}
			for (unsigned r = 0; r < (na == 1 ? 200 : 400); r++) {
				for (unsigned i = 0; i < na; i++)
					x[i] = random_value(op->src[i], w);
				fold(info, found, op, w, x);
			}
		}
	}
	if (fclose(out)) {
		fprintf(stderr, "nirfold: %s: write failed\n", argv[2]);
		return 1;
	}
	fprintf(stderr, "nirfold: %ld folds\n", rows);
	return 0;
}
