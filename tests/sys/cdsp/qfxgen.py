#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""qfxgen.py - qfx.s: HVX's extended qfloat (V79), its extension bits and FP8, on edge and random elements.

    qfxgen.py gen HVX.LISP ABORTS > qfx.s
    qfxgen.py ref HVX.LISP QEMU LLVM-MC LD OUTDIR     (makes OUTDIR/qfx.out and OUTDIR/qfxabort.lisp)

The extended format of src/isa/hexagon/qfloat.lisp: from V79 every qf element has extension bits
beside it in its vector register (4 a qf32 element, 2 a qf16 one). Each case loads its operands V0-V2
and three vectors of bits, gives V0-V2 those bits (vsetqfext, then vmerge), runs one instruction and
prints its output vector (V6, or V7:6 for a pair) word by word in hex, then after a "/" the extension
bits of each word as one hex digit (vgetqfext, summed by vrmpy). A vector no qfloat instruction wrote
shows "a" there (QEMU's V_EXTENDED_BYTEVAL). The cases: every pair of a type's edge values (for qf32
and qf16 with their bits, and the infinity and NaN patterns) and seeded random pairs; FP8 (V79's f8
instructions); vgetqfext, vsetqfext, vmerge of the bits; vcvt to f8 with USR.FPSAT clear and set.

llvm-mc 23 does not know most V79 instructions: the case's instruction is its encoding (gen/hvx.lisp's,
QEMU's tables) as a one-word packet. QEMU 11.2.0-rc1's qcs6490-cdsp runs it with -cpu v79. Should QEMU
abort on an element pair, `ref` finds the pairs (as qfgen.py does) and records them in ABORTS
(qfxabort.lisp) for the description to refuse; the program is then made without them.
"""
import os
import random
import re
import subprocess
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qfgen  # noqa: E402  (the hf and sf edge values, vec, the abort file's format)

# name: (output operands, Vu type, Vv type (None: none; "rt...": Rt32 of that type), output words, extra)
# output: "d" V6, "dd" V7:6, "xx" V7:6 accumulated (from V9:8), "x" V6 accumulated (from V8)
INSNS = [
    ("V6_vadd_hf", "d", "hf", "hf"), ("V6_vadd_qf16", "d", "qf16", "qf16"),
    ("V6_vadd_qf16_mix", "d", "qf16", "hf"), ("V6_vadd_qf32", "d", "qf32", "qf32"),
    ("V6_vadd_qf32_mix", "d", "qf32", "sf"), ("V6_vadd_sf", "d", "sf", "sf"),
    ("V6_vsub_hf", "d", "hf", "hf"), ("V6_vsub_hf_mix", "d", "hf", "qf16"),
    ("V6_vsub_qf16", "d", "qf16", "qf16"), ("V6_vsub_qf16_mix", "d", "qf16", "hf"),
    ("V6_vsub_qf32", "d", "qf32", "qf32"), ("V6_vsub_qf32_mix", "d", "qf32", "sf"),
    ("V6_vsub_sf", "d", "sf", "sf"), ("V6_vsub_sf_mix", "d", "sf", "qf32"),
    ("V6_vmpy_qf16", "d", "qf16", "qf16"), ("V6_vmpy_qf16_hf", "d", "hf", "hf"),
    ("V6_vmpy_qf16_mix_hf", "d", "qf16", "hf"), ("V6_vmpy_qf32", "d", "qf32", "qf32"),
    ("V6_vmpy_qf32_sf", "d", "sf", "sf"), ("V6_vmpy_qf32_hf", "dd", "hf", "hf"),
    ("V6_vmpy_qf32_mix_hf", "dd", "qf16", "hf"), ("V6_vmpy_qf32_qf16", "dd", "qf16", "qf16"),
    ("V6_vmpy_rt_hf", "d", "hf", "rthf"), ("V6_vmpy_rt_qf16", "d", "qf16", "rthf"),
    ("V6_vmpy_rt_sf", "d", "sf", "rtsf"),
    ("V6_vabs_qf16_hf", "d", "hf", None), ("V6_vabs_qf16_qf16", "d", "qf16", None),
    ("V6_vabs_qf32_qf32", "d", "qf32", None), ("V6_vabs_qf32_sf", "d", "sf", None),
    ("V6_vneg_qf16_hf", "d", "hf", None), ("V6_vneg_qf16_qf16", "d", "qf16", None),
    ("V6_vneg_qf32_qf32", "d", "qf32", None), ("V6_vneg_qf32_sf", "d", "sf", None),
    ("V6_vconv_hf_qf16", "d", "qf16", None), ("V6_vconv_hf_qf32", "d", "qf32", None),
    ("V6_vconv_qf16_hf", "d", "hf", None), ("V6_vconv_qf16_qf16", "d", "qf16", None),
    ("V6_vconv_qf32_qf32", "d", "qf32", None), ("V6_vconv_qf32_sf", "d", "sf", None),
    ("V6_vconv_sf_qf32", "d", "qf32", None),
    ("V6_vilog2_hf", "d", "hf", None), ("V6_vilog2_qf16", "d", "qf16", None),
    ("V6_vilog2_qf32", "d", "qf32", None), ("V6_vilog2_sf", "d", "sf", None),
    ("V6_vmax_sf", "d", "sf", "sf"), ("V6_vmin_hf", "d", "hf", "hf"),
    # the extension bits
    ("V6_get_qfext", "d", "qf32", "rtw"), ("V6_get_qfext_oracc", "x", "qf32", "rtw"),
    ("V6_set_qfext", "d", "ub", "rtw"), ("V6_vmerge_qf", "d", "qf32", "w"),
    # FP8
    ("V6_vabs_f8", "d", "f8", None), ("V6_vfneg_f8", "d", "f8", None),
    ("V6_vfmin_f8", "d", "f8", "f8"), ("V6_vfmax_f8", "d", "f8", "f8"),
    ("V6_vadd_hf_f8", "dd", "f8", "f8"), ("V6_vsub_hf_f8", "dd", "f8", "f8"),
    ("V6_vmpy_hf_f8", "dd", "f8", "f8"), ("V6_vmpy_hf_f8_acc", "xx", "f8", "f8"),
    ("V6_vcvt_hf_f8", "dd", "f8", None), ("V6_vcvt_f8_hf", "d", "hf8", "hf8"),
    ("V6_vcvt_f8_hf sat", "d", "hf8", "hf8"),
]
BITS = {"hf": 16, "hf8": 16, "qf16": 16, "sf": 32, "qf32": 32, "w": 32, "ub": 8, "f8": 8}
EXTB = {"qf16": 2, "qf32": 4}

SENT32 = [0x7FFFFF7FD, 0x8000007F0, 0x7FFFFF7FC, 0x8000007F1, 0x7FFFFF7F8, 0x7FFFFF7F9, 0x8000007F5, 0x8000007F4]
SENT16 = [(0x7FFF, 3), (0x801F, 0), (0x7FFF, 2), (0x801F, 1)]
QW32 = [(s << 8) | e for s in (0x000000, 0xFFFFFF, 0x7FFFFF, 0x800000, 0x400000, 0x000001, 0x555555, 0xAAAAAA)
        for e in (0x00, 0x7F, 0x80, 0xFF)]
QW16 = [((s << 5) | e) & 0xFFFF for s in (0x000, 0x7FF, 0x3FF, 0x400, 0x001, 0x2AA) for e in (0x00, 0x0F, 0x1F)]
F8 = [0x00, 0x01, 0x07, 0x08, 0x0F, 0x38, 0x40, 0x77, 0x7E, 0x7F, 0x80, 0x81, 0x87, 0x88, 0xC0, 0xFF]
HF8 = [0x0000, 0x8000, 0x0001, 0x1000, 0x1400, 0x1500, 0x1800, 0x1A00, 0x2000, 0x2E00, 0x3C00, 0xBC00, 0x3C80,
       0x3CC0, 0x5700, 0x5780, 0x5B80, 0x5BC0, 0x5BFF, 0x5C00, 0xDC00, 0x7BFF, 0x7C00, 0xFC00, 0x7E00, 0xFE00]


def edges(ty, pair):
    """a type's edge elements (value, bits): every one for a single operand, fewer for a pair's"""
    if ty == "hf":
        return [(x, 0) for x in qfgen.HF + qfgen.HF_NAN]
    if ty == "sf":
        return [(x, 0) for x in qfgen.SF + qfgen.SF_NAN]
    if ty == "hf8":
        return [(x, 0) for x in HF8]
    if ty == "f8":
        return [(x, 0) for x in (F8 if pair else range(256))]
    if ty == "qf32":
        sent = [(p >> 4, p & 15) for p in SENT32]
        if pair:
            return [(w, (7 * k) % 16) for k, w in enumerate(QW32[::2])] + sent
        return [(w, e) for w in QW32 for e in range(16)] + sent
    if ty == "qf16":
        if pair:
            return [(w, k % 4) for k, w in enumerate(QW16)] + SENT16
        return [(w, e) for w in QW16 for e in range(4)] + SENT16
    if ty in ("w", "ub", "rtw"):
        return []
    raise ValueError(ty)


def rand(rng, ty):
    """a random element (value, bits): any bits; hf8 an hf near FP8's range"""
    b = BITS.get(ty, 32)
    if ty == "hf8":
        return ((rng.getrandbits(1) << 15) | ((5 + rng.randrange(19)) << 10) | rng.getrandbits(10), 0)
    return (rng.getrandbits(b), rng.getrandbits(EXTB.get(ty, 4)))


def lanes(ty):
    return 1024 // BITS[ty]


def benign(ty):
    return {"hf": (0x3C00, 0), "hf8": (0x3C00, 0), "sf": (0x3F800000, 0), "qf16": (0x4010, 2),
            "qf32": (0x40000080, 0), "f8": (0x40, 0), "w": (0, 0), "ub": (0, 0)}[ty]


def pairs_of(name, ut, vt, aborts):
    """the element pairs of instruction NAME's cases, its aborting pairs left out"""
    rng = random.Random("qfx " + name)
    bad = aborts.get(name.split()[0], set())
    if vt is None or vt.startswith("rt"):
        nr = 8 * lanes(ut) if vt == "rtw" else 128
        ps = [(a, (0, 0)) for a in edges(ut, False)] + [(rand(rng, ut), (0, 0)) for _ in range(nr)]
    else:
        ps = [(a, b) for a in edges(ut, True) for b in edges(vt, True)]
        ps += [(rand(rng, ut), rand(rng, vt)) for _ in range(256)]
    return [p for p in ps if (p[0][0], p[0][1], p[1][0], p[1][1]) not in bad]


def cases(aborts):
    """[(label, name, out, ut, vt, pairs, rt, acc)]: a case per vector of pairs"""
    out = []
    for name, o, ut, vt in INSNS:
        ps = pairs_of(name, ut, vt, aborts)
        n = lanes(ut) * (2 if name == "V6_vconv_hf_qf32" else 1)
        rng = random.Random("qfx rt " + name)
        for k in range(0, len(ps), n):
            rt = 0
            if vt in ("rthf", "rtsf"):
                ev = edges("hf" if vt == "rthf" else "sf", True)
                if vt == "rthf":
                    rt = ev[k // n % len(ev)][0] | (ev[(k // n + 7) % len(ev)][0] << 16)
                else:
                    rt = ev[k // n % len(ev)][0]
            elif vt == "rtw":
                rt = (0xFFFFFFFF, 0x08040201, 0x01020408, 0x80402010)[k // n % 4] if k // n < 4 else rng.getrandbits(32)
            acc = [rng.getrandbits(32) for _ in range(64)]
            out.append(("%s %d" % (name, k // n), name.split()[0], o, ut, vt, ps[k:k + n], rt, acc))
    return out


def encodings(path):
    """gen/hvx.lisp's encodings: name -> the encoding string"""
    enc = {}
    for m in re.finditer(r'\(defhexinsn (V6_\S+) "([^"]+)"', open(path).read()):
        enc[m.group(1)] = m.group(2)
    return enc


def encode(enc, fields):
    """the instruction word of ENC with FIELDS (letter -> value), alone in its packet (parse bits 11)"""
    toks = enc.split()
    width = sum(int(t.split(":")[1]) if ":" in t else len(t) for t in toks)
    assert width == 32, enc
    w = 0
    pos = 32
    for t in toks:
        if ":" in t:
            f, n = t.split(":")
            n = int(n)
            pos -= n
            w |= (fields[f] & ((1 << n) - 1)) << pos
        else:
            for c in t:
                pos -= 1
                if c == "1":
                    w |= 1 << pos
    return w | (3 << 14)


def operand_fields(name, o, vt):
    """the instruction's register fields: Vu V1 (Vuu V1:0), Vv V2, Rt R2, Vd V6 (Vdd V7:6)"""
    f = {"u": 0 if name == "V6_vconv_hf_qf32" else 1, "v": 2, "t": 2, "d": 6, "x": 6}
    return f


HEAD = """// qfx.s - GENERATED by tests/sys/cdsp/qfxgen.py (do not edit): HVX's extended qfloat (V79), its
// extension bits and FP8 on edge and random elements, each case's output and its bits printed
// (src/isa/hexagon/qfloat.lisp).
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
	{ v3 = vmem(r0+#3) }
	{ v4 = vmem(r0+#4) }
	{ v5 = vmem(r0+#5) }
	{ v8 = vmem(r0+#6) }
	{ v9 = vmem(r0+#7) }
	{ r1 = #-1 }
	{ v3.x = vsetqfext(v3, r1) }
	{ v4.x = vsetqfext(v4, r1) }
	{ v5.x = vsetqfext(v5, r1) }
	{ v0 = vmerge(v3.x, v0.w) }
	{ v1 = vmerge(v4.x, v1.w) }
	{ v2 = vmerge(v5.x, v2.w) }
	{ r2 = ##0x%(rt)08X }
%(pre)s	.word 0x%(word)08X	// %(name)s
%(post)s	{ r10 = ##name%(k)d; r11 = #%(nw)d }
	{ call out }
"""
TAIL = """	{ r0 = #4; r1 = ##done }
	{ trap0(#0) }
	{ r0 = #0x18; r2 = #0 }
	{ trap0(#0) }
1:	{ jump 1b }

// out: print the string at r10, then r11 words of V6 (and V7) in hex, " /", the extension bits of
// each of those words as a hex digit, a newline
out:
	{ r20 = ##vout; r22 = r31 }
	{ vmem(r20+#0) = v6 }
	{ vmem(r20+#1) = v7 }
	{ r1 = ##0x08040201 }
	{ v10 = vgetqfext(v6.x, r1) }
	{ v11 = vgetqfext(v7.x, r1) }
	{ r1 = ##0x01010101 }
	{ v12.uw = vrmpy(v10.ub, r1.ub) }
	{ v13.uw = vrmpy(v11.ub, r1.ub) }
	{ vmem(r20+#2) = v12 }
	{ vmem(r20+#3) = v13 }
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
	{ r14 = #32 }
	{ memb(r21++#1) = r14 }
	{ r14 = #47 }
	{ memb(r21++#1) = r14 }
	{ r14 = #32 }
	{ memb(r21++#1) = r14 }
	{ r20 = ##vout+256; r13 = r11 }
4:	{ r23 = memw(r20++#4) }
	{ r25 = and(r23, #15) }
	{ r26 = add(r25, #48); p2 = cmp.gtu(r25, #9) }
	{ if (p2) r26 = add(r25, #87) }
	{ memb(r21++#1) = r26 }
	{ r13 = add(r13, #-1) }
	{ p0 = cmp.eq(r13, #0) }
	{ if (!p0) jump 4b }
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
	.space 512
line:
	.space 800
done:
	.string "done\\n"
"""
SAT_ON = """	{ r1 = usr }
	{ r1 = setbit(r1, #24) }
	{ usr = r1 }
"""
SAT_OFF = """	{ r1 = usr }
	{ r1 = clrbit(r1, #24) }
	{ usr = r1 }
"""


def extvec(elems, ty):
    """the bytes vsetqfext (Rt -1) turns into ELEMS' bits: byte 4w+k is bit k of word w's 4"""
    nib = [0] * 32
    if ty == "qf32":
        for j, (_, e) in enumerate(elems):
            nib[j] = e & 15
    elif ty == "qf16":
        for j, (_, e) in enumerate(elems):
            nib[j // 2] |= (e & 3) << (2 * (j % 2))
    else:
        for j, (_, e) in enumerate(elems[:32]):
            nib[j] = e & 15
    by = [(nib[w] >> k) & 1 for w in range(32) for k in range(4)]
    return qfgen.vec(by, 8)


def program(cs, enc):
    out = [HEAD]
    for k, (label, name, o, ut, vt, ps, rt, acc) in enumerate(cs):
        f = operand_fields(name, o, vt)
        pre = post = ""
        if o == "xx":
            pre = "\t{ v7:6 = vcombine(v9, v8) }\n"
        elif o == "x":
            pre = "\t{ v6 = v8 }\n"
        if label.startswith("V6_vcvt_f8_hf sat"):
            pre += SAT_ON
            post = SAT_OFF
        nw = 64 if o in ("dd", "xx") else 32
        out.append(CASE % {"k": k, "rt": rt, "pre": pre, "post": post, "word": encode(enc[name], f),
                           "name": label, "nw": nw})
    out.append(TAIL)
    for k, (label, name, o, ut, vt, ps, rt, acc) in enumerate(cs):
        n = lanes(ut)
        us = [p[0] for p in ps]
        vs = [p[1] for p in ps]
        vty = vt if vt and not vt.startswith("rt") else ut
        if name == "V6_vconv_hf_qf32":
            v0, v1 = us[:n], us[n:]
            v0 += [benign(ut)] * (n - len(v0))
            v1 += [benign(ut)] * (n - len(v1))
            v2 = [(0, 0)] * n
        else:
            fill = n - len(us)
            v1 = us + [benign(ut)] * fill
            v2 = (vs + [benign(vt)] * fill) if vt and not vt.startswith("rt") else [(0, 0)] * n
            v0 = [(0, 0)] * n
        b = BITS[ut]
        vb = BITS[vty] if vt and not vt.startswith("rt") else b
        out.append("\t.p2align 7\ndata%d:\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n" % (
            k, qfgen.vec([x[0] for x in v0], b), qfgen.vec([x[0] for x in v1], b), qfgen.vec([x[0] for x in v2], vb),
            extvec(v0, ut), extvec(v1, ut), extvec(v2, vty), qfgen.vec(acc[:32], 32), qfgen.vec(acc[32:], 32)))
    out.append("\n".join('name%d:\n\t.string "%s"' % (k, c[0]) for k, c in enumerate(cs)) + "\n")
    out.append("// %d cases\n" % len(cs))
    return "".join(out)


def read_aborts(path):
    """qfxabort.lisp's entries: ("NAME" #xU #xUE #xV #xVE) -> {name: {(u, ue, v, ve)}}"""
    ab = {}
    try:
        for m in re.finditer(r'\("(\S+)" #x([0-9A-F]+) #x([0-9A-F]+) #x([0-9A-F]+) #x([0-9A-F]+)\)', open(path).read()):
            ab.setdefault(m.group(1), set()).add(tuple(int(m.group(i), 16) for i in range(2, 6)))
    except FileNotFoundError:
        pass
    return ab


def write_aborts(path, ab):
    with open(path, "w") as f:
        f.write(";;;; qfxabort.lisp - GENERATED by tests/sys/cdsp/qfxgen.py ref (do not edit): the element pairs\n"
                ";;;; (instruction, Vu's element and bits, Vv's element and bits) on which QEMU 11.2.0-rc1 aborts at\n"
                ";;;; V79 (an assert of its qfloat model, hvx_qfloat.c): src/isa/hexagon/qfloat.lisp refuses each one.\n"
                ";;;; SPDX-License-Identifier: GPL-3.0-or-later\n\n(in-package :isa.hexagon)\n\n(defparameter *qfx-aborts* '(\n")
        for name in sorted(ab):
            for t in sorted(ab[name]):
                f.write('  ("%s" #x%X #x%X #x%X #x%X)\n' % ((name,) + t))
        f.write("))\n")


def run(qemu, mc, ld, d, cs, enc):
    """the program of the cases CS under QEMU at V79: (its output, complete?)"""
    open(d + "/qfx.s", "w").write(program(cs, enc))
    subprocess.run([mc, "-triple=hexagon", "-mcpu=hexagonv79", "-mhvx", "-filetype=obj", "-o", d + "/qfx.o",
                    d + "/qfx.s"], check=True)
    subprocess.run([ld, "-m", "hexagonelf", "-N", "-Ttext=0x88900000", d + "/qfx.o", "-o", d + "/qfx.elf"], check=True)
    r = subprocess.run([qemu, "-M", "qcs6490-cdsp", "-cpu", "v79", "-display", "none", "-monitor", "none",
                        "-serial", "none", "-kernel", d + "/qfx.elf"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = r.stdout.decode("latin-1")
    return out, out.endswith("done\n")


def ref(path, qemu, mc, ld, d):
    enc = encodings(path)
    apath = d + "/qfxabort.lisp"
    ab = read_aborts(apath)
    while True:
        cs = cases(ab)
        out, ok = run(qemu, mc, ld, d, cs, enc)
        if ok:
            break
        k = len([l for l in out.split("\n") if l.startswith("V6_")])
        c = cs[k]
        sys.stderr.write("qfxgen: QEMU aborts in %s (%d pairs)\n" % (c[0], len(c[5])))
        found = []
        todo = [c[5]]
        while todo:
            part = todo.pop()
            _, ok = run(qemu, mc, ld, d, [c[:5] + (part,) + c[6:]], enc)
            if ok:
                continue
            if len(part) == 1:
                found.append(part[0])
            else:
                todo += [part[:len(part) // 2], part[len(part) // 2:]]
        if not found:
            sys.exit("qfxgen: %s aborts as a whole, no pair alone" % c[0])
        for p in found:
            t = (p[0][0], p[0][1], p[1][0], p[1][1])
            sys.stderr.write("qfxgen:   %s %s\n" % (c[1], " ".join("#x%X" % x for x in t)))
            ab.setdefault(c[1], set()).add(t)
        write_aborts(apath, ab)
    write_aborts(apath, ab)
    open(d + "/qfx.out", "w").write(out)
    sys.stderr.write("qfxgen: %d cases, %d aborting pairs\n" % (len(cs), sum(len(s) for s in ab.values())))


def main():
    if sys.argv[1] == "gen":
        sys.stdout.write(program(cases(read_aborts(sys.argv[3])), encodings(sys.argv[2])))
    else:
        ref(*sys.argv[2:7])


if __name__ == "__main__":
    main()
