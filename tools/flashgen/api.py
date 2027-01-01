#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""write src/sys/flash/gen/api.lisp from the class declarations of a [RUFFLE] checkout

usage: tools/flashgen/api.py RUFFLE_DIR > src/sys/flash/gen/api.lisp

It reads names, types, attributes and constant values only (the interface of ActionScript 3), no code."""
import os
import re
import struct
import sys

SKIP = {'__ruffle__', 'avmplus.as', 'concurrent.as', 'flash.as', 'globals.as', 'Toplevel.as',
        'VectorDouble.as', 'VectorInt.as', 'VectorObject.as', 'VectorUint.as'}


def clean(t):
    """T without comments, and with each string literal as one word"""
    strs = []

    def one(m):
        if m[0][0] == '/':
            return ' '
        strs.append(m[0][1:-1])
        return '\x01%d\x01' % (len(strs) - 1)
    return re.sub(r'/\*.*?\*/|//[^\n]*|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', one, t, flags=re.S), strs


def body(t, i):
    """the text from the brace at I to its match, with nested blocks removed"""
    d, out, j = 0, [], i
    while j < len(t):
        c = t[j]
        if c == '{':
            d += 1
        elif c == '}':
            d -= 1
            if d == 0:
                return ''.join(out), t[i:j]
            if d == 1:
                out.append(';')
        elif d == 1:
            out.append(c)
        j += 1
    raise ValueError('unbalanced')


def value(v, ty, strs):
    """constant text V of type TY -> a Lisp literal, or None"""
    v = v.strip()
    m = re.fullmatch('\x01(\\d+)\x01', v)
    if m:
        return '"%s"' % strs[int(m[1])] if ty == 'String' and '\\' not in strs[int(m[1])] else None
    if v in ('true', 'false'):
        return '1' if v == 'true' else '0'
    v = {'Infinity': 'inf', '-Infinity': '-inf', 'NaN': 'nan', '1 / 0': 'inf', '-1 / 0': '-inf', '0 / 0': 'nan'}.get(v, v)
    try:
        n = int(v, 0) if re.fullmatch(r'-?(0x[0-9a-fA-F]+|\d+)', v) else float(v)
    except ValueError:
        return None
    if ty == 'Number':
        return '#x%016X' % struct.unpack('>Q', struct.pack('>d', float(n)))[0]
    return str(n) if isinstance(n, int) else None


def whole_number(v, seen):
    """the constant text V, or the number that it is as a sum of bits: 1 << 2, or COLOR | DEPTH"""
    named = {name: val for _, kind, _, name, val in seen if kind == 'const'}
    n = 0
    for part in v.split('|'):
        m = re.fullmatch(r'\s*(\d+)\s*<<\s*(\d+)\s*', part)
        w = named.get(part.strip())
        if m:
            n |= int(m[1]) << int(m[2])
        elif w and w.isdigit():
            n |= int(w)
        else:
            return v
    return str(n)


def members(flat, whole, strs):
    """(static kind type name value) of each public member, a get and a set joined"""
    out, seen = [], {}

    def add(st, kind, ty, name, val=None):
        ty = (ty or '*').strip()
        ty = 'Vector' if ty.startswith('Vector') else ty.split('.')[-1]
        k = (st, name)
        if k in seen:
            old = out[seen[k]]
            if {old[1], kind} == {'get', 'set'}:
                out[seen[k]] = (st, 'prop', old[2] if old[1] == 'get' else ty, name, None)
            return
        seen[k] = len(out)
        out.append((st, kind, ty, name, val))
    decl = re.compile(
        r'((?:(?:public|AS3|static|native|override|final|flash_proxy|private|protected|internal|ruffle|__ruffle__)\s+)+)'
        r'(?:function\s+(get\s+|set\s+)?(\w+)\s*\(([^)]*)\)\s*(?::\s*([\w.<>*]+))?'
        r'|(var|const)\s+(\w+)\s*(?::\s*([\w.<>*]+))?\s*(?:=\s*([^;\n]+))?)')
    for m in decl.finditer(flat):
        attr = m[1].split()
        if not ({'public', 'AS3'} & set(attr)):
            continue
        st = 'static' in attr
        if m[6]:
            kind = 'const' if m[6] == 'const' and st else 'var'
            v = value(whole_number(m[9], out), m[8], strs) if kind == 'const' and m[9] else None
            add(st, kind if v is not None else 'var', m[8], m[7], v)
        elif m[2]:
            acc = m[2].strip()
            ty = m[5] if acc == 'get' else (m[4].split(':')[1].split('=')[0] if ':' in m[4] else '*')
            add(st, acc, ty, m[3])
        else:
            add(st, 'fn', m[5], m[3])
    for m in re.finditer(r'prototype\.(\w+)\s*=\s*(?:function|\w+)', whole):
        add(False, 'fn', '*', m[1])
    return out


def classes(root):
    """package -> [(name, superclass, attributes, members)]"""
    by = {}
    for d, dirs, files in os.walk(root):
        dirs[:] = sorted(x for x in dirs if x not in SKIP)
        for f in sorted(files):
            if not f.endswith('.as') or f in SKIP:
                continue
            t, strs = clean(open(os.path.join(d, f), encoding='utf-8').read())
            name = f[:-3]
            m = re.search(r'((?:\w+\s+)*)(class|interface)\s+%s\b\s*(?:extends\s+([\w.]+))?([^{]*)' % re.escape(name), t)
            if not m:
                continue
            pk = re.search(r'package\s+([\w.]*)', t)[1]
            flat, whole = body(t, m.end())
            if name == 'Vector':        # the methods are those of its instances' own class
                t, strs = clean(open(os.path.join(d, 'VectorObject.as'), encoding='utf-8').read())
                flat, whole = body(t, t.index('{', t.index('class Vector$object')))
            if m[2] == 'interface':
                flat = re.sub(r'(?m)(^|;)\s*function', r'\1 public function', flat)
            attrs = [a for a in ('interface', 'dynamic', 'final') if a in m[1].split() or a == m[2]]
            impl = re.search(r'implements\s+([\w.,\s]+)', m[4])
            if impl:
                attrs += ['(:is %s)' % ' '.join('"%s"' % x.strip().split('.')[-1] for x in impl[1].split(','))]
            mem = [x for x in members(flat, whole, strs) if x[3] != name]
            by.setdefault('__AS3__.vec' if name == 'Vector' else pk, []).append(
                (name, m[3].split('.')[-1] if m[3] else None, attrs, mem))
    return by


def main():
    by = classes(os.path.join(sys.argv[1], 'core/src/avm2/globals'))
    out = [';;;; api.lisp - the builtin classes of the Flash API and their members (tools/flashgen/api.py).',
           ';;;; SPDX-License-Identifier: GPL-3.0-or-later', ';;;;',
           ';;;; Names, types and constant values as [RUFFLE] declares them. Do not edit: run the generator.',
           '', '(in-package :sys.flash)', '', '(define-builtin-classes']
    for pk in sorted(by):
        out.append('  ("%s"' % pk)
        for name, sup, attrs, mem in sorted(by[pk]):
            groups = {}
            for st, kind, ty, n, v in mem:
                groups.setdefault((st, kind, ty), []).extend(['"%s"' % n] + ([v] if kind == 'const' else []))
            line = '   ("%s" %s (%s)' % (name, '"%s"' % sup if sup else 'nil', ' '.join(a if a[0] == '(' else ':' + a for a in attrs))
            for (st, kind, ty), names in groups.items():
                for w in ['(:%s%s "%s"' % ('static-' if st else '', kind, ty)] + names + [')']:
                    if w != ')' and len(line) + len(w) > 104:
                        out.append(line)
                        line = '    '
                    line += w if w == ')' else ' ' + w
            out.append(line + ')')
        out[-1] += ')'
    out[-1] += ')'
    print('\n'.join(out))


main()
