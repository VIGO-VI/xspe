/* SPDX-License-Identifier: GPL-3.0-or-later */
/* agxgen: the AGX description's tables (src/isa/agx/gen) from Mesa's Asahi driver.

     agxgen --mesa DIR --commit HASH -o OUTDIR

   DIR is a checkout of the Mesa fork docs/refs.md names ([MESAAGX]) at commit HASH (named in the output's
   headers). Reads

     src/asahi/isa/AGX2.xml        the shader ISA: its operand encodings, enumerations and instructions (the
                                   file Mesa's own isa.py, gen-disasm.py and the compiler's packer read)
     src/asahi/genxml/cmdbuf.xml   the command structures: the control streams' words (CDM, VDM, PPP), the
                                   USC words of a pipeline, textures, samplers, the ZLS control

   and writes

     OUTDIR/isa.lisp   DEFAGX-ENUM, DEFAGX-ENCODING and DEFAGX-INSN forms (src/isa/agx/defagx.lisp)
     OUTDIR/cmds.lisp  DEFAGX-CENUM and DEFAGX-STRUCT forms (src/isa/agx/defcmd.lisp)

   The rules are isa.py's ([MESAAGX] src/asahi/isa/isa.py), made again here:
     - a bit list "a:b c -d:-e" is a field's bits from its low end up; a negative bit of a <define>d operand
       counts from the end of the instruction's longest form (isa.py's specialize: the bit modulo the length
       in bits);
     - an instruction of two lengths has the length modifier, the <define> "length" (bit 15), unless it
       names its own; an <ins> of a <group> takes the group's parts, its attributes replacing a name in an
       <exact> text (isa.py's substitutions);
     - an <encoding> with <case>s is each case joined with the encoding's own parts (the encoding's
       modifiers first, its properties over the case's).
   A fixed bit may be a part's too: it pins that bit of the part (ldimm16's and ldimm32's bit 8 is their
   destination's size bit). Two parts may share a bit: both read it (icsel's bit 8 is the size bit of its
   destination and of both its selected sources); the form's :shared lists such bits, and an encoder must
   give them one value. Checks: a bit past the longest form,
   an <exact> text of the wrong length, a length bit past the shortest form (the decoder
   reads it first, then the word as long as the form it gives: a fixed bit past the short form, funop's
   opcode bits 32 and 33, is 0 there), an unknown element or attribute (stops with the file, the line and the name). */
#include <inttypes.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "xmlr.h"

static const char *commit, *outdir;

static void die(const char *fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);
	fprintf(stderr, "agxgen: ");
	vfprintf(stderr, fmt, ap);
	fprintf(stderr, "\n");
	va_end(ap);
	exit(1);
}

static char *read_file(const char *path, size_t *n)
{
	FILE *f = fopen(path, "rb");
	if (!f)
		die("cannot read %s", path);
	fseek(f, 0, SEEK_END);
	long len = ftell(f);
	fseek(f, 0, SEEK_SET);
	char *buf = malloc((size_t)len + 1);
	if (!buf || fread(buf, 1, (size_t)len, f) != (size_t)len)
		die("cannot read %s", path);
	buf[len] = 0;
	fclose(f);
	*n = (size_t)len;
	return buf;
}

/* ---- bit sets of up to 128 bits -------------------------------------------------------------------------- */

typedef struct {
	uint64_t w[2];
} B128;

static void bset(B128 *b, int i) { b->w[i >> 6] |= 1ull << (i & 63); }
static int bget(const B128 *b, int i) { return (int)((b->w[i >> 6] >> (i & 63)) & 1); }
static int bany(B128 a, B128 b) { return (a.w[0] & b.w[0]) || (a.w[1] & b.w[1]); }
static void bor(B128 *a, B128 b) { a->w[0] |= b.w[0], a->w[1] |= b.w[1]; }

static void print_b128(FILE *o, B128 b)
{
	if (b.w[1])
		fprintf(o, "#x%" PRIX64 "%016" PRIX64, b.w[1], b.w[0]);
	else
		fprintf(o, "#x%" PRIX64, b.w[0]);
}

/* ---- bit lists -------------------------------------------------------------------------------------------- */

#define MAXR 8
typedef struct {
	int n;
	int lo[MAXR], hi[MAXR];
} Bits;

static Bits parse_bits(const char *spec, const X *at, const char *file)
{
	Bits b = {0};
	const char *p = spec;
	while (*p) {
		while (*p == ' ')
			p++;
		if (!*p)
			break;
		if (b.n == MAXR)
			die("%s line %d: more than %d ranges in \"%s\"", file, at->line, MAXR, spec);
		char *e;
		long lo = strtol(p, &e, 10), hi = lo;
		if (e == p)
			die("%s line %d: bad bit list \"%s\"", file, at->line, spec);
		p = e;
		if (*p == ':') {
			p++;
			hi = strtol(p, &e, 10);
			if (e == p)
				die("%s line %d: bad bit list \"%s\"", file, at->line, spec);
			p = e;
		}
		if (lo > hi)
			die("%s line %d: range %ld:%ld runs down in \"%s\"", file, at->line, lo, hi, spec);
		b.lo[b.n] = (int)lo, b.hi[b.n] = (int)hi, b.n++;
	}
	if (!b.n)
		die("%s line %d: empty bit list", file, at->line);
	return b;
}

/* isa.py's specialize: each bit modulo LENGTH bits (Python's modulo: a negative bit from the end) */
static Bits specialize(Bits b, int length)
{
	for (int i = 0; i < b.n; i++) {
		b.lo[i] = ((b.lo[i] % length) + length) % length;
		b.hi[i] = ((b.hi[i] % length) + length) % length;
	}
	return b;
}

static B128 bits_mask(Bits b, const X *at, const char *file)
{
	B128 m = {{0, 0}};
	for (int i = 0; i < b.n; i++)
		for (int k = b.lo[i]; k <= b.hi[i]; k++) {
			if (k < 0 || k >= 128)
				die("%s line %d: bit %d outside 0..127", file, at->line, k);
			if (bget(&m, k))
				die("%s line %d: bit %d twice in one list", file, at->line, k);
			bset(&m, k);
		}
	return m;
}

static void print_bits(FILE *o, Bits b)
{
	fputc('(', o);
	for (int i = 0; i < b.n; i++)
		fprintf(o, "%s(%d %d)", i ? " " : "", b.lo[i], b.hi[i]);
	fputc(')', o);
}

static void check_attrs(const X *x, const char *file, const char *const *known)
{
	/* xmlr's attr holds names and values in turn, nattr of them */
	for (size_t i = 0; i + 1 < x->nattr; i += 2) {
		int ok = 0;
		for (const char *const *k = known; *k && !ok; k++)
			ok = !strcmp(*k, x->attr[i]);
		if (!ok)
			die("%s line %d: <%s> has an attribute %s the generator does not know", file, x->line, x->tag,
			    x->attr[i]);
	}
}

static void lisp_string(FILE *o, const char *s)
{
	fputc('"', o);
	for (; *s; s++) {
		if (*s == '"' || *s == '\\')
			fputc('\\', o);
		fputc(*s, o);
	}
	fputc('"', o);
}

/* ---- AGX2.xml -------------------------------------------------------------------------------------------- */

static const char *isa_file = "src/asahi/isa/AGX2.xml";

/* a part: an operand, a modifier or an immediate */
typedef struct {
	char role;          /* 'd' a destination, 's' a source, 'm' a modifier, 'i' an immediate */
	const char *name;   /* a modifier's or an immediate's name; an operand's define name or "" */
	const char *kind;   /* an operand's encoding, a modifier's or an immediate's kind */
	int shift;          /* an immediate's shift */
	Bits bits;
	int negative;       /* a bit list with negative bits: specialized to the instruction's longest form */
	const X *x;
} Part;

#define MAXDEF 64
static struct {
	const char *name;
	Part p;
} defs[MAXDEF];
static int ndefs;

static const Part *find_def(const char *name)
{
	for (int i = 0; i < ndefs; i++)
		if (!strcmp(defs[i].name, name))
			return &defs[i].p;
	return NULL;
}

static int has_negative(Bits b)
{
	for (int i = 0; i < b.n; i++)
		if (b.lo[i] < 0 || b.hi[i] < 0)
			return 1;
	return 0;
}

/* the value of an <exact>'s bit string TEXT (its first character the field's highest bit, as isa.py's
   parse_bitstring reverses it) deposited at MASK's bits from the lowest up */
static B128 deposit(B128 mask, const char *text, const X *at)
{
	int n = 0;
	for (int k = 0; k < 128; k++)
		n += bget(&mask, k);
	if ((int)strlen(text) != n)
		die("%s line %d: <exact> \"%s\" of %zu bits on %d bits", isa_file, at->line, text, strlen(text), n);
	B128 v = {{0, 0}};
	int i = 0;
	for (int k = 0; k < 128; k++)
		if (bget(&mask, k)) {
			char c = text[n - 1 - i];
			if (c != '0' && c != '1')
				die("%s line %d: <exact> \"%s\" is not a bit string", isa_file, at->line, text);
			if (c == '1')
				bset(&v, k);
			i++;
		}
	return v;
}

static const char *text_of(const X *x)
{
	for (size_t i = 0; i < x->nkid; i++)
		if (!x->kid[i]->tag)
			return x->kid[i]->text;
	return "";
}

/* trim a text node's surrounding blanks into a new string */
static char *trimmed(const char *s)
{
	while (*s == ' ' || *s == '\n' || *s == '\t' || *s == '\r')
		s++;
	size_t n = strlen(s);
	while (n && (s[n - 1] == ' ' || s[n - 1] == '\n' || s[n - 1] == '\t' || s[n - 1] == '\r'))
		n--;
	char *r = malloc(n + 1);
	memcpy(r, s, n);
	r[n] = 0;
	return r;
}

static const char *const k_exact_attrs[] = {"bit", NULL};
static const char *const k_mod_attrs[] = {"name", "bit", "kind", "display", "label", NULL};
static const char *const k_imm_attrs[] = {"name", "bit", "kind", "shift", "label", NULL};
static const char *const k_operand_attrs[] = {"kind", "bit", "label", "name", NULL};

static void write_enum(FILE *o, const X *e)
{
	static const char *const ka[] = {"kind", "name", NULL};
	static const char *const kv[] = {"value", "default", "label", "display", NULL};
	check_attrs(e, isa_file, ka);
	fprintf(o, "(defagx-enum ");
	lisp_string(o, attr(e, "kind"));
	fputc(' ', o);
	lisp_string(o, attr(e, "name"));
	fprintf(o, "\n  (");
	int first = 1;
	for (size_t i = 0; i < e->nkid; i++) {
		const X *v = e->kid[i];
		if (!v->tag)
			continue;
		if (!is(v, "value"))
			die("%s line %d: <%s> in an <enum>", isa_file, v->line, v->tag);
		check_attrs(v, isa_file, kv);
		char *t = trimmed(text_of(v));
		fprintf(o, "%s(%s ", first ? "" : "\n   ", attr(v, "value"));
		lisp_string(o, t);
		if (attr(v, "default"))
			fprintf(o, " :default t");
		if (attr(v, "display")) {
			fprintf(o, " :display ");
			lisp_string(o, attr(v, "display"));
		}
		fputc(')', o);
		first = 0;
	}
	fprintf(o, "))\n\n");
}

/* one case of an encoding: the parts of X (an <encoding> or a <case>) */
typedef struct {
	B128 emask, evalue;
	Part imm;
	int has_imm;
	Part mods[8];
	int nmods;
	const char *pname[8];
	const char *pval[8];
	int nprops;
} Case;

static void read_case(const X *x, Case *c)
{
	memset(c, 0, sizeof *c);
	for (size_t i = 0; i < x->nkid; i++) {
		const X *k = x->kid[i];
		if (!k->tag || is(k, "case"))
			continue;
		if (is(k, "exact") || is(k, "zero")) {
			check_attrs(k, isa_file, k_exact_attrs);
			B128 m = bits_mask(parse_bits(attr(k, "bit"), k, isa_file), k, isa_file);
			if (bany(m, c->emask))
				die("%s line %d: an encoding's fixed bits twice", isa_file, k->line);
			B128 v = is(k, "exact") ? deposit(m, trimmed(text_of(k)), k) : (B128){{0, 0}};
			bor(&c->emask, m);
			bor(&c->evalue, v);
		} else if (is(k, "immediate")) {
			check_attrs(k, isa_file, k_imm_attrs);
			if (c->has_imm)
				die("%s line %d: two immediates in one case", isa_file, k->line);
			c->has_imm = 1;
			c->imm = (Part){'i', attr(k, "name"), attr(k, "kind") ? attr(k, "kind") : "int",
					attr(k, "shift") ? atoi(attr(k, "shift")) : 0, parse_bits(attr(k, "bit"), k, isa_file),
					0, k};
		} else if (is(k, "modifier")) {
			check_attrs(k, isa_file, k_mod_attrs);
			if (c->nmods == 8)
				die("%s line %d: too many modifiers", isa_file, k->line);
			c->mods[c->nmods++] = (Part){'m', attr(k, "name"), attr(k, "kind") ? attr(k, "kind") : "int", 0,
						     parse_bits(attr(k, "bit"), k, isa_file), 0, k};
		} else if (is(k, "property")) {
			static const char *const kp[] = {"name", NULL};
			check_attrs(k, isa_file, kp);
			if (c->nprops == 8)
				die("%s line %d: too many properties", isa_file, k->line);
			char *t = trimmed(text_of(k));
			c->pname[c->nprops] = attr(k, "name");
			c->pval[c->nprops] = *t ? t : "1"; /* isa.py: ch.text or '1' */
			c->nprops++;
		} else
			die("%s line %d: <%s> in an <encoding> or <case>", isa_file, k->line, k->tag);
	}
}

static void print_case(FILE *o, const Case *c)
{
	fprintf(o, "\n  (:exact (");
	print_b128(o, c->emask);
	fprintf(o, " . ");
	print_b128(o, c->evalue);
	fprintf(o, ")");
	if (c->has_imm) {
		fprintf(o, " :imm (");
		lisp_string(o, c->imm.name);
		fputc(' ', o);
		lisp_string(o, c->imm.kind);
		fprintf(o, " %d ", c->imm.shift);
		print_bits(o, c->imm.bits);
		fputc(')', o);
	}
	if (c->nmods) {
		fprintf(o, " :mods (");
		for (int i = 0; i < c->nmods; i++) {
			fprintf(o, "%s(", i ? " " : "");
			lisp_string(o, c->mods[i].name);
			fputc(' ', o);
			lisp_string(o, c->mods[i].kind);
			fputc(' ', o);
			print_bits(o, c->mods[i].bits);
			fputc(')', o);
		}
		fputc(')', o);
	}
	if (c->nprops) {
		fprintf(o, " :props (");
		for (int i = 0; i < c->nprops; i++) {
			fprintf(o, "%s(", i ? " " : "");
			lisp_string(o, c->pname[i]);
			fprintf(o, " %s)", c->pval[i]);
		}
		fputc(')', o);
	}
	fputc(')', o);
}

static int nencodings, ncases;

static void write_encoding(FILE *o, const X *e)
{
	static const char *const ka[] = {"name", NULL};
	check_attrs(e, isa_file, ka);
	Case base;
	read_case(e, &base);
	fprintf(o, "(defagx-encoding ");
	lisp_string(o, attr(e, "name"));
	int any = 0;
	for (size_t i = 0; i < e->nkid; i++) {
		const X *k = e->kid[i];
		if (!k->tag || !is(k, "case"))
			continue;
		if (k->nattr)
			die("%s line %d: a <case> with attributes", isa_file, k->line);
		Case c;
		read_case(k, &c);
		/* isa.py's union: the encoding's fixed bits joined, its modifiers first, its properties over the case's */
		if (bany(c.emask, base.emask))
			die("%s line %d: a case's fixed bits are the encoding's", isa_file, k->line);
		bor(&c.emask, base.emask);
		bor(&c.evalue, base.evalue);
		Case u = c;
		u.nmods = 0;
		for (int m = 0; m < base.nmods; m++)
			u.mods[u.nmods++] = base.mods[m];
		for (int m = 0; m < c.nmods; m++) {
			if (u.nmods == 8)
				die("%s line %d: too many modifiers", isa_file, k->line);
			u.mods[u.nmods++] = c.mods[m];
		}
		for (int p = 0; p < base.nprops; p++) {
			int found = 0;
			for (int q = 0; q < u.nprops; q++)
				if (!strcmp(u.pname[q], base.pname[p]))
					u.pval[q] = base.pval[p], found = 1;
			if (!found) {
				u.pname[u.nprops] = base.pname[p], u.pval[u.nprops] = base.pval[p];
				u.nprops++;
			}
		}
		if (base.has_imm && c.has_imm)
			die("%s line %d: an immediate in the case and in its encoding", isa_file, k->line);
		if (base.has_imm)
			u.imm = base.imm, u.has_imm = 1;
		print_case(o, &u);
		any = 1;
		ncases++;
	}
	if (!any) {
		print_case(o, &base);
		ncases++;
	}
	fprintf(o, ")\n\n");
	nencodings++;
}

static void add_define(const X *d)
{
	static const char *const ka[] = {"src", "dest", "modifier", "immediate", "kind", "bit", "display", NULL};
	check_attrs(d, isa_file, ka);
	if (ndefs == MAXDEF)
		die("%s line %d: too many <define>s", isa_file, d->line);
	Part p = {0};
	p.bits = parse_bits(attr(d, "bit"), d, isa_file);
	p.negative = has_negative(p.bits);
	p.x = d;
	const char *name;
	/* an operand <define>'s name is the element that uses it, not the operand's: "" */
	if ((name = attr(d, "src")))
		p.role = 's', p.kind = attr(d, "kind"), p.name = name;
	else if ((name = attr(d, "dest")))
		p.role = 'd', p.kind = attr(d, "kind"), p.name = name;
	else if ((name = attr(d, "modifier")))
		p.role = 'm', p.kind = attr(d, "kind") ? attr(d, "kind") : "int", p.name = name;
	else if ((name = attr(d, "immediate")))
		p.role = 'i', p.kind = attr(d, "kind") ? attr(d, "kind") : "int", p.name = name;
	else
		die("%s line %d: a <define> of nothing", isa_file, d->line);
	if ((p.role == 's' || p.role == 'd') && !p.kind)
		die("%s line %d: an operand <define> with no kind", isa_file, d->line);
	defs[ndefs].name = name, defs[ndefs].p = p, ndefs++;
}

static int ninsns, ngroups, nshared;

/* the substitution of an <exact> text: the <ins>'s attribute of that name, or the text itself */
static const char *substitute(const char *text, const X *ins)
{
	if (!ins)
		return text;
	const char *v = attr(ins, text);
	return v ? v : text;
}

static void write_insn(FILE *o, const X *body, const X *ins, const char *group)
{
	/* the lengths: "4/6" */
	const char *ls = attr(body, "length");
	if (!ls)
		die("%s line %d: an instruction with no length", isa_file, body->line);
	int lengths[4], nl = 0;
	for (const char *p = ls; *p;) {
		char *e;
		long v = strtol(p, &e, 10);
		if (e == p || nl == 4 || v <= 0 || v > 16)
			die("%s line %d: bad length \"%s\"", isa_file, body->line, ls);
		lengths[nl++] = (int)v;
		p = *e == '/' ? e + 1 : e;
	}
	int longest = lengths[nl - 1] * 8, shortest = lengths[0] * 8;
	const char *name = ins ? attr(ins, "name") : attr(body, "name");
	const char *display = ins && attr(ins, "display") ? attr(ins, "display") : (!ins ? attr(body, "display") : NULL);
	const char *label = ins && attr(ins, "label") ? attr(ins, "label") : (!ins ? attr(body, "label") : NULL);
	int alias = attr(body, "alias") && !strcmp(attr(body, "alias"), "true");
	B128 emask = {{0, 0}}, evalue = {{0, 0}}, used = {{0, 0}};
	Part parts[32];
	int np = 0, has_length = 0;
	for (size_t i = 0; i < body->nkid; i++) {
		const X *k = body->kid[i];
		if (!k->tag || is(k, "ins"))
			continue;
		Part p = {0};
		if (is(k, "exact") || is(k, "zero")) {
			check_attrs(k, isa_file, k_exact_attrs);
			Bits b = parse_bits(attr(k, "bit"), k, isa_file);
			B128 m = bits_mask(b, k, isa_file);
			if (bany(m, emask))
				die("%s line %d: %s: fixed bits given twice", isa_file, k->line, name);
			B128 v = is(k, "exact") ? deposit(m, substitute(trimmed(text_of(k)), ins), k) : (B128){{0, 0}};
			bor(&emask, m);
			bor(&evalue, v);
			continue;
		} else if (is(k, "immediate")) {
			check_attrs(k, isa_file, k_imm_attrs);
			p = (Part){'i', attr(k, "name"), attr(k, "kind") ? attr(k, "kind") : "int",
				   attr(k, "shift") ? atoi(attr(k, "shift")) : 0, parse_bits(attr(k, "bit"), k, isa_file), 0, k};
		} else if (is(k, "src") || is(k, "dest")) {
			check_attrs(k, isa_file, k_operand_attrs);
			p = (Part){is(k, "src") ? 's' : 'd', attr(k, "name") ? attr(k, "name") : "", attr(k, "kind"), 0,
				   parse_bits(attr(k, "bit"), k, isa_file), 0, k};
		} else if (is(k, "modifier")) {
			check_attrs(k, isa_file, k_mod_attrs);
			p = (Part){'m', attr(k, "name"), attr(k, "kind") ? attr(k, "kind") : "int", 0,
				   parse_bits(attr(k, "bit"), k, isa_file), 0, k};
		} else {
			const Part *d = find_def(k->tag);
			if (!d)
				die("%s line %d: <%s> is no element and no <define>", isa_file, k->line, k->tag);
			if (k->nattr)
				die("%s line %d: a <define>d <%s> with attributes", isa_file, k->line, k->tag);
			p = *d;
			/* isa.py specializes only the operands of defines */
			if (p.role == 's' || p.role == 'd')
				p.bits = specialize(p.bits, longest);
			else if (p.negative)
				die("%s line %d: a modifier or immediate <define> with negative bits", isa_file, k->line);
		}
		if (has_negative(p.bits))
			die("%s line %d: %s: negative bits outside a <define>", isa_file, k->line, name);
		if (p.role == 'm' && !strcmp(p.name, "length"))
			has_length = 1;
		if (np == 32)
			die("%s line %d: too many parts", isa_file, k->line);
		parts[np++] = p;
	}
	if (nl > 1 && !has_length) {
		const Part *d = find_def("length");
		if (!d)
			die("no <define> of the length modifier");
		parts[np++] = *d;
	}
	int length_bit = -1;
	B128 shared = {{0, 0}};
	for (int i = 0; i < np; i++) {
		B128 m = bits_mask(parts[i].bits, parts[i].x, isa_file);
		shared.w[0] |= m.w[0] & used.w[0], shared.w[1] |= m.w[1] & used.w[1];
		bor(&used, m);
		for (int k = 0; k < 128; k++)
			if (bget(&m, k) && k >= longest)
				die("%s line %d: %s: bit %d past its longest form (%d bits)", isa_file, parts[i].x->line, name,
				    k, longest);
		if (parts[i].role == 'm' && !strcmp(parts[i].name, "length"))
			length_bit = parts[i].bits.lo[0];
	}
	for (int k = longest; k < 128; k++)
		if (bget(&emask, k))
			die("%s line %d: %s: fixed bit %d past its longest form", isa_file, body->line, name, k);
	if (nl > 1 && length_bit >= shortest)
		die("%s line %d: %s: its length bit %d past its shortest form", isa_file, body->line, name, length_bit);

	fprintf(o, "(defagx-insn ");
	lisp_string(o, name);
	if (group) {
		fprintf(o, " :group ");
		lisp_string(o, group);
	}
	if (display) {
		fprintf(o, " :display ");
		lisp_string(o, display);
	}
	if (label) {
		fprintf(o, " :label ");
		lisp_string(o, label);
	}
	if (alias)
		fprintf(o, " :alias t");
	fprintf(o, "\n  :lengths (");
	for (int i = 0; i < nl; i++)
		fprintf(o, "%s%d", i ? " " : "", lengths[i]);
	fprintf(o, ") :length-bit %d :exact (", length_bit);
	print_b128(o, emask);
	fprintf(o, " . ");
	print_b128(o, evalue);
	fprintf(o, ")");
	if (shared.w[0] || shared.w[1]) {
		fprintf(o, " :shared ");
		print_b128(o, shared);
		nshared++;
	}
	static const struct {
		char role;
		const char *key;
	} groups[] = {{'d', "dests"}, {'s', "srcs"}, {'m', "mods"}, {'i', "imms"}};
	for (int g = 0; g < 4; g++) {
		int any = 0;
		for (int i = 0; i < np; i++) {
			const Part *p = &parts[i];
			if (p->role != groups[g].role)
				continue;
			fprintf(o, "%s", any ? "\n    " : "\n  :");
			if (!any)
				fprintf(o, "%s (", groups[g].key);
			fputc('(', o);
			if (p->role == 'd' || p->role == 's') {
				lisp_string(o, p->kind);
			} else {
				lisp_string(o, p->name);
				fputc(' ', o);
				lisp_string(o, p->kind);
				if (p->role == 'i')
					fprintf(o, " %d", p->shift);
			}
			fputc(' ', o);
			print_bits(o, p->bits);
			if ((p->role == 'd' || p->role == 's') && is(p->x, "src") && attr(p->x, "name")) {
				fprintf(o, " :name ");
				lisp_string(o, attr(p->x, "name"));
			}
			fputc(')', o);
			any = 1;
		}
		if (any)
			fputc(')', o);
	}
	fprintf(o, ")\n\n");
	ninsns++;
}

static void header(FILE *o, const char *file, const char *what, const char *src)
{
	fprintf(o, ";;;; %s - %s (generated by tools/agxgen, do not edit).\n", file, what);
	fprintf(o, ";;;; SPDX-License-Identifier: GPL-3.0-or-later\n;;;;\n");
	fprintf(o, ";;;; From the Mesa fork [MESAAGX] (docs/refs.md) at commit %s, %s.\n", commit, src);
	fprintf(o, ";;;; Its data (names, bit positions, values), not its code; the source file's own lines:\n");
}

static FILE *open_out(const char *name)
{
	char path[4096];
	snprintf(path, sizeof path, "%s/%s", outdir, name);
	FILE *o = fopen(path, "w");
	if (!o)
		die("cannot write %s", path);
	return o;
}

static void write_isa(const char *mesa)
{
	char path[4096];
	snprintf(path, sizeof path, "%s/%s", mesa, isa_file);
	size_t n;
	char *buf = read_file(path, &n);
	X *root = parse_xml(buf, n, "agxgen: AGX2.xml");
	if (!is(root, "isa"))
		die("%s: the document element is <%s>, not <isa>", isa_file, root->tag);
	FILE *o = open_out("isa.lisp");
	header(o, "isa.lisp", "the AGX shader ISA: operand encodings, enumerations, instructions", isa_file);
	fprintf(o, ";;;;   Copyright 2025 Valve Corporation\n;;;;   SPDX-License-Identifier: MIT\n\n");
	fprintf(o, "(in-package :isa.agx)\n\n");
	int nenums = 0;
	for (size_t i = 0; i < root->nkid; i++) {
		const X *c = root->kid[i];
		if (!c->tag)
			continue;
		if (is(c, "define"))
			add_define(c);
		else if (is(c, "encoding"))
			write_encoding(o, c);
		else if (is(c, "enum"))
			write_enum(o, c), nenums++;
		else if (is(c, "ins")) {
			/* Mesa's file spells one attribute "lavel" (mfsr): known, and not read */
			static const char *const ka[] = {"name", "length", "display", "label", "lavel", "alias", NULL};
			check_attrs(c, isa_file, ka);
			write_insn(o, c, NULL, NULL);
		} else if (is(c, "group")) {
			static const char *const ka[] = {"name", "length", "alias", "label", NULL};
			check_attrs(c, isa_file, ka);
			int any = 0;
			for (size_t k = 0; k < c->nkid; k++)
				if (c->kid[k]->tag && is(c->kid[k], "ins")) {
					write_insn(o, c, c->kid[k], attr(c, "name"));
					any = 1;
				}
			if (!any)
				die("%s line %d: no instructions in group %s", isa_file, c->line, attr(c, "name"));
			ngroups++;
		} else
			die("%s line %d: <%s> at the top of <isa>", isa_file, c->line, c->tag);
	}
	fprintf(o, ";;;; %d enumerations, %d encodings (%d cases), %d instructions (%d groups), %d with shared bits\n",
		nenums, nencodings, ncases, ninsns, ngroups, nshared);
	fclose(o);
	printf("agxgen: isa.lisp: %d enumerations, %d encodings (%d cases), %d instructions, %d groups, %d with shared "
	       "bits\n", nenums, nencodings, ncases, ninsns, ngroups, nshared);
}

/* ---- cmdbuf.xml ------------------------------------------------------------------------------------------ */

static const char *cmd_file = "src/asahi/genxml/cmdbuf.xml";

typedef struct {
	const char *name;
	const X *x;
} Enum;
static Enum cenums[128];
static int ncenums;

static long enum_value(const char *type, const char *value, const X *at)
{
	for (int i = 0; i < ncenums; i++)
		if (!strcmp(cenums[i].name, type)) {
			for (size_t k = 0; k < cenums[i].x->nkid; k++) {
				const X *v = cenums[i].x->kid[k];
				if (v->tag && !strcasecmp(attr(v, "name"), value))
					return strtol(attr(v, "value"), NULL, 0);
			}
			die("%s line %d: the enum %s has no value %s", cmd_file, at->line, type, value);
		}
	return -1;
}

static void write_cmds(const char *mesa)
{
	char path[4096];
	snprintf(path, sizeof path, "%s/%s", mesa, cmd_file);
	size_t n;
	char *buf = read_file(path, &n);
	X *root = parse_xml(buf, n, "agxgen: cmdbuf.xml");
	if (!is(root, "genxml"))
		die("%s: the document element is <%s>, not <genxml>", cmd_file, root->tag);
	FILE *o = open_out("cmds.lisp");
	header(o, "cmds.lisp", "the AGX command structures: control stream words, USC words, descriptors", cmd_file);
	fprintf(o, ";;;;   Copyright 2021-2025 Alyssa Rosenzweig\n;;;;   Copyright 2023-2025 Valve Corporation\n"
		   ";;;;   SPDX-License-Identifier: MIT\n\n");
	fprintf(o, "(in-package :isa.agx)\n\n");
	int nstructs = 0, nfields = 0;
	for (size_t i = 0; i < root->nkid; i++) {
		const X *c = root->kid[i];
		if (!c->tag)
			continue;
		if (is(c, "enum")) {
			static const char *const ka[] = {"name", NULL};
			static const char *const kv[] = {"name", "value", NULL};
			check_attrs(c, cmd_file, ka);
			if (ncenums == 128)
				die("too many enums");
			cenums[ncenums].name = attr(c, "name"), cenums[ncenums].x = c, ncenums++;
			fprintf(o, "(defagx-cenum ");
			lisp_string(o, attr(c, "name"));
			fprintf(o, "\n  (");
			int first = 1;
			for (size_t k = 0; k < c->nkid; k++) {
				const X *v = c->kid[k];
				if (!v->tag)
					continue;
				if (!is(v, "value"))
					die("%s line %d: <%s> in an <enum>", cmd_file, v->line, v->tag);
				check_attrs(v, cmd_file, kv);
				fprintf(o, "%s(", first ? "" : "\n   ");
				lisp_string(o, attr(v, "name"));
				fprintf(o, " %ld)", strtol(attr(v, "value"), NULL, 0));
				first = 0;
			}
			fprintf(o, "))\n\n");
		} else if (is(c, "struct")) {
			static const char *const ka[] = {"name", "size", "align", NULL};
			static const char *const kf[] = {"name", "size", "start", "type", "modifier", "exact", NULL};
			check_attrs(c, cmd_file, ka);
			fprintf(o, "(defagx-struct ");
			lisp_string(o, attr(c, "name"));
			fprintf(o, " :size %s", attr(c, "size") ? attr(c, "size") : "nil");
			if (attr(c, "align"))
				fprintf(o, " :align %s", attr(c, "align"));
			fprintf(o, "\n  (");
			int first = 1;
			for (size_t k = 0; k < c->nkid; k++) {
				const X *f = c->kid[k];
				if (!f->tag)
					continue;
				if (!is(f, "field"))
					die("%s line %d: <%s> in a <struct>", cmd_file, f->line, f->tag);
				check_attrs(f, cmd_file, kf);
				const char *st = attr(f, "start");
				long start = strchr(st, ':') ? strtol(st, NULL, 10) * 32 + strtol(strchr(st, ':') + 1, NULL, 10)
							     : strtol(st, NULL, 10);
				long size = strtol(attr(f, "size"), NULL, 10);
				const char *type = attr(f, "type");
				if (!strcmp(type, "bool") && size != 1)
					die("%s line %d: a bool of %ld bits", cmd_file, f->line, size);
				if (attr(c, "size") && start + size > 8 * strtol(attr(c, "size"), NULL, 10))
					die("%s line %d: a field past its struct's %s bytes", cmd_file, f->line, attr(c, "size"));
				fprintf(o, "%s(", first ? "" : "\n   ");
				lisp_string(o, attr(f, "name"));
				fprintf(o, " %ld %ld ", start, size);
				lisp_string(o, type);
				const char *m = attr(f, "modifier");
				if (m) {
					char mod[32];
					long arg = 0;
					if (!strcmp(m, "log2"))
						fprintf(o, " :modifier (:log2)");
					else if (sscanf(m, "%31[a-z](%ld)", mod, &arg) == 2 &&
						 (!strcmp(mod, "shr") || !strcmp(mod, "groups") || !strcmp(mod, "minus") ||
						  !strcmp(mod, "align")))
						fprintf(o, " :modifier (:%s %ld)", mod, arg);
					else
						die("%s line %d: an unknown modifier %s", cmd_file, f->line, m);
				}
				const char *ex = attr(f, "exact");
				if (ex) {
					long v;
					if (!strcmp(ex, "true"))
						v = 1;
					else if (!strcmp(ex, "false"))
						v = 0;
					else if ((v = enum_value(type, ex, f)) < 0) {
						char *e;
						v = strtol(ex, &e, 0);
						if (*e)
							die("%s line %d: an exact value %s of no number", cmd_file, f->line, ex);
					}
					fprintf(o, " :exact %ld", v);
				}
				fputc(')', o);
				first = 0;
				nfields++;
			}
			fprintf(o, "))\n\n");
			nstructs++;
		} else
			die("%s line %d: <%s> at the top of <genxml>", cmd_file, c->line, c->tag);
	}
	fprintf(o, ";;;; %d enumerations, %d structs, %d fields\n", ncenums, nstructs, nfields);
	fclose(o);
	printf("agxgen: cmds.lisp: %d enumerations, %d structs, %d fields\n", ncenums, nstructs, nfields);
}

int main(int argc, char **argv)
{
	const char *mesa = NULL;
	for (int a = 1; a < argc; a++) {
		if (!strcmp(argv[a], "--mesa") && a + 1 < argc)
			mesa = argv[++a];
		else if (!strcmp(argv[a], "--commit") && a + 1 < argc)
			commit = argv[++a];
		else if (!strcmp(argv[a], "-o") && a + 1 < argc)
			outdir = argv[++a];
		else
			die("unknown argument %s (usage: agxgen --mesa DIR --commit HASH -o OUTDIR)", argv[a]);
	}
	if (!mesa || !commit || !outdir)
		die("usage: agxgen --mesa DIR --commit HASH -o OUTDIR");
	write_isa(mesa);
	write_cmds(mesa);
	return 0;
}
