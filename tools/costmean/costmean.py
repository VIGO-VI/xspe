#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""costmean: the generic GPU cost model of each API family, from the committed models.

    python3 -I tools/costmean/costmean.py SPIRV_COST_DIR [--check]

Reads the SPIR-V cost models under SPIRV_COST_DIR (src/isa/spirv/cost/<vendor>/<family>/<chip>.lisp,
costgen's output) and writes SPIRV_COST_DIR/generic/<name>.lisp for each family of FAMILIES below
(docs/build-models.md, "GPU"; docs/cost.md, "Generic models"). With --check it writes nothing and
exits 1 when a file differs from what it would write (the test cost_mean_regen).

The mean, per class, is the weighted geometric mean of the members' prices (cost and latency each
on their own). Why geometric: a price is a ratio, the issue cost of the class over that of an fadd
on the same card. For ratios r_i and weights w_i (sum 1), G(r) = prod r_i^w_i has
G(r / s) = G(r) / G(s), so the mean of the prices over fadd equals the mean of the cards' own
prices over the mean fadd: the result does not depend on the class the unit is taken from, which
the arithmetic mean does not have (A(1/r) != 1/A(r)). It is also the mean that minimises the
weighted sum of squared log errors, sum w_i (log m - log r_i)^2, the error a cost model's ranking
cares about (a factor of 2 too high is as wrong as a factor of 2 too low).

The weights: each microarchitecture family (the <family> directory) weighs 1, shared equally by its
chips, so two Pascal cards do not count twice. A class only some members price is the mean of
those that do (its source :gmean-N says how many); a class none prices is left out (unavailable,
as in the members). A price of 0 (an operation that is free on that card) has no logarithm: the
class is 0 when members of half the weight or more price it 0, else the mean of the others.
The folds and fusions are those every member has, as costgen's generic-gpu does.
"""
import math
import os
import re
import sys

# name -> (doc, members as <vendor>/<family>/<chip>); the order of the classes is the first member's
FAMILIES = {
    "vkdesk": ("a desktop GPU through Vulkan (XSPE_GPU_MODEL vk-1.3-desktop): the weighted geometric mean of "
               "the desktop and handheld-PC GPUs measured on the card",
               ["nvidia/pascal/gp108", "nvidia/pascal/gp107", "nvidia/ampere/ga104", "nvidia/ada/ad102",
                "amd/rdna2/navi22", "amd/rdna2/vangogh", "amd/gcn5/raven", "amd/gcn5/renoir"]),
    "vkmobile": ("a mobile GPU through Vulkan (XSPE_GPU_MODEL vk-1.3-mobile): the weighted geometric mean of "
                 "the mobile GPUs measured on the device",
                 ["arm/valhall/g715"]),
    "applegpu": ("an Apple GPU (XSPE_GPU_MODEL apple-m1): the weighted geometric mean of the Apple GPUs "
                 "measured on the device",
                 ["apple/apple10/m5"]),
}

ROW = re.compile(r"^\s*\(\(?(:[a-z0-9-]+) \(:x (\S+) (\S+) nil nil (:[a-z0-9-]+)\)\)+\s*(;.*)?$")
DOC = re.compile(r':doc "((?:[^"\\]|\\.)*)"')


def read_model(path):
    rows, order = {}, []
    text = open(path, encoding="utf-8").read()
    doc = DOC.search(text)
    folds = re.search(r":folds \((.*?)\)\s*\n", text, re.S)
    fuse = re.search(r":fuse \((.*?)\)\)\s*\n\s*:rows", text, re.S)
    for line in text.split(":rows", 1)[1].splitlines():
        m = ROW.match(line)
        if not m:
            continue
        cls, lat, cost = m.group(1), m.group(2), m.group(3)
        rows[cls] = (None if lat == "nil" else float(lat), None if cost == "nil" else float(cost))
        order.append(cls)
    strs = lambda m: re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1)) if m else []
    return {"doc": doc.group(1) if doc else "", "rows": rows, "order": order,
            "folds": strs(folds), "fuse": strs(fuse)}


def gmean(pairs):
    """pairs: (weight, value); the weighted geometric mean, with the zero rule of the header"""
    tot = sum(w for w, _ in pairs)
    zero = sum(w for w, v in pairs if v == 0)
    if zero * 2 >= tot:
        return 0.0
    nz = [(w, v) for w, v in pairs if v != 0]
    wn = sum(w for w, _ in nz)
    return math.exp(sum(w * math.log(v) for w, v in nz) / wn)


def num(x):
    """as costgen writes a number: at most 4 decimals, no trailing zeros"""
    s = "%.4f" % x
    s = s.rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


def lisp_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def generate(cost_dir, name, doc, members):
    models = {m: read_model(os.path.join(cost_dir, m + ".lisp")) for m in members}
    fam_n = {}
    for m in members:
        fam = m.rsplit("/", 1)[0]
        fam_n[fam] = fam_n.get(fam, 0) + 1
    weight = {m: 1.0 / fam_n[m.rsplit("/", 1)[0]] for m in members}
    order = []
    for m in members:
        for c in models[m]["order"]:
            if c not in order:
                order.append(c)
    folds = [f for f in models[members[0]]["folds"] if all(f in models[m]["folds"] for m in members)]
    fuse = [f for f in models[members[0]]["fuse"] if all(f in models[m]["fuse"] for m in members)]
    out = []
    out.append(";;;; %s.lisp - SPIR-V cost model %s, a generic GPU of its API family (generated, do not edit)." % (name, name))
    out.append(";;;; SPDX-License-Identifier: GPL-3.0-or-later")
    out.append(";;;;")
    out.append(";;;; Generated by tools/costmean/costmean.py from the committed models (weight each):")
    for m in members:
        out.append(";;;;   %-22s %s  %s" % (m, num(weight[m]), models[m]["doc"][:72]))
    out.append(";;;; Per class the weighted geometric mean of the members' cost and latency, each family")
    out.append(";;;; (directory) of weight 1 shared by its chips; the source :gmean-N says how many members")
    out.append(";;;; priced the class. Why this mean: tools/costmean/costmean.py, docs/cost.md (\"Generic models\").")
    out.append(";;;; Regenerate with python3 -I tools/costmean/costmean.py src/isa/spirv/cost (target cost_mean);")
    out.append(";;;; the test cost_mean_regen checks the committed files against a fresh run.")
    out.append(";;;;")
    out.append(";;;; The unit is ucas's: issue cost per warp instruction relative to an fadd. A row:")
    out.append(";;;; (class (:x latency cost nil nil source)).")
    out.append("")
    out.append("(in-package :isa.spirv)")
    out.append("")
    out.append("(defcostmodel %s :isa :spirv :role :gpu :unit :fadd" % name)
    out.append("  :doc %s" % lisp_str(doc))
    out.append("  :props (:gmean (%s)" % " ".join(lisp_str(m.rsplit("/", 1)[1]) for m in members))
    out.append("          :folds (%s)" % " ".join(lisp_str(f) for f in folds))
    out.append("          :fuse (%s))" % ("\n                 ".join(lisp_str(f) for f in fuse)))
    out.append("  :rows")
    rows = []
    for c in order:
        have = [m for m in members if c in models[m]["rows"] and models[m]["rows"][c][1] is not None]
        if not have:
            continue
        cost = gmean([(weight[m], models[m]["rows"][c][1]) for m in have])
        lats = [m for m in have if models[m]["rows"][c][0] is not None]
        lat = num(gmean([(weight[m], models[m]["rows"][c][0]) for m in lats])) if lats else "nil"
        rows.append("(%s (:x %s %s nil nil :gmean-%d))" % (c, lat, num(cost), len(have)))
    out.append("  (" + rows[0])
    for r in rows[1:]:
        out.append("   " + r)
    out.append("  ))")
    return "\n".join(out) + "\n"


def main(argv):
    if len(argv) < 2:
        sys.stderr.write(__doc__)
        return 2
    cost_dir = argv[1]
    check = "--check" in argv[2:]
    bad = 0
    for name, (doc, members) in FAMILIES.items():
        text = generate(cost_dir, name, doc, members)
        path = os.path.join(cost_dir, "generic", name + ".lisp")
        old = open(path, encoding="utf-8").read() if os.path.exists(path) else None
        if check:
            if old != text:
                sys.stderr.write("costmean: %s differs from a fresh run\n" % path)
                bad = 1
        elif old != text:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as f:
                f.write(text)
            print("costmean: wrote " + path)
    return bad


if __name__ == "__main__":
    sys.exit(main(sys.argv))
