#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""encref.py - write encref.lisp: the bytes llvm-mc gives for Xtensa instructions.

Usage: encref.py LLVM-MC LLVM-OBJCOPY > encref.lisp

Each test form (a Lisp form of asm.lisp) is also an llvm-mc line: the name,
then the operands joined by ", ". The single forms go through
llvm-mc -show-encoding; the program (with labels: branches, calls, loops)
through llvm-mc --filetype=obj and llvm-objcopy -O binary. The
configuration is the de233 one's options as llvm-mc names them
(little-endian: llvm-mc has no big-endian Xtensa).
"""
import os, re, subprocess, sys, tempfile

ATTRS = ("+density,+windowed,+loop,+mul16,+mul32,+div32,+mac16,+sext,+nsa,+minmax,+clamps,+bool,"
         "+exception,+interrupt,+highpriinterrupts,+highpriinterrupts-level7,+s32c1i,+miscsr,+rvector")

SINGLE = """
add a3 a4 a5 | add a0 a15 a1 | addx2 a3 a4 a5 | addx4 a3 a4 a5 | addx8 a15 a14 a13
sub a3 a4 a5 | subx2 a3 a4 a5 | subx4 a3 a4 a5 | subx8 a3 a4 a5
and a3 a4 a5 | or a3 a4 a5 | xor a3 a4 a5 | neg a3 a5 | abs a3 a5
addi a3 a4 -128 | addi a3 a4 127 | addmi a3 a4 -32768 | addmi a3 a4 32512
movi a3 -2048 | movi a3 2047 | movi a15 0
add.n a3 a4 a5 | addi.n a3 a4 -1 | addi.n a3 a4 1 | addi.n a3 a4 15 | mov.n a3 a4
movi.n a3 -32 | movi.n a3 95 | movi.n a3 0 | movi.n a3 63 | movi.n a3 64
extui a3 a4 0 1 | extui a3 a4 4 8 | extui a3 a4 28 4 | extui a3 a4 16 16 | extui a3 a4 31 1
slli a3 a4 1 | slli a3 a4 15 | slli a3 a4 16 | slli a3 a4 31
srai a3 a4 0 | srai a3 a4 15 | srai a3 a4 16 | srai a3 a4 31
srli a3 a4 0 | srli a3 a4 15
src a3 a4 a5 | srl a3 a5 | sll a3 a4 | sra a3 a5
ssr a4 | ssl a4 | ssa8l a4 | ssai 0 | ssai 15 | ssai 16 | ssai 31
nsa a3 a4 | nsau a3 a4 | min a3 a4 a5 | max a3 a4 a5 | minu a3 a4 a5 | maxu a3 a4 a5
sext a3 a4 7 | sext a3 a4 22 | clamps a3 a4 7 | clamps a3 a4 22
moveqz a3 a4 a5 | movnez a3 a4 a5 | movltz a3 a4 a5 | movgez a3 a4 a5 | movf a3 a4 b5 | movt a3 a4 b15
mul16u a3 a4 a5 | mul16s a3 a4 a5 | mull a3 a4 a5
quou a3 a4 a5 | quos a3 a4 a5 | remu a3 a4 a5 | rems a3 a4 a5
andb b1 b2 b3 | andbc b1 b2 b3 | orb b1 b2 b3 | orbc b1 b2 b3 | xorb b1 b2 b3
any4 b1 b4 | all4 b1 b8 | any8 b1 b0 | all8 b1 b8
l8ui a3 a4 255 | l16ui a3 a4 510 | l16si a3 a4 2 | l32i a3 a4 1020 | l32i a3 a4 0
s8i a3 a4 1 | s16i a3 a4 510 | s32i a3 a4 1020
s32c1i a3 a4 12
l32i.n a3 a4 0 | l32i.n a3 a4 60 | s32i.n a3 a4 60
l32e a3 a4 -64 | l32e a3 a4 -4 | s32e a3 a4 -12
jx a5 | callx0 a5 | callx4 a5 | callx8 a5 | callx12 a5 | ret | retw | ret.n | retw.n
movsp a3 a4 | rotw -8 | rotw 7
isync | rsync | esync | dsync | excw | memw | extw | nop | nop.n
ill | ill.n | syscall | rfe | rfde | rfwo | rfwu | rfi 2 | rfi 7
rsil a3 5 | waiti 3
rsr.sar a3 | wsr.sar a3 | xsr.sar a3 | rsr.lbeg a3 | wsr.lend a3 | xsr.lcount a3 | rsr.br a3
rsr.scompare1 a3 | rsr.acclo a3 | wsr.acchi a3 | rsr.m0 a3 | xsr.m3 a3
rsr.windowbase a3 | wsr.windowstart a3 | rsr.epc1 a3 | rsr.epc7 a3 | rsr.depc a3 | wsr.eps2 a3
xsr.excsave1 a3 | rsr.excsave7 a3 | rsr.interrupt a3 | wsr.intset a3 | wsr.intclear a3
rsr.intenable a3 | xsr.ps a3 | rsr.vecbase a3 | rsr.exccause a3 | rsr.excvaddr a3
rsr.misc0 a3 | wsr.misc1 a3
umul.aa.ll a4 a5 | umul.aa.hh a4 a5 | mul.aa.hl a4 a5 | mula.aa.lh a4 a5 | muls.aa.hh a4 a5
mul.ad.ll a4 m2 | mul.ad.lh a4 m3 | mula.ad.hl a4 m2 | muls.ad.hh a4 m3
mul.da.ll m0 a5 | mul.da.hl m1 a5 | mula.da.lh m0 a5 | muls.da.hh m1 a5
mul.dd.ll m0 m2 | mul.dd.hl m1 m3 | mula.dd.lh m0 m3 | muls.dd.hh m1 m2
mula.da.ll.ldinc m1 a4 m0 a5 | mula.da.hh.lddec m3 a4 m1 a5
mula.dd.lh.ldinc m2 a4 m1 m2 | mula.dd.hh.lddec m2 a4 m1 m3
ldinc m3 a4 | lddec m0 a4
"""

# a program with labels: forms one a line, a label a line "name:"
PROG = """
top:
beq a3 a4 fwd
bne a3 a4 top
blt a3 a4 fwd
bltu a3 a4 fwd
bge a3 a4 fwd
bgeu a3 a4 fwd
bany a3 a4 fwd
bnone a3 a4 fwd
ball a3 a4 fwd
bnall a3 a4 fwd
bbc a3 a4 fwd
bbs a3 a4 fwd
bbci a3 0 fwd
bbci a3 31 fwd
bbsi a3 16 fwd
bbsi a3 15 fwd
beqi a3 -1 fwd
bnei a3 1 fwd
blti a3 256 fwd
bgei a3 12 fwd
beqi a3 10 fwd
bltui a3 32768 fwd
bgeui a3 65536 fwd
bltui a3 2 fwd
bgeui a3 256 fwd
beqz a3 fwd
bnez a3 top
bltz a3 fwd
bgez a3 fwd
beqz.n a3 fwd
bnez.n a3 fwd
bf b3 fwd
bt b4 top
loop a3 fwd
loopnez a3 fwd
loopgtz a3 fwd
nop
fwd:
j top
j far
call0 far
call4 far
call8 far
call12 far
entry a1 32
entry a1 32760
l32r a3 lit
far:
nop
"""


def llvm_line(form):
    w = form.split()
    return w[0] + ("\t" + ", ".join(w[1:]) if len(w) > 1 else "")


def run(args, text):
    return subprocess.run(args, input=text, capture_output=True, text=True, check=True).stdout


def main():
    mc, objcopy = sys.argv[1], sys.argv[2]
    forms = [f.strip() for line in SINGLE.strip().splitlines() for f in line.split("|") if f.strip()]
    out = run([mc, "--triple=xtensa", "-mattr=" + ATTRS, "-show-encoding"],
              "\n".join(llvm_line(f) for f in forms) + "\n")
    encs = re.findall(r"encoding: \[([^\]]*)\]", out)
    if len(encs) != len(forms):
        sys.exit("encref.py: %d forms, %d encodings" % (len(forms), len(encs)))
    version = run([mc, "--version"], "").splitlines()
    version = next((v.strip() for v in version if "version" in v), "?")
    # the program: a literal before it (L32R reads below the PC), aligned so its calls' targets are
    prog_lines = [l.strip() for l in PROG.strip().splitlines()]
    text = [".text", ".balign 4", "lit:", ".long 0x12345678"]
    for l in prog_lines:
        if l.endswith(":"):
            if l == "far:":
                text.append(".balign 4, 0")
            text.append(l)
        else:
            text.append(llvm_line(l))
    with tempfile.TemporaryDirectory(dir=os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache"))) as d:
        o, b = os.path.join(d, "p.o"), os.path.join(d, "p.bin")
        subprocess.run([mc, "--triple=xtensa", "-mattr=" + ATTRS, "--filetype=obj", "-o", o],
                       input="\n".join(text) + "\n", text=True, check=True)
        subprocess.run([objcopy, "-O", "binary", "--only-section=.text", o, b], check=True)
        pbytes = open(b, "rb").read()
    p = print
    p(";;;; encref.lisp - the bytes llvm-mc gives for Xtensa instructions (tests/isa/xtensa/enc.lisp).")
    p(";;;; SPDX-License-Identifier: GPL-3.0-or-later")
    p(";;;;")
    p(";;;; Generated by tests/isa/xtensa/encref.py from %s [LLVMMC-XT]," % version)
    p(";;;; -mattr=%s." % ATTRS)
    p(";;;; Do not edit: run the script again.")
    p("")
    p("(in-package :isa.xtensa)")
    p("")
    p("(defparameter *encref*")
    p("  '(")
    for f, e in zip(forms, encs):
        bs = " ".join("#x%02X" % int(x, 16) for x in e.split(","))
        p("    ((%s) %s)" % (f, bs))
    p("    ))")
    p("")
    p(";; the program from address 0: the literal LIT, then the forms")
    p("(defparameter *encprog*")
    p("  '(lit (.word #x12345678)")
    for l in prog_lines:
        if l.endswith(":"):
            if l == "far:":
                p("    (.align 4)")
            p("    %s" % l[:-1])
        else:
            p("    (%s)" % l)
    p("    ))")
    p("")
    p("(defparameter *encprog-bytes*")
    p("  '(%s))" % " ".join("#x%02X" % x for x in pbytes))


main()
