#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""ipclist: Horizon's IPC interfaces and commands as xspe's Lisp declares them, collected without Lisp.

Usage: ipclist.py [--sizes] DIR...

Reads each .lisp file under each DIR (sorted) as s-expressions and collects the top-level forms
(src/sys/horizon/ipc/README.md, "Declarations"):

  (defipc-interface "Name" :services ("svc:" ...) :fallback "f")        and, in the generated table, :commands
  (defipc-alias "svc:" "Name")
  (defipc-type "Name" TYPE)
  (defipc-command "Interface" ID "Name" :args (...) :buffers (...) ... BODY...)

It prints them as JSON: {"interfaces": [{"name", "services", "fallback", "commands": [{"id", "name",
"prototype", "body"}]}], "types": {...}}, the interfaces in load order as far as the files' order gives it.
With --sizes it prints instead one line for each command, "INTERFACE<TAB>ID<TAB>NAME<TAB>IN<TAB>OUT", sorted:
the raw sizes of the request and the reply as iface.lisp lays them out (the test horizon_ipclist compares them
with the Lisp tables).
"""
import json
import os
import re
import sys


class Sym(str):
    """a symbol, upper case"""


def read_forms(text):
    """the top-level forms of TEXT: lists, strings, integers and symbols; ' ` , ,@ #' read as (quote x) etc."""
    pos = 0
    n = len(text)

    def skip():
        nonlocal pos
        while pos < n:
            c = text[pos]
            if c in " \t\r\n\f":
                pos += 1
            elif c == ";":
                while pos < n and text[pos] != "\n":
                    pos += 1
            elif text.startswith("#|", pos):
                depth = 0
                while pos < n:
                    if text.startswith("#|", pos):
                        depth += 1
                        pos += 2
                    elif text.startswith("|#", pos):
                        depth -= 1
                        pos += 2
                        if not depth:
                            break
                    else:
                        pos += 1
            else:
                return

    def atom(tok):
        if re.fullmatch(r"[+-]?\d+\.?", tok):
            return int(tok.rstrip("."))
        m = re.fullmatch(r"#([xXbBoO])([+-]?[0-9A-Fa-f]+)", tok)
        if m:
            return int(m.group(2), {"x": 16, "b": 2, "o": 8}[m.group(1).lower()])
        return Sym(tok.upper())

    def read():
        nonlocal pos
        skip()
        c = text[pos]
        if c == "(":
            pos += 1
            out = []
            while True:
                skip()
                if text[pos] == ")":
                    pos += 1
                    return out
                if text[pos] == "." and text[pos + 1] in " \t\n":
                    pos += 1
                    out.append(Sym("."))
                    continue
                out.append(read())
        if c == '"':
            pos += 1
            s = []
            while text[pos] != '"':
                if text[pos] == "\\":
                    pos += 1
                s.append(text[pos])
                pos += 1
            pos += 1
            return "".join(s)
        if c in "'`":
            pos += 1
            return [Sym("QUOTE"), read()]
        if c == ",":
            pos += 2 if text[pos + 1] == "@" else 1
            return [Sym("UNQUOTE"), read()]
        if text.startswith("#'", pos):
            pos += 2
            return [Sym("FUNCTION"), read()]
        if text.startswith("#\\", pos):
            pos += 3
            while pos < n and text[pos] not in " \t\r\n()":
                pos += 1
            return Sym("CHAR")
        if text.startswith("#(", pos):
            pos += 1
            return read()
        if text.startswith("#+", pos) or text.startswith("#-", pos):
            pos += 2
            read()
            return read()  # the feature's form is kept: a declaration never uses one
        start = pos
        while pos < n and text[pos] not in " \t\r\n()\"';":
            if text[pos] == "|":
                pos = text.index("|", pos + 1)
            pos += 1
        return atom(text[start:pos])

    forms = []
    while True:
        skip()
        if pos >= n:
            return forms
        forms.append(read())


def plist(items):
    """a keyword plist at the start of ITEMS -> (dict, the rest)"""
    d = {}
    i = 0
    while i + 1 < len(items) and isinstance(items[i], Sym) and items[i].startswith(":"):
        d[items[i][1:].lower()] = items[i + 1]
        i += 2
    return d, items[i:]


def to_json(x):
    if isinstance(x, list):
        return [to_json(y) for y in x]
    if isinstance(x, Sym):
        return x.lower()
    return x


# ---------------------------------------------------------------- sizes (iface.lisp's layout of the raw data)

BUILTIN = {"U8": (1, 1), "U16": (2, 2), "U32": (4, 4), "U64": (8, 8), "I8": (1, 1), "I16": (2, 2),
           "I32": (4, 4), "I64": (8, 8), "S8": (1, 1), "S16": (2, 2), "S32": (4, 4), "S64": (8, 8),
           "B8": (1, 1), "BOOL": (1, 1), "F32": (4, 4), "F64": (8, 8), "PID": (8, 8), "ARUID": (8, 8)}


def type_size(spec, types):
    """(size, align) of a declaration's type"""
    if isinstance(spec, str) and not isinstance(spec, Sym):
        return types[spec]
    if isinstance(spec, Sym):
        return BUILTIN[spec]
    head = spec[0]
    if head == "BYTES":
        return spec[1], spec[2] if len(spec) > 2 else 1
    if head == "ARRAY":
        s, a = type_size(spec[1], types)
        return s * spec[2], a
    if head == "STRUCT":
        off, al = 0, 1
        for f in spec[1:]:
            s, a = type_size(f[1], types)
            off = -(-off // a) * a + s
            al = max(al, a)
        return -(-off // al) * al, al
    raise ValueError("bad type %r" % (spec,))


def raw_size(items, types, unsorted):
    order = [type_size(it[1], types) for it in items]
    if not unsorted:
        order = sorted(order, key=lambda sa: sa[1])  # Python's sort is stable
    off = 0
    for s, a in order:
        off = -(-off // a) * a + s
    return off


def collect(dirs):
    ifaces, order, types, aliases = {}, [], {}, []
    pending = []
    for d in dirs:
        for root, _, files in sorted(os.walk(d)):
            for fn in sorted(files):
                if not fn.endswith(".lisp"):
                    continue
                for form in read_forms(open(os.path.join(root, fn), encoding="utf-8").read()):
                    if not isinstance(form, list) or not form or not isinstance(form[0], Sym):
                        continue
                    head = form[0]
                    if head == "DEFIPC-INTERFACE":
                        p, _ = plist(form[2:])
                        svcs = [s if isinstance(s, str) else s[0] for s in p.get("services", [])]
                        f = ifaces.setdefault(form[1], {"name": form[1], "services": [], "fallback": "stub_ok",
                                                        "commands": []})
                        f["services"] = svcs
                        f["fallback"] = p.get("fallback", "stub_ok")
                        if form[1] not in order:
                            order.append(form[1])
                        for c in p.get("commands", []):
                            cp, _ = plist(c[3:])
                            f["commands"].append({"id": c[0], "name": c[2], "generated": True,
                                                  "in": cp["in-size"], "out": cp["out-size"],
                                                  "prototype": to_json(cp.get("args", []))})
                    elif head == "DEFIPC-ALIAS":
                        aliases.append((form[1], form[2]))
                    elif head == "DEFIPC-TYPE":
                        types[form[1]] = type_size(form[2], types)
                    elif head == "DEFIPC-COMMAND":
                        pending.append(form)
    for form in pending:
        p, body = plist(form[4:])
        unsorted = bool(p.get("unsorted"))
        outs = raw_size(p.get("outs", []), types, unsorted)
        ifaces[form[1]]["commands"].append({
            "id": form[2], "name": form[3], "body": bool(body),
            "in": raw_size(p.get("args", []), types, unsorted), "out": -(-outs // 4) * 4,
            "prototype": {k: to_json(v) for k, v in p.items()}})
    for svc, name in aliases:
        ifaces[name]["services"].append(svc)
    return [ifaces[n] for n in order], types


def main():
    args = sys.argv[1:]
    sizes = bool(args) and args[0] == "--sizes"
    if sizes:
        args = args[1:]
    if not args:
        sys.exit(__doc__)
    ifaces, types = collect(args)
    if sizes:
        lines = sorted("%s\t%d\t%s\t%d\t%d" % (f["name"], c["id"], c["name"], c["in"], c["out"])
                       for f in ifaces for c in f["commands"])
        sys.stdout.write("".join(l + "\n" for l in lines))
    else:
        json.dump({"interfaces": ifaces, "types": {k: {"size": v[0], "align": v[1]} for k, v in types.items()}},
                  sys.stdout, indent=1)
        sys.stdout.write("\n")


if __name__ == "__main__":
    main()
