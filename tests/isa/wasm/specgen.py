#!/usr/bin/env python3
"""specgen.py - wasm-tools' spec vectors as one Lisp file the wasm_spec test loads.

Usage: specgen.py <name>.json <out>.lisp

The JSON is wasm-tools json-from-wast's (the W3C suite converted), the
modules it names are beside it. The output is:

  (in-package :isa.wasm)
  (defparameter *spec-modules* '((#x00 #x61 ...) ...))
  (defparameter *spec-commands* '((:module 0) (:assert-return 1 ((:i32 0)) ((:i32 97))) ...))

A module is its bytes; a command is one of

  (:module K)                        the module K is now the instance
  (:assert-return F ARGS EXPECTED)    call function index F, check the results
  (:assert-trap F ARGS)               call it, it must trap
  (:assert-invalid K)                module K must be rejected
  (:assert-malformed K)              module K must not parse

and every other command kind is counted, not run (the runner prints the
counts). Export names become function indices here, by reading each module's
export section, since the runner knows only indices.
"""

import json
import sys


def leb(buf, p):
    v = 0
    shift = 0
    while True:
        b = buf[p]
        p += 1
        v |= (b & 0x7F) << shift
        shift += 7
        if not b & 0x80:
            return v, p


def exports(buf):
    "the export field names of the function kind -> their indices"
    p = 8
    out = {}
    while p < len(buf):
        sid = buf[p]
        p += 1
        size, p = leb(buf, p)
        end = p + size
        if sid == 7:
            n, q = leb(buf, p)
            for _ in range(n):
                ln, q = leb(buf, q)
                name = buf[q:q + ln].decode("utf-8", "replace")
                q += ln
                kind = buf[q]
                q += 1
                idx, q = leb(buf, q)
                if kind == 0:
                    out[name] = idx
        p = end
    return out


def value(v):
    "one JSON value as a Lisp form, or None when the runner cannot carry it"
    t = v["type"]
    if t in ("externref", "funcref", "anyref", "eqref") and v.get("value") == "null":
        return "(:%s 0)" % t
    if t == "externref":
        return "(:externref %s)" % v["value"]
    if t in ("i32", "i64"):
        return "(:%s %s)" % (t, v["value"])
    if t in ("f32", "f64"):
        x = v["value"]
        if x in ("nan:canonical", "nan:arithmetic"):
            return "(:%s :%s)" % (t, x.split(":")[1])
        return "(:%s #x%s)" % (t, format(int(x), "08X" if t == "f32" else "016X"))
    if t == "v128":
        w = 0
        shift = 0
        for lane in v["value"]:
            lt = lane["type"]
            bits = 64 if lt in ("i64", "f64") else 32
            if lt in ("f32", "f64") and lane["value"] in ("nan:canonical", "nan:arithmetic"):
                return None
            w |= (int(lane["value"]) & ((1 << bits) - 1)) << shift
            shift += bits
        return "(:v128 #x%032X)" % w
    return None


def main():
    src, dst = sys.argv[1], sys.argv[2]
    d = json.load(open(src))
    base = src.rsplit("/", 1)[0] if "/" in src else "."
    modules = []
    index = {}
    commands = []
    skipped = {}
    current = None
    for c in d["commands"]:
        kind = c["type"]
        if kind == "module":
            b = open(base + "/" + c["filename"], "rb").read()
            index[c.get("name", c["filename"])] = len(modules)
            modules.append(b)
            current = len(modules) - 1
            commands.append("(:module %d)" % current)
        elif kind in ("assert_invalid", "assert_malformed"):
            fn = c.get("filename")
            if not fn:
                skipped[kind] = skipped.get(kind, 0) + 1
                continue
            b = open(base + "/" + fn, "rb").read()
            modules.append(b)
            commands.append("(:%s %d)" % ("assert-invalid" if kind == "assert_invalid" else "assert-malformed",
                                          len(modules) - 1))
        elif kind in ("assert_trap", "assert_unlinkable", "assert_uninstantiable") and c.get("filename") and "action" not in c:
            b = open(base + "/" + c["filename"], "rb").read()
            modules.append(b)
            commands.append("(:module-fails %d)" % (len(modules) - 1))
        elif kind in ("assert_return", "assert_trap", "action"):
            act = c.get("action", {})
            if act.get("type") != "invoke" or current is None:
                skipped[kind] = skipped.get(kind, 0) + 1
                continue
            target = current
            if act.get("module"):
                # the action names another instance: the store keeps them all,
                # so the command carries the module and the runner switches
                m = index.get(act["module"])
                if m is None:
                    skipped[kind] = skipped.get(kind, 0) + 1
                    continue
                target = m
            ex = exports(modules[target])
            f = ex.get(act["field"])
            args = [value(a) for a in act.get("args", [])]
            if f is None or None in args:
                skipped[kind] = skipped.get(kind, 0) + 1
                continue
            at = "" if target == current else "-at"
            where = "" if target == current else " %d" % target
            if kind == "assert_return":
                exp = [value(e) for e in c.get("expected", [])]
                if None in exp:
                    skipped[kind] = skipped.get(kind, 0) + 1
                    continue
                commands.append("(:assert-return%s%s %d (%s) (%s))" % (at, where, f, " ".join(args), " ".join(exp)))
            elif kind == "assert_trap":
                commands.append("(:assert-trap%s%s %d (%s))" % (at, where, f, " ".join(args)))
            elif kind == "action":
                commands.append("(:invoke%s%s %d (%s))" % (at, where, f, " ".join(args)))
            else:
                skipped[kind] = skipped.get(kind, 0) + 1
        elif kind == "register":
            nm = c.get("name", "")
            ref = c.get("as")
            if ref and index.get(ref) != current:
                skipped[kind] = skipped.get(kind, 0) + 1
                continue
            index[nm] = current
            commands.append("(:register (%s))" % " ".join(str(x) for x in nm.encode("utf-8")))
        else:
            skipped[kind] = skipped.get(kind, 0) + 1
    with open(dst, "w") as out:
        out.write(";;;; %s - the spec vectors of %s, generated by specgen.py.\n" % (dst.split("/")[-1], src.split("/")[-1]))
        out.write("(in-package :isa.wasm)\n\n")
        out.write("(defparameter *spec-modules*\n  (list\n")
        for b in modules:
            out.write("    (vector %s)\n" % " ".join("#x%02X" % x for x in b))
        out.write("    ))\n\n")
        out.write("(defparameter *spec-commands*\n  '(\n")
        for c in commands:
            out.write("    %s\n" % c)
        out.write("    ))\n\n")
        out.write("(defparameter *spec-skipped* '(%s))\n" % " ".join("(%s %d)" % (k, v) for k, v in sorted(skipped.items())))
    print("modules %d, commands %d, skipped %s" % (len(modules), len(commands), skipped))


if __name__ == "__main__":
    main()
