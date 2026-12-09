#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""qfgen.py - qf.s: HVX's qfloat instructions of V68-V73 on edge and random elements (src/isa/hexagon/qfloat.lisp).

    qfgen.py gen ABORTS > qf.s
    qfgen.py ref QEMU LLVM-MC LD OUTDIR      (makes OUTDIR/qf.out and OUTDIR/qfabort.lisp)

Each case is one instruction on V0-V2 loaded from its own data: the element pairs (Vu's
element j, Vv's element j) of a table, a vector's worth a case. The tables: every pair of a
type's edge values (zeros, subnormals, the least and largest normals, ones, infinities; for
qf32 and qf16 the extreme significands and exponents) and random pairs (seeded). The case
prints its name and its output vector (V6, or V7:6 for a pair), word by word in hex.

QEMU 11.2.0-rc1 aborts (an assert of its softfloat use, hvx_qfloat.c) on some element pairs:
a NaN operand of an add, a subtraction or a product is left out of the tables beforehand;
the others are found by `ref`, which runs the program under QEMU, and when it aborts in a
case bisects the case's pairs to the ones that abort, records them in ABORTS (qfabort.lisp,
the pairs the description must refuse: tests/isa/hexagon qfabort check) and makes the
program again without them, until QEMU runs it through. qf.out is then QEMU's output.
"""
import random
import re
import subprocess
import sys

# name: (syntax, u type, v type, output words) - v None: one operand (V1, or V1:0 for a pair)
INSNS = [
    ("V6_vadd_hf", "v6.qf16 = vadd(v1.hf, v2.hf)", "hf", "hf", 32),
    ("V6_vadd_qf16", "v6.qf16 = vadd(v1.qf16, v2.qf16)", "qf16", "qf16", 32),
    ("V6_vadd_qf16_mix", "v6.qf16 = vadd(v1.qf16, v2.hf)", "qf16", "hf", 32),
    ("V6_vadd_qf32", "v6.qf32 = vadd(v1.qf32, v2.qf32)", "qf32", "qf32", 32),
    ("V6_vadd_qf32_mix", "v6.qf32 = vadd(v1.qf32, v2.sf)", "qf32", "sf", 32),
    ("V6_vadd_sf", "v6.qf32 = vadd(v1.sf, v2.sf)", "sf", "sf", 32),
    ("V6_vsub_hf", "v6.qf16 = vsub(v1.hf, v2.hf)", "hf", "hf", 32),
    ("V6_vsub_qf16", "v6.qf16 = vsub(v1.qf16, v2.qf16)", "qf16", "qf16", 32),
    ("V6_vsub_qf16_mix", "v6.qf16 = vsub(v1.qf16, v2.hf)", "qf16", "hf", 32),
    ("V6_vsub_qf32", "v6.qf32 = vsub(v1.qf32, v2.qf32)", "qf32", "qf32", 32),
    ("V6_vsub_qf32_mix", "v6.qf32 = vsub(v1.qf32, v2.sf)", "qf32", "sf", 32),
    ("V6_vsub_sf", "v6.qf32 = vsub(v1.sf, v2.sf)", "sf", "sf", 32),
    ("V6_vmpy_qf16", "v6.qf16 = vmpy(v1.qf16, v2.qf16)", "qf16", "qf16", 32),
    ("V6_vmpy_qf16_hf", "v6.qf16 = vmpy(v1.hf, v2.hf)", "hf", "hf", 32),
    ("V6_vmpy_qf16_mix_hf", "v6.qf16 = vmpy(v1.qf16, v2.hf)", "qf16", "hf", 32),
    ("V6_vmpy_qf32", "v6.qf32 = vmpy(v1.qf32, v2.qf32)", "qf32", "qf32", 32),
    ("V6_vmpy_qf32_sf", "v6.qf32 = vmpy(v1.sf, v2.sf)", "sf", "sf", 32),
    ("V6_vmpy_qf32_hf", "v7:6.qf32 = vmpy(v1.hf, v2.hf)", "hf", "hf", 64),
    ("V6_vmpy_qf32_mix_hf", "v7:6.qf32 = vmpy(v1.qf16, v2.hf)", "qf16", "hf", 64),
    ("V6_vmpy_qf32_qf16", "v7:6.qf32 = vmpy(v1.qf16, v2.qf16)", "qf16", "qf16", 64),
    ("V6_vconv_sf_qf32", "v6.sf = v1.qf32", "qf32", None, 32),
    ("V6_vconv_hf_qf16", "v6.hf = v1.qf16", "qf16", None, 32),
    ("V6_vconv_hf_qf32", "v6.hf = v1:0.qf32", "qf32", None, 32),
    ("V6_vmax_sf", "v6.sf = vmax(v1.sf, v2.sf)", "sf", "sf", 32),
    ("V6_vmin_sf", "v6.sf = vmin(v1.sf, v2.sf)", "sf", "sf", 32),
    ("V6_vmax_hf", "v6.hf = vmax(v1.hf, v2.hf)", "hf", "hf", 32),
    ("V6_vmin_hf", "v6.hf = vmin(v1.hf, v2.hf)", "hf", "hf", 32),
]
BITS = {"hf": 16, "qf16": 16, "sf": 32, "qf32": 32}

HF = [0x0000, 0x8000, 0x0001, 0x8001, 0x0155, 0x03FF, 0x0400, 0x8400, 0x0401, 0x1400, 0x3555, 0x3BFF,
      0x3C00, 0xBC00, 0x3C01, 0x4000, 0xC000, 0x4248, 0x5640, 0x7BFE, 0x7BFF, 0xFBFF, 0x7C00, 0xFC00]
SF = [0x00000000, 0x80000000, 0x00000001, 0x80000001, 0x00155555, 0x007FFFFF, 0x00800000, 0x80800000,
      0x00800001, 0x0C000000, 0x3EAAAAAB, 0x3F7FFFFF, 0x3F800000, 0xBF800000, 0x3F800001, 0x40000000,
      0xC0000000, 0x40490FDB, 0x4B000001, 0x7F7FFFFE, 0x7F7FFFFF, 0xFF7FFFFF, 0x7F800000, 0xFF800000]
HF_NAN = [0x7E00, 0xFE00, 0x7C01, 0x7D55]
SF_NAN = [0x7FC00000, 0xFFC00000, 0x7F800001, 0x7FAAAAAA]
# qf32: significand (bits 31-8, signed) and exponent (7-0); qf16: significand (15-5) and exponent (4-0)
QF32 = [(s << 8) | e for s in (0x000000, 0xFFFFFF, 0x7FFFFF, 0x800000, 0x400000, 0xC00000, 0x000001, 0x555555)
        for e in (0x00, 0x01, 0x7F, 0x80, 0x81, 0xFE, 0xFF)]
QF16 = [((s << 5) | e) & 0xFFFF for s in (0x000, 0x7FF, 0x3FF, 0x400, 0x200, 0x600, 0x001, 0x2AA)
        for e in (0x00, 0x01, 0x0F, 0x10, 0x11, 0x1E, 0x1F)]
ARITH = ("vadd", "vsub", "vmpy")


def edges(ty, name):
    e = {"hf": HF, "sf": SF, "qf32": QF32, "qf16": QF16}[ty]
    if ty in ("hf", "sf") and not name[3:].startswith(ARITH):
        e = e + (HF_NAN if ty == "hf" else SF_NAN)
    return e


def rand(rng, ty):
    """a random element: any bits for qf; for hf and sf any non-NaN value (exponents spread)"""
    b = BITS[ty]
    while True:
        x = rng.getrandbits(b)
        if ty == "hf" and (x >> 10) & 0x1F == 0x1F and x & 0x3FF:
            continue
        if ty == "sf" and (x >> 23) & 0xFF == 0xFF and x & 0x7FFFFF:
            continue
        return x


def pairs_of(name, ut, vt, aborts):
    """the element pairs of instruction NAME's cases, its aborting pairs left out"""
    rng = random.Random(name)
    bad = aborts.get(name, set())
    if vt is None:
        ps = [(a, 0) for a in edges(ut, name)] + [(rand(rng, ut), 0) for _ in range(128)]
    else:
        ps = [(a, b) for a in edges(ut, name) for b in edges(vt, name)]
        ps += [(rand(rng, ut), rand(rng, vt)) for _ in range(256)]
    return [p for p in ps if p not in bad]


def lanes(ut):
    return 1024 // BITS[ut]


def benign(ty):
    return {"hf": 0x3C00, "sf": 0x3F800000, "qf16": 0x4010, "qf32": 0x40000080}[ty]


def vec(elems, bits):
    """128 bytes of elements as .word lines"""
    words = []
    per = 32 // bits
    for k in range(0, len(elems), per):
        w = 0
        for j in range(per):
            w |= elems[k + j] << (bits * j)
        words.append(w)
    return "\n".join("\t.word " + ", ".join("0x%08X" % w for w in words[k:k + 8]) for k in range(0, 32, 8))


def cases(aborts):
    """[(label, name, syntax, nwords, ut, vt, pairs)]: a case per vector of pairs"""
    out = []
    for name, syn, ut, vt, nw in INSNS:
        ps = pairs_of(name, ut, vt, aborts)
        n = lanes(ut) * (2 if name == "V6_vconv_hf_qf32" else 1)
        for k in range(0, len(ps), n):
            chunk = ps[k:k + n]
            out.append(("%s %d" % (name, k // n), name, syn, nw, ut, vt, chunk))
    return out


HEAD = """// qf.s - GENERATED by tests/sys/cdsp/qfgen.py (do not edit): HVX's qfloat instructions on edge and
// random elements, each case's output printed (src/isa/hexagon/qfloat.lisp).
// SPDX-License-Identifier: GPL-3.0-or-later
	.text
	.globl _start
_start:
	{ r0 = ##vec }
	{ evb = r0 }
	// SSR: Monitor, XE (HVX on), EX clear
	{ r0 = ##0x80000000 }
	{ ssr = r0 }
	{ isync }
"""
CASE = """	{ r0 = ##data%(k)d }
	{ v0 = vmem(r0+#0) }
	{ v1 = vmem(r0+#1) }
	{ v2 = vmem(r0+#2) }
	{ %(insn)s }
	{ r10 = ##name%(k)d; r11 = #%(nw)d }
	{ call out }
"""
TAIL = """	{ r0 = #4; r1 = ##done }
	{ trap0(#0) }
	{ r0 = #0x18; r2 = #0 }
	{ trap0(#0) }
1:	{ jump 1b }

// out: print the string at r10, then r11 words of V6 (and V7) in hex, a newline
out:
	{ r20 = ##vout; r22 = r31 }
	{ vmem(r20+#0) = v6 }
	{ vmem(r20+#1) = v7 }
	{ r0 = #4; r1 = r10 }
	{ trap0(#0) }
	{ r21 = ##line; r13 = r11 }
2:	{ r23 = memw(r20++#4); r14 = #32 }
	{ memb(r21++#1) = r14 }
	{ loop0(3f, #8) }
3:	{ r25 = extractu(r23, #4, #28); r23 = asl(r23, #4) }
	{ r26 = add(r25, #48); p2 = cmp.gtu(r25, #9) }
	{ if (p2) r26 = add(r25, #87) }
	{ memb(r21++#1) = r26 }:endloop0
	{ r13 = add(r13, #-1) }
	{ p0 = cmp.eq(r13, #0) }
	{ if (!p0) jump 2b }
	{ r14 = #10 }
	{ memb(r21++#1) = r14 }
	{ r14 = #0 }
	{ memb(r21+#0) = r14 }
	{ r0 = #4; r1 = ##line }
	{ trap0(#0) }
	{ r31 = r22 }
	{ jumpr r31 }

	.p2align 8
vec:
	{ jump vec }        // 0x00 reset
	{ jump vec }
	{ jump vec }        // 0x08 precise
	{ jump vec }
	{ jump vec }
	{ jump vec }
	{ jump vec }
	{ jump vec }
	{ rte }             // 0x20 trap0

	.data
	.p2align 7
vout:
	.space 256
line:
	.space 600
done:
	.string "done\\n"
"""


def program(cs):
    out = [HEAD]
    for k, c in enumerate(cs):
        out.append(CASE % {"k": k, "insn": c[2], "nw": c[3]})
    out.append(TAIL)
    for k, (label, name, syn, nw, ut, vt, ps) in enumerate(cs):
        bits = BITS[ut]
        n = lanes(ut)
        us = [p[0] for p in ps]
        vs = [p[1] for p in ps]
        if name == "V6_vconv_hf_qf32":
            # V1:0: V0 the first half of the pairs, V1 the second
            v0, v1 = us[:n], us[n:]
            v0 += [benign(ut)] * (n - len(v0))
            v1 += [benign(ut)] * (n - len(v1))
            v2 = [0] * n
        else:
            fill = n - len(us)
            v1 = us + [benign(ut)] * fill
            v2 = (vs + [benign(vt)] * fill) if vt else [0] * n
            v0 = [0] * n
        vb = BITS[vt] if vt else bits
        out.append("\t.p2align 7\ndata%d:\n%s\n%s\n%s\n" % (k, vec(v0, bits), vec(v1, bits), vec(v2, vb)))
    out.append("\n".join('name%d:\n\t.string "%s"' % (k, c[0]) for k, c in enumerate(cs)) + "\n")
    out.append("// %d cases\n" % len(cs))
    return "".join(out)


def read_aborts(path):
    """qfabort.lisp's entries: ("NAME" #xU #xV) -> {name: {(u, v)}}"""
    ab = {}
    try:
        for m in re.finditer(r'\("(\S+)" #x([0-9A-F]+) #x([0-9A-F]+)\)', open(path).read()):
            ab.setdefault(m.group(1), set()).add((int(m.group(2), 16), int(m.group(3), 16)))
    except FileNotFoundError:
        pass
    return ab


def write_aborts(path, ab):
    with open(path, "w") as f:
        f.write(";;;; qfabort.lisp - GENERATED by tests/sys/cdsp/qfgen.py ref (do not edit): the element pairs\n"
                ";;;; (instruction, Vu's element, Vv's element) on which QEMU 11.2.0-rc1 aborts (an assert of its\n"
                ";;;; qfloat model, hvx_qfloat.c): src/isa/hexagon/qfloat.lisp refuses each one.\n"
                ";;;; SPDX-License-Identifier: GPL-3.0-or-later\n\n(in-package :isa.hexagon)\n\n(defparameter *qf-aborts* '(\n")
        for name in sorted(ab):
            for u, v in sorted(ab[name]):
                f.write('  ("%s" #x%X #x%X)\n' % (name, u, v))
        f.write("))\n")


def run(qemu, mc, ld, d, cs):
    """the program of the cases CS under QEMU: (its output, complete?)"""
    open(d + "/qf.s", "w").write(program(cs))
    subprocess.run([mc, "-triple=hexagon", "-mcpu=hexagonv68", "-mhvx", "-filetype=obj", "-o", d + "/qf.o",
                    d + "/qf.s"], check=True, stderr=subprocess.DEVNULL)
    subprocess.run([ld, "-m", "hexagonelf", "-N", "-Ttext=0x88900000", d + "/qf.o", "-o", d + "/qf.elf"], check=True)
    r = subprocess.run([qemu, "-M", "qcs6490-cdsp", "-display", "none", "-monitor", "none", "-serial", "none",
                        "-kernel", d + "/qf.elf"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = r.stdout.decode("latin-1")
    return out, out.endswith("done\n")


def ref(qemu, mc, ld, d):
    path = d + "/qfabort.lisp"
    ab = read_aborts(path)
    while True:
        cs = cases(ab)
        out, ok = run(qemu, mc, ld, d, cs)
        if ok:
            break
        lines = [l for l in out.split("\n") if l.startswith("V6_")]
        k = len(lines)
        label, name, syn, nw, ut, vt, ps = cs[k]
        sys.stderr.write("qfgen: QEMU aborts in %s (%d pairs)\n" % (label, len(ps)))
        # bisect the case's pairs: each run holds the case alone, with a part of its pairs
        found = []
        todo = [ps]
        while todo:
            part = todo.pop()
            _, ok = run(qemu, mc, ld, d, [(label, name, syn, nw, ut, vt, part)])
            if ok:
                continue
            if len(part) == 1:
                found.append(part[0])
            else:
                todo += [part[:len(part) // 2], part[len(part) // 2:]]
        if not found:
            sys.exit("qfgen: %s aborts as a whole, no pair alone" % label)
        for p in found:
            sys.stderr.write("qfgen:   %s #x%X #x%X\n" % (name, p[0], p[1]))
            ab.setdefault(name, set()).add(p)
        write_aborts(path, ab)
    write_aborts(path, ab)
    open(d + "/qf.out", "w").write(out)
    sys.stderr.write("qfgen: %d cases, %d aborting pairs\n" % (len(cs), sum(len(s) for s in ab.values())))


def main():
    if sys.argv[1] == "gen":
        sys.stdout.write(program(cases(read_aborts(sys.argv[2]))))
    else:
        ref(*sys.argv[2:6])


if __name__ == "__main__":
    main()
