/* SPDX-License-Identifier: GPL-3.0-or-later */
/* hexgen: QEMU's Hexagon instruction tables as Lisp for src/isa/hexagon/gen.

   hexgen -v VERSION -q QEMU-TARGET-HEXAGON-DIR -o OUTDIR

   hexgen is built with QEMU's target/hexagon on its include path and
   includes its imported tables as they are (GPL-2.0-or-later, Qualcomm's
   own files, which QEMU imports): encode.def (every encoding: the 32-bit
   instructions, the duplex sub-instructions, HVX), the idef files (each
   instruction's syntax, attributes and semantics), macros.def and
   mmvec/macros.def (the attributes of each f-macro), iclass.def (the slots
   of each instruction class). It reads tag_rev_info.c.inc (the version that
   adds or removes an instruction) and attribs_def.h.inc as text from the
   directory given. It writes

     OUTDIR/insns.lisp   the scalar instructions and the duplex sub-instructions
     OUTDIR/hvx.lisp     the HVX instructions (mmvec)
     OUTDIR/tables.lisp  the instruction classes' slots, the attributes' names

   one form per instruction,

     (defhexinsn A2_add "1111 0011 000 s:5 -- 0 t:5 --- d:5"
       :class :normal :syntax "Rd32=add(Rs32,Rt32)"
       :regs ((:r d 32)) ... :imms ((:s 16 0)) :attribs (:archv2) :since 5
       :sem (:= RdV (:add RsV RtV)))

   The encoding is in the notation of definsn (src/core/isa.lisp), MSB
   first: the fixed bits, '-' a bit the instruction does not decode (the
   parse bits PP of a 32-bit word too: the packet reads them), and a field
   per letter of QEMU's encoding string: d e s t u v w x y for the
   registers, i for the first immediate and j for the second (QEMU's i and
   I: Lisp folds case). A field in pieces is written in pieces, the most
   significant first, as NAME_K for K from the count less one down to 0
   (i_1:12 ... i_0:14). The endloops have no encoding (nil, class
   :pseudo): the parse bits of a packet's first two words say them. A duplex sub-instruction (classes :sub-a :sub-l1
   :sub-l2 :sub-s1 :sub-s2) is a 16-bit word: its group in bits 15-13 (A 0,
   L1 1, L2 2, S1 3, S2 4) and its 13 bits.

   :regs are the register operands of the syntax in order, (KIND ID WIDTH
   [:new]) after QEMU's hex_common.py: KIND one of :r :p :c :m :n :g :s and
   for HVX :v :q :o (the letter M N O R C P Q X S G V Z A L K, lower case),
   ID the letters (d s t u v w x y e and doubled for a pair), WIDTH the
   number of registers the field can name (32 16 8 4 2), :new for an
   operand written NAME.new. :imms are the immediates in order, (TYPE BITS
   SHIFT FIELD): TYPE s u r m in lower case, r a PC-relative one, SHIFT the
   scale (#u6:2), FIELD i for QEMU's first immediate (its letter in lower
   case, field i) or j for the second (upper case, field I). Lisp folds
   case, so the semantics name the second immediate's value XjV, not
   QEMU's XiV (UiV is UjV, SiV is SjV).

   :attribs are the instruction's ATTRIBS with the attributes of the
   f-macros its semantics use (macros.def, recursively, as hex_common.py
   collects them), and those QEMU's hex_common.py adds to the macros
   (fLOAD: A_SCALAR_LOAD ...) and to conditional jumps and calls
   (A_CONDEXEC), each without its A_ and in lower case. :since and
   :removed are the versions of tag_rev_info.c.inc (5 for V5, 55, 60 ...
   85); an instruction it does not list is in every version (:since 5).

   :sem is the semantics as the tree csem.c reads (its header), or
   (:unparsed "TEXT" "REASON") where it cannot read it.

   The output depends only on the tables, so a rerun gives identical bytes. */
#include <ctype.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "hexgen.h"

static void die(const char *fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);
	fprintf(stderr, "hexgen: ");
	vfprintf(stderr, fmt, ap);
	fprintf(stderr, "\n");
	va_end(ap);
	exit(1);
}

static void *xmalloc(size_t n)
{
	void *p = calloc(1, n);
	if (!p) die("out of memory");
	return p;
}

static char *xstrdup(const char *s)
{
	char *d = xmalloc(strlen(s) + 1);
	strcpy(d, s);
	return d;
}

/* ---- the tables ------------------------------------------------------------- */

enum { C_NORMAL, C_SUB_A, C_SUB_L1, C_SUB_L2, C_SUB_S1, C_SUB_S2, C_HVX, C_NONE };
static const char *class_names[] = {":normal", ":sub-a", ":sub-l1", ":sub-l2", ":sub-s1", ":sub-s2", ":hvx"};

struct insn {
	const char *tag, *syntax, *attribs, *sem, *file;
	int ext;                     /* 1: EXTINSN (HVX) */
	const char *enc;
	int cls;
	int since, removed;
};

#define MAXI 4096
static struct insn insns[MAXI];
static int ninsns;

struct enc { const char *tag, *str; int cls; };
static struct enc encs[MAXI];
static int nencs;

struct macro { const char *name, *beh, *attribs; };
static struct macro macros[1024];
static int nmacros;

static const char *cur_file;

static void add_insn(const char *tag, const char *syntax, const char *attribs, const char *sem, int ext)
{
	if (ninsns == MAXI) die("too many instructions");
	insns[ninsns].tag = tag;
	insns[ninsns].syntax = syntax;
	insns[ninsns].attribs = attribs;
	insns[ninsns].sem = sem;
	insns[ninsns].file = cur_file;
	insns[ninsns].ext = ext;
	insns[ninsns].cls = C_NONE;
	ninsns++;
}

static void add_enc(const char *tag, const char *cls, const char *str)
{
	int c = C_NORMAL;
	if (!strcmp(cls, "SUBINSN_A")) c = C_SUB_A;
	else if (!strcmp(cls, "SUBINSN_L1")) c = C_SUB_L1;
	else if (!strcmp(cls, "SUBINSN_L2")) c = C_SUB_L2;
	else if (!strcmp(cls, "SUBINSN_S1")) c = C_SUB_S1;
	else if (!strcmp(cls, "SUBINSN_S2")) c = C_SUB_S2;
	else if (!strcmp(cls, "EXT_mmvec")) c = C_HVX;
	else if (strcmp(cls, "NORMAL")) return;      /* HLX, HMX: not read */
	if (nencs == MAXI) die("too many encodings");
	encs[nencs].tag = tag;
	encs[nencs].str = str;
	encs[nencs].cls = c;
	nencs++;
}

static void add_macro(const char *name, const char *beh, const char *attribs)
{
	if (nmacros == (int)(sizeof macros / sizeof macros[0])) die("too many macros");
	macros[nmacros].name = name;
	macros[nmacros].beh = beh;
	macros[nmacros].attribs = attribs;
	nmacros++;
}

#define STR(X) #X
#define XSTR(X) STR(X)

static void read_encodings(void)
{
#define DEF_ENC32(TAG, STR_) add_enc(#TAG, "NORMAL", STR_);
#define DEF_ENC_SUBINSN(TAG, CLASS, STR_) add_enc(#TAG, #CLASS, STR_);
#define DEF_EXT_ENC(TAG, CLASS, STR_) add_enc(#TAG, XSTR(CLASS), STR_);
#include "imported/encode.def"
#undef DEF_ENC32
#undef DEF_ENC_SUBINSN
#undef DEF_EXT_ENC
}

static void read_idefs(void)
{
#define Q6INSN(TAG, BEH, ATTRIBS, DESCR, SEM) add_insn(#TAG, BEH, XSTR(ATTRIBS), XSTR(SEM), 0);
#define EXTINSN(TAG, BEH, ATTRIBS, DESCR, SEM) add_insn(#TAG, BEH, XSTR(ATTRIBS), XSTR(SEM), 1);
	cur_file = "branch.idef";
#include "imported/branch.idef"
	cur_file = "ldst.idef";
#include "imported/ldst.idef"
	cur_file = "compare.idef";
#include "imported/compare.idef"
	cur_file = "mpy.idef";
#include "imported/mpy.idef"
	cur_file = "alu.idef";
#include "imported/alu.idef"
	cur_file = "float.idef";
#include "imported/float.idef"
	cur_file = "shift.idef";
#include "imported/shift.idef"
	cur_file = "system.idef";
#include "imported/system.idef"
	cur_file = "subinsns.idef";
#include "imported/subinsns.idef"
#define EXTNAME mmvec
#define EXTSTR "mmvec"
	cur_file = "mmvec/ext.idef";
#include "imported/mmvec/ext.idef"
#undef EXTNAME
#undef EXTSTR
#undef Q6INSN
#undef EXTINSN
}

static void read_macros(void)
{
#define DEF_MACRO(NAME, BEH, ATTRS) add_macro(#NAME, XSTR(BEH), XSTR(ATTRS));
#include "imported/macros.def"
#include "imported/mmvec/macros.def"
#undef DEF_MACRO
}

/* the slots of each instruction class (iclass.def): "0123" ... by number */
static const char *iclass_slots[16];
static const char *iclass_names[16];
static int niclass;

static void read_iclasses(void)
{
#define DEF_PP_ICLASS32(TYPE, SLOTS, UNITS) \
	if (niclass < 16) { iclass_names[niclass] = #TYPE; iclass_slots[niclass] = #SLOTS; niclass++; }
#define DEF_EE_ICLASS32(TYPE, SLOTS, UNITS)
#include "imported/iclass.def"
#undef DEF_PP_ICLASS32
#undef DEF_EE_ICLASS32
}

/* ---- tag_rev_info.c.inc and attribs_def.h.inc, as text ---------------------- */

static int version_of(const char *s)
{
	if (!strncmp(s, "HEX_VER_V", 9)) return atoi(s + 9);
	if (!strcmp(s, "HEX_VER_NONE")) return 0;
	die("unknown version %s", s);
	return 0;
}

static void read_versions(const char *dir)
{
	char path[1024], line[512];
	FILE *f;
	snprintf(path, sizeof path, "%s/tag_rev_info.c.inc", dir);
	f = fopen(path, "r");
	if (!f) die("cannot read %s", path);
	char ent[2048] = "";
	while (fgets(line, sizeof line, f)) {
		char tag[128], intro[64], rem[64];
		/* an entry may go on over lines: gather it up to its } */
		if (!ent[0] && !strchr(line, '[')) continue;
		if (strlen(ent) + strlen(line) >= sizeof ent) die("an entry of tag_rev_info.c.inc too long");
		strcat(ent, line);
		if (!strchr(ent, '}')) continue;
		if (sscanf(ent, " [%127[^]]] = { .introduced = %63[^,], .removed = %63[^ }\n]", tag, intro, rem) != 3) {
			ent[0] = 0;
			continue;
		}
		ent[0] = 0;
		for (int i = 0; i < ninsns; i++)
			if (!strcmp(insns[i].tag, tag)) {
				insns[i].since = version_of(intro);
				insns[i].removed = version_of(rem);
			}
	}
	fclose(f);
}

#define MAXA 512
static char *attrib_names[MAXA];
static int nattribs;

static void read_attrib_names(const char *dir)
{
	char path[1024], line[512];
	FILE *f;
	snprintf(path, sizeof path, "%s/attribs_def.h.inc", dir);
	f = fopen(path, "r");
	if (!f) die("cannot read %s", path);
	while (fgets(line, sizeof line, f)) {
		char name[128];
		if (sscanf(line, " DEF_ATTRIB(%127[A-Za-z0-9_]", name) == 1 && nattribs < MAXA)
			attrib_names[nattribs++] = xstrdup(name);
	}
	fclose(f);
}

/* ---- attributes ------------------------------------------------------------- */

struct set { const char *v[256]; int n; };

static void set_add(struct set *s, const char *x)
{
	for (int i = 0; i < s->n; i++)
		if (!strcmp(s->v[i], x)) return;
	if (s->n == 256) die("too many attributes");
	s->v[s->n++] = x;
}

/* the A_ names of TEXT ("ATTRIBS(A_X,A_Y)" or "(A_X)") into S */
static void attribs_into(struct set *s, const char *text)
{
	const char *p = text;
	while ((p = strstr(p, "A_"))) {
		char buf[128];
		size_t n = 0;
		if (p > text && (isalnum((unsigned char)p[-1]) || p[-1] == '_')) { p += 2; continue; }
		while ((isalnum((unsigned char)p[n]) || p[n] == '_') && n < sizeof buf - 1) { buf[n] = p[n]; n++; }
		buf[n] = 0;
		set_add(s, xstrdup(buf));
		p += n;
	}
}

static struct macro *find_macro(const char *name, size_t n)
{
	for (int i = 0; i < nmacros; i++)
		if (strlen(macros[i].name) == n && !strncmp(macros[i].name, name, n)) return &macros[i];
	return NULL;
}

/* attributes QEMU's hex_common.py gives macros of its own (calculate_attribs) */
static const struct { const char *macro, *attrib; } qemu_macro_attribs[] = {
	{"fREAD_PC", "A_IMPLICIT_READS_PC"}, {"fTRAP", "A_IMPLICIT_READS_PC"},
	{"fSET_OVERFLOW", "A_IMPLICIT_WRITES_USR"}, {"fSET_LPCFG", "A_IMPLICIT_WRITES_USR"},
	{"fCLEAR_RTE_EX", "A_IMPLICIT_WRITES_SSR"}, {"fLOAD", "A_SCALAR_LOAD"}, {"fSTORE", "A_SCALAR_STORE"},
	{"fSET_K0_LOCK", "A_IMPLICIT_READS_PC"}, {"fSET_TLB_LOCK", "A_IMPLICIT_READS_PC"},
	{"fLSBNEW0", "A_IMPLICIT_READS_P0"}, {"fLSBNEW0NOT", "A_IMPLICIT_READS_P0"},
	{"fREAD_P0", "A_IMPLICIT_READS_P0"}, {"fLSBNEW1", "A_IMPLICIT_READS_P1"},
	{"fLSBNEW1NOT", "A_IMPLICIT_READS_P1"}, {"fREAD_P3", "A_IMPLICIT_READS_P3"},
	{"fREAD_SP", "A_IMPLICIT_READS_SP"}, {NULL, NULL}
};

/* the attributes of the macros TEXT names, and of the macros theirs name */
static void macro_attribs_into(struct set *s, const char *text, int depth)
{
	const char *p = text;
	if (depth > 32) die("macros nest too deep");
	while (*p) {
		if (isalpha((unsigned char)*p) || *p == '_') {
			size_t n = 0;
			struct macro *m;
			if (p > text && (isalnum((unsigned char)p[-1]) || p[-1] == '_')) { p++; continue; }
			while (isalnum((unsigned char)p[n]) || p[n] == '_') n++;
			if ((m = find_macro(p, n))) {
				attribs_into(s, m->attribs);
				for (int i = 0; qemu_macro_attribs[i].macro; i++)
					if (!strcmp(qemu_macro_attribs[i].macro, m->name)) set_add(s, qemu_macro_attribs[i].attrib);
				if (strncmp(m->beh, p, n) || 1) {
					/* a macro naming itself would loop: skip it */
					if (!strstr(m->beh, m->name)) macro_attribs_into(s, m->beh, depth + 1);
				}
			}
			p += n;
		} else {
			p++;
		}
	}
}

/* hex_common.py's is_cond_jump and is_cond_call: "if" before fBRANCH,
   fJUMPR or fCALL in the semantics (J2_rte and the endloops excepted) */
static int cond_cof(const struct insn *in, const struct set *a)
{
	const char *i = strstr(in->sem, "if");
	if (!i) return 0;
	if (strstr(i, "fCALL")) return 1;
	if (!strcmp(in->tag, "J2_rte")) return 0;
	for (int k = 0; k < a->n; k++)
		if (!strcmp(a->v[k], "A_HWLOOP0_END") || !strcmp(a->v[k], "A_HWLOOP1_END")) return 0;
	return strstr(i, "fBRANCH") || strstr(i, "fJUMPR");
}

static int cmpstr(const void *a, const void *b) { return strcmp(*(char *const *)a, *(char *const *)b); }

static void lower_name(char *out, const char *in)
{
	for (; *in; in++) *out++ = (char)tolower((unsigned char)(*in == '_' ? '-' : *in));
	*out = 0;
}

/* ---- operands --------------------------------------------------------------- */

/* hex_common.py's regre and immre over the syntax: register operands
   (KIND ID SUFFIX WIDTH) and immediates (TYPE BITS SHIFT), each once */
static void print_operands(FILE *f, const char *syn)
{
	char seen[64][16];
	int nseen = 0;
	const char *p;
	fprintf(f, "\n  :regs (");
	{
		int first = 1;
		for (p = syn; *p; p++) {
			const char *q = p;
			char kind, id[8], digits[8];
			int nid = 0, nd = 0, isnew = 0;
			if (!strchr("MNORCPQXSGVZALK", *p)) continue;
			if (p >= syn + 3 && !strncmp(p - 3, "DUP", 3)) continue;
			if (p > syn && (isalnum((unsigned char)p[-1]) || p[-1] == '_')) continue;
			kind = *q++;
			while (strchr("stuvwxyzdefg", *q) && *q && nid < 7) id[nid++] = *q++;
			id[nid] = 0;
			if (!nid) continue;
			if (*q == '.' && strchr("LlHh", q[1]) && q[1]) q += 2;
			else if (strchr("LlHh", *q) && *q) q++;
			while (isdigit((unsigned char)*q) && nd < 7) digits[nd++] = *q++;
			digits[nd] = 0;
			if (!nd) continue;
			if (*q == 'S') q++;
			if (!strncmp(q, ".new", 4)) isnew = 1;
			{
				char key[16];
				int dup = 0;
				snprintf(key, sizeof key, "%c%s%s", kind, id, isnew ? "N" : "");
				for (int i = 0; i < nseen; i++)
					if (!strcmp(seen[i], key)) dup = 1;
				if (!dup && nseen < 64) {
					strcpy(seen[nseen++], key);
					fprintf(f, "%s(:%c %s %s%s)", first ? "" : " ", tolower((unsigned char)kind), id, digits,
						isnew ? " :new" : "");
					first = 0;
				}
			}
			p = q - 1;
		}
	}
	fprintf(f, ")\n  :imms (");
	{
		int first = 1;
		char iseen[8][8];
		int ni = 0;
		for (p = syn; (p = strchr(p, '#')); p++) {
			char t = p[1];
			int bits, shift = 0, n = 0;
			char key[8];
			int dup = 0;
			if (!t || !strchr("rRsSuUm", t)) continue;
			if (!isdigit((unsigned char)p[2])) continue;
			bits = atoi(p + 2);
			{
				const char *q = p + 2;
				while (isdigit((unsigned char)*q)) q++;
				if (*q == ':' && isdigit((unsigned char)q[1])) shift = atoi(q + 1);
			}
			snprintf(key, sizeof key, "%c", t);
			for (int i = 0; i < ni; i++)
				if (!strcmp(iseen[i], key)) dup = 1;
			if (dup) continue;
			if (ni < 8) strcpy(iseen[ni++], key);
			(void)n;
			fprintf(f, "%s(:%c %d %d %c)", first ? "" : " ", tolower((unsigned char)t), bits, shift,
				islower((unsigned char)t) ? 'i' : 'j');
			first = 0;
		}
	}
	fprintf(f, ")");
}

/* ---- encodings -------------------------------------------------------------- */

/* QEMU's encoding string as definsn's: a 32-bit word (or a sub-instruction's
   13 bits after its group, a 16-bit word) MSB first */
static char *convert_encoding(const char *s, int cls)
{
	char bits[64];
	int n = 0;
	static char out[512];
	char *o = out;
	for (const char *p = s; *p; p++) {
		if (*p == ' ' || *p == '\t') continue;
		if (n == 63) die("encoding too long: %s", s);
		bits[n++] = *p;
	}
	if (cls >= C_SUB_A && cls <= C_SUB_S2) {
		if (n != 13) die("sub-instruction encoding of %d bits: %s", n, s);
		{
			int g = cls == C_SUB_A ? 0 : cls == C_SUB_L1 ? 1 : cls == C_SUB_L2 ? 2 : cls == C_SUB_S1 ? 3 : 4;
			o += sprintf(o, "%d%d%d", (g >> 2) & 1, (g >> 1) & 1, g & 1);
		}
	} else if (n != 32) {
		die("encoding of %d bits: %s", n, s);
	}
	/* map the letters; P (the parse bits) is not decoded */
	for (int i = 0; i < n; i++) {
		char c = bits[i];
		if (c == 'P' || c == '-') bits[i] = '-';
		else if (c == 'I') bits[i] = 'j';
		else if (c == '0' || c == '1') ;
		else if (!islower((unsigned char)c)) die("unknown encoding letter %c in %s", c, s);
	}
	/* count each letter's pieces */
	{
		int pieces[128] = {0};
		int left[128];
		for (int i = 0; i < n; i++) {
			char c = bits[i];
			if (islower((unsigned char)c) && (i == 0 || bits[i - 1] != c)) pieces[(int)c]++;
		}
		memcpy(left, pieces, sizeof left);
		for (int i = 0; i < n;) {
			char c = bits[i];
			if (islower((unsigned char)c)) {
				int w = 0;
				while (i < n && bits[i] == c) { w++; i++; }
				if (o != out) *o++ = ' ';
				if (pieces[(int)c] > 1)
					o += sprintf(o, "%c_%d:%d", c, --left[(int)c], w);
				else
					o += sprintf(o, "%c:%d", c, w);
			} else {
				if (o != out && (i == 0 || islower((unsigned char)bits[i - 1]))) *o++ = ' ';
				*o++ = c;
				i++;
			}
		}
		*o = 0;
	}
	return out;
}

/* ---- output ----------------------------------------------------------------- */

static void print_string(FILE *f, const char *s)
{
	fputc('"', f);
	for (; *s; s++) {
		if (*s == '"' || *s == '\\') fputc('\\', f);
		fputc(*s, f);
	}
	fputc('"', f);
}

static void header(FILE *f, const char *name, const char *what, const char *version)
{
	fprintf(f, ";;;; %s - %s (generated, do not edit).\n", name, what);
	fprintf(f, ";;;; SPDX-License-Identifier: GPL-3.0-or-later\n;;;;\n");
	fprintf(f, ";;;; GENERATED by tools/hexgen (hexgen) from QEMU %s, target/hexagon:\n", version);
	fprintf(f, ";;;; imported/encode.def, the idef files, macros.def, iclass.def,\n");
	fprintf(f, ";;;; tag_rev_info.c.inc, attribs_def.h.inc (Qualcomm's, GPL-2.0-or-later)\n");
	fprintf(f, ";;;; [QEMUHEX]. Do not edit: build with -DXSPE_REGEN=ON and run the\n");
	fprintf(f, ";;;; target hexagon-regen (src/isa/hexagon/README.md). The fields of each\n");
	fprintf(f, ";;;; form: tools/hexgen/hexgen.c.\n\n(in-package :isa.hexagon)\n");
}

static int unparsed;

static void print_insn(FILE *f, struct insn *in)
{
	struct set a = {{0}, 0};
	char name[128];
	node *sem;
	char err[300];
	attribs_into(&a, in->attribs);
	macro_attribs_into(&a, in->sem, 0);
	if (cond_cof(in, &a)) set_add(&a, "A_CONDEXEC");
	qsort(a.v, (size_t)a.n, sizeof a.v[0], cmpstr);
	fprintf(f, "\n(defhexinsn %s ", in->tag);
	if (in->enc) print_string(f, convert_encoding(in->enc, in->cls));
	else fprintf(f, "nil");
	fprintf(f, "\n  :class %s :syntax ", in->enc ? class_names[in->cls] : ":pseudo");
	print_string(f, in->syntax);
	print_operands(f, in->syntax);
	fprintf(f, "\n  :attribs (");
	for (int i = 0; i < a.n; i++) {
		lower_name(name, a.v[i] + 2);
		fprintf(f, "%s:%s", i ? " " : "", name);
	}
	fprintf(f, ")\n  :since %d", in->since ? in->since : 5);
	if (in->removed) fprintf(f, " :removed %d", in->removed);
	fprintf(f, "\n  :sem ");
	sem = csem_parse(in->sem, err, sizeof err);
	if (sem) {
		csem_print(f, sem, 7, 110);
	} else {
		unparsed++;
		fprintf(f, "(:unparsed ");
		print_string(f, in->sem);
		fprintf(f, " ");
		print_string(f, err);
		fprintf(f, ")");
	}
	fprintf(f, ")\n");
}

static FILE *open_out(const char *dir, const char *name)
{
	char path[1024];
	FILE *f;
	snprintf(path, sizeof path, "%s/%s", dir, name);
	f = fopen(path, "w");
	if (!f) die("cannot write %s", path);
	return f;
}

int main(int argc, char **argv)
{
	const char *version = NULL, *qdir = NULL, *out = NULL;
	FILE *f;
	int nsc = 0, nhvx = 0, nmiss = 0;
	for (int i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "-v") && i + 1 < argc) version = argv[++i];
		else if (!strcmp(argv[i], "-q") && i + 1 < argc) qdir = argv[++i];
		else if (!strcmp(argv[i], "-o") && i + 1 < argc) out = argv[++i];
		else die("usage: hexgen -v VERSION -q QEMU-TARGET-HEXAGON-DIR -o OUTDIR");
	}
	if (!version || !qdir || !out) die("usage: hexgen -v VERSION -q QEMU-TARGET-HEXAGON-DIR -o OUTDIR");
	read_encodings();
	read_idefs();
	read_macros();
	read_iclasses();
	read_versions(qdir);
	read_attrib_names(qdir);
	/* each instruction's encoding; an instruction with none is left out (the
	   idef's pseudo instructions: the endloops, which parse bits encode) */
	for (int i = 0; i < ninsns; i++)
		for (int k = 0; k < nencs; k++)
			if (!strcmp(encs[k].tag, insns[i].tag)) {
				insns[i].enc = encs[k].str;
				insns[i].cls = encs[k].cls;
			}

	f = open_out(out, "insns.lisp");
	header(f, "insns.lisp", "Hexagon scalar instructions and duplex sub-instructions", version);
	for (int i = 0; i < ninsns; i++) {
		struct insn *in = &insns[i];
		if (in->ext) continue;
		if (!in->enc) {
			/* the endloops: no encoding of their own, the parse bits of a
			   packet's first two words say them (class :pseudo, no encoding) */
			if (strncmp(in->tag, "J2_endloop", 10)) { nmiss++; continue; }
		}
		print_insn(f, in);
		nsc++;
	}
	fclose(f);

	f = open_out(out, "hvx.lisp");
	header(f, "hvx.lisp", "Hexagon HVX instructions (mmvec)", version);
	for (int i = 0; i < ninsns; i++) {
		struct insn *in = &insns[i];
		if (!in->ext) continue;
		if (!in->enc) { nmiss++; continue; }
		print_insn(f, in);
		nhvx++;
	}
	fclose(f);

	f = open_out(out, "tables.lisp");
	header(f, "tables.lisp", "Hexagon instruction classes and attributes", version);
	fprintf(f, "\n;; iclass.def: each 32-bit instruction class (bits 31-28) and the slots it may go in\n");
	fprintf(f, "(defparameter *hex-iclass-slots*\n  '(");
	for (int i = 0; i < niclass; i++)
		fprintf(f, "%s(%d \"%s\" \"%s\")", i ? "\n    " : "", i, iclass_names[i], iclass_slots[i]);
	fprintf(f, "))\n\n;; attribs_def.h.inc: every attribute's name, without A_, in its order\n");
	fprintf(f, "(defparameter *hex-attribute-names*\n  '(");
	for (int i = 0; i < nattribs; i++) {
		char name[128];
		lower_name(name, attrib_names[i] + (strncmp(attrib_names[i], "A_", 2) ? 0 : 2));
		fprintf(f, "%s:%s", i == 0 ? "" : (i % 6 == 0 ? "\n    " : " "), name);
	}
	fprintf(f, "))\n");
	fclose(f);
	fprintf(stderr, "hexgen: %d scalar and sub-instructions, %d HVX, %d without an encoding left out, "
		"%d semantics not read\n", nsc, nhvx, nmiss, unparsed);
	return 0;
}
