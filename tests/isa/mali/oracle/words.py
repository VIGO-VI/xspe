# SPDX-License-Identifier: GPL-3.0-or-later
import re, sys, random
# the words to ask Mesa's disassembler: every state's exact bits, twice with random other bits, and random words
src = open(sys.argv[1]).read()
rng = random.Random(20261209)
out = []
for unit, width in (("fma", 23), ("add", 20)):
    tag = "*" if unit == "fma" else "+"
    exacts = []
    for m in re.finditer(r'\(defbi-ins "(.)[^"]*".*?:states \((.*?)\)\)\n', src, re.S):
        if m.group(1) != tag:
            continue
        for mm in re.finditer(r':mask #x([0-9A-F]+) :exact #x([0-9A-F]+)', m.group(2)):
            exacts.append((int(mm.group(1), 16), int(mm.group(2), 16)))
    full = (1 << width) - 1
    for mask, exact in exacts:
        out.append((unit, exact))
        for _ in range(2):
            out.append((unit, exact | (rng.getrandbits(width) & ~mask & full)))
    for _ in range(1500):
        out.append((unit, rng.getrandbits(width)))
for unit, w in out:
    print("%s %X" % (unit[0], w))
