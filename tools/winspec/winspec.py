#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""winspec: the Windows DLLs' exports as stubs, one Lisp file a DLL (src/sys/win32/dll, cmake/win32.cmake).

  tools/winspec/winspec.py --wine DIR --out DIR [--check]

Facts only, no code is taken (Wine is LGPL-2.1-or-later; docs/refs.md [WINESRC]): each dlls/<dir>/<dir>.spec
of a Wine tree gives a DLL's exports, their ordinals, calling conventions, argument kinds and forwards
(winebuild's spec format, tools/winebuild/winebuild.man.in). The 16-bit modules (*.dll16, *.drv16, *.exe16,
*.vxd) are left out, and every entry the x86-64 build of the DLL does not export (-arch, -i386, the 16-bit
argument kinds). A directory with no suffix is <dir>.dll; a suffix that is not a PE module's (windows.media)
is part of the name.

A file is patched, never overwritten: its header (the comment, the package, the defwin32-dll form) and its
stub section (after the line STUBS) are made again; everything between them is kept as it is: the forms
written by hand (a function with a body, a prototype made exact, helpers, resources). A function a form of
the kept part names gets no stub. A form of the stub section that is no longer a stub (a body, or more than
one line) is moved to the end of the kept part. A run on the same tree changes nothing; --check says which
files a run would change and exits 1 if any."""

import argparse
import os
import re
import sys

SKIP_SUFFIX = {'dll16', 'drv16', 'exe16', 'vxd', 'mod16'}
PE_SUFFIX = {'dll', 'drv', 'sys', 'cpl', 'ocx', 'acm', 'ds', 'ax', 'exe', 'tlb', 'tsp', 'msstyles', 'efi'}
CONV = {'stdcall', 'cdecl', 'varargs', 'thiscall', 'fastcall'}
# winebuild's argument kinds -> (the argument's name stem, the hook type) on x86-64: long is pointer-sized,
# int128 goes by its address (the Windows x64 convention)
KIND = {'word': ('word', ':u16'), 's_word': ('sword', ':i16'), 'long': ('long', ':i64'),
        'int64': ('int64-', ':i64'), 'int128': ('int128-', ':addr'), 'float': ('float', ':f32'),
        'double': ('double', ':f64'), 'ptr': ('ptr', ':addr'), 'str': ('str', ':addr'),
        'wstr': ('wstr', ':addr')}
KIND16 = {'segptr', 'segstr'}
STUBS = ';;; STUBS'


def module_name(d):
    """the DLL's file name for the directory D"""
    if '.' in d:
        suffix = d.rsplit('.', 1)[1]
        if suffix in PE_SUFFIX:
            return d
    return d + '.dll'


def lisp_name(module):
    return (module[:-4] if module.lower().endswith('.dll') else module) + '.lisp'


def canonical_path(module):
    """where the DLL manager says the DLL is: System32, a driver in System32\\drivers"""
    sub = 'System32\\drivers\\' if module.lower().endswith('.sys') else 'System32\\'
    return 'C:\\Windows\\' + sub + module


def lstr(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def arch_ok(flags):
    """the entry is exported by the x86-64 build"""
    for f in flags:
        if f == '-i386':
            return False
        if f.startswith('-arch='):
            ok = None
            for a in f[6:].split(','):
                neg = a.startswith('!')
                a = a.lstrip('!')
                hit = a in ('x86_64', 'win64')
                if neg:
                    if hit:
                        return False
                    ok = True if ok is None else ok
                elif hit:
                    ok = True
                else:
                    ok = bool(ok)
            if not ok:
                return False
    return True


def number(tok):
    t = tok.strip()
    neg = t.startswith('-')
    t = t.lstrip('-')
    v = int(t, 16) if t.lower().startswith('0x') else int(t)
    return ('-' if neg else '') + ('#x%X' % v if tok.strip().lstrip('-').lower().startswith('0x') else str(v))


def spec_lines(path):
    text = open(path, encoding='utf-8', errors='replace').read()
    text = text.replace('\\\n', ' ')
    for line in text.split('\n'):
        line = re.sub(r'(^|\s)#.*$', '', line).strip()
        if line:
            yield line


def parse_spec(path):
    """-> ([entry], [note]); an entry (kind, name, plist-text)"""
    out, notes, seen = [], [], set()
    for line in spec_lines(path):
        tok = line.split()
        if tok[0] == 'apiset':
            # apiset NAME = [TARGET ...]
            m = re.match(r'apiset\s+(\S+)\s*=\s*(.*)$', line)
            if not m:
                notes.append('unread: ' + line)
                continue
            hosts = [h for h in m.group(2).split() if not h.startswith('-')]
            plist = ':hosts (' + ' '.join(lstr(h) for h in hosts) + ')'
            out.append(('apiset', m.group(1), plist))
            continue
        if not (tok[0] == '@' or tok[0].isdigit()) or len(tok) < 3:
            notes.append('unread: ' + line)
            continue
        ordinal = None if tok[0] == '@' else int(tok[0])
        kind = tok[1]
        i = 2
        flags = []
        while i < len(tok) and tok[i].startswith('-') and tok[i] != '-':
            flags.append(tok[i])
            i += 1
        rest = ' '.join(tok[i:])
        if kind == 'pascal' or '-ret16' in flags or not arch_ok(flags):
            continue
        keys = []
        if ordinal is not None:
            keys.append(':ordinal %d' % ordinal)
        if '-noname' in flags:
            keys.append(':noname t')
        if '-private' in flags:
            keys.append(':private t')
        if kind in CONV:
            m = re.match(r'([^\s(]+)\s*\(([^)]*)\)\s*(\S*)', rest)
            if not m:
                notes.append('unread: ' + line)
                continue
            name, args, target = m.group(1), m.group(2).split(), m.group(3)
            if any(a in KIND16 for a in args):
                continue
            if any(a not in KIND for a in args):
                notes.append('unknown kind: ' + line)
                continue
            formal = ' '.join('(%s%d %s)' % (KIND[a][0], n + 1, KIND[a][1]) for n, a in enumerate(args))
            keys.append(':ret :u64 :args (%s)' % formal)
            if kind == 'varargs':
                keys.append(':variadic 1')
            if '.' in target and not target.startswith('.'):
                keys.append(':forward ' + lstr(target))
            head = {'varargs': 'cdecl'}.get(kind, kind)
        elif kind == 'stub':
            name = tok[i] if i < len(tok) else None
            head = 'stub'
        elif kind == 'extern':
            name = tok[i] if i < len(tok) else None
            target = tok[i + 1] if i + 1 < len(tok) else ''
            if '.' in target and not target.startswith('.'):
                keys.append(':forward ' + lstr(target))
            head = 'extern'
        elif kind == 'variable':
            m = re.match(r'([^\s(]+)\s*\(([^)]*)\)', rest)
            if not m:
                notes.append('unread: ' + line)
                continue
            name = m.group(1)
            keys.append(':values (%s)' % ' '.join(number(v) for v in m.group(2).split()))
            head = 'variable'
        elif kind == 'equate':
            name = tok[i]
            keys.append(':value ' + number(tok[i + 1]))
            head = 'equate'
        else:
            notes.append('unknown type: ' + line)
            continue
        if name == '@' and ordinal is not None:
            # an export by ordinal only, with no name: "#ORDINAL", as the Orbis HLE names a function known
            # by its NID only
            name = '#%d' % ordinal
            if ':noname t' not in keys:
                keys.append(':noname t')
        if name is None or name == '@':
            notes.append('no name: ' + line)
            continue
        if name in seen:
            notes.append('again, left out: ' + name)
            continue
        seen.add(name)
        out.append((head, name, ' '.join(keys)))
    return out, notes


# --- the Lisp file: its top-level forms, read far enough to tell a stub from a form written by hand

def forms(text):
    """-> [(start, end)] of the top-level forms of TEXT"""
    res, i, n, depth, start = [], 0, len(text), 0, None
    while i < n:
        c = text[i]
        if c == ';':
            while i < n and text[i] != '\n':
                i += 1
            continue
        if c == '#' and text.startswith('#|', i):
            j = text.find('|#', i + 2)
            i = n if j < 0 else j + 2
            continue
        if c == '#' and text.startswith('#\\', i):
            i += 3
            while i < n and not text[i].isspace() and text[i] not in '()':
                i += 1
            continue
        if c == '"':
            i += 1
            while i < n and text[i] != '"':
                i += 2 if text[i] == '\\' else 1
            i += 1
            continue
        if c == '(':
            if depth == 0:
                start = i
            depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0:
                res.append((start, i + 1))
        i += 1
    return res


def elements(form):
    """the top-level elements of FORM's list, as text"""
    res, i, n = [], 1, len(form) - 1
    while i < n:
        c = form[i]
        if c.isspace():
            i += 1
            continue
        j = i
        if c == '"':
            j += 1
            while j < n and form[j] != '"':
                j += 2 if form[j] == '\\' else 1
            j += 1
        elif c == '(':
            d = 0
            while j < n:
                if form[j] == '"':
                    j += 1
                    while j < n and form[j] != '"':
                        j += 2 if form[j] == '\\' else 1
                elif form[j] == '(':
                    d += 1
                elif form[j] == ')':
                    d -= 1
                    if d == 0:
                        j += 1
                        break
                j += 1
        else:
            while j < n and not form[j].isspace() and form[j] not in '()':
                j += 1
        res.append(form[i:j])
        i = j
    return res


DEF = re.compile(r'\(defwin32-([a-z0-9]+)\s+"((?:[^"\\]|\\.)*)"')


def is_stub(form):
    """a one-line defwin32 form with no body: its elements after the name are keys and their values"""
    if '\n' in form or not DEF.match(form):
        return False
    el = elements(form)
    if el[0] == 'defwin32-dll':
        return False
    rest = el[2:]
    return len(rest) % 2 == 0 and all(rest[k].startswith(':') for k in range(0, len(rest), 2))


def unstring(s):
    return re.sub(r'\\(.)', r'\1', s)


def defined_names(text):
    return {(m.group(1) == 'apiset', unstring(m.group(2))) for m in DEF.finditer(text)
            if m.group(1) != 'dll'}


def render(module, spec_rel, commit, kept, entries):
    head = [
        ';;;; %s - %s, a virtual DLL: its exports, the stubs made from Wine\'s spec (tools/winspec).'
        % (lisp_name(module), module),
        ';;;; SPDX-License-Identifier: GPL-3.0-or-later',
        ';;;;',
        ';;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line',
        ';;;; STUBS are made again from Wine %s %s ([WINESRC]: names, ordinals, argument' % (commit, spec_rel),
        ';;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved',
        ';;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).',
        '',
        '(in-package :sys.win32)',
        '',
        '(defwin32-dll %s :path %s)' % (lstr(module), lstr(canonical_path(module))),
    ]
    body = kept.strip('\n')
    have = defined_names(body)
    stubs = ['(defwin32-%s %s%s)' % (h, lstr(n), (' ' + p) if p else '') for h, n, p in entries
             if (h == 'apiset', n) not in have]
    out = '\n'.join(head) + '\n'
    if body:
        out += '\n' + body + '\n'
    out += '\n' + STUBS + ' (tools/winspec): %d. A stub says its name at its first call and returns 0.\n' % len(stubs)
    out += ''.join(s + '\n' for s in stubs)
    return out


def split_file(text):
    """-> the kept part of an existing file: after its defwin32-dll form, the stub section's non-stubs added"""
    k = text.find('\n' + STUBS)
    upper, lower = (text, '') if k < 0 else (text[:k + 1], text[k + 1:])
    m = re.search(r'^\(defwin32-dll [^\n]*\)\n', upper, re.M)
    kept = upper[m.end():] if m else ''
    moved = [lower[a:b] for a, b in forms(lower) if not is_stub(lower[a:b])]
    if moved:
        kept = kept.rstrip('\n') + '\n\n' + '\n\n'.join(moved) + '\n'
    return kept


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--wine', required=True, help='a Wine tree (its dlls/)')
    ap.add_argument('--out', required=True, help='src/sys/win32/dll')
    ap.add_argument('--check', action='store_true', help='change nothing; exit 1 if a run would change a file')
    a = ap.parse_args()
    head_file = os.path.join(a.wine, '.git', 'HEAD')
    commit = 'tree'
    try:
        import subprocess
        commit = subprocess.run(['git', '-C', a.wine, 'rev-parse', '--short=9', 'HEAD'], capture_output=True,
                                text=True, check=True).stdout.strip()
    except Exception:
        pass
    dlls = os.path.join(a.wine, 'dlls')
    names, changed, total, notes_all = [], [], 0, []
    for d in sorted(os.listdir(dlls)):
        spec = os.path.join(dlls, d, d + '.spec')
        if not os.path.isfile(spec) or ('.' in d and d.rsplit('.', 1)[1] in SKIP_SUFFIX):
            continue
        module = module_name(d)
        fn = lisp_name(module)
        if fn.lower() in (x.lower() for x in names):
            sys.exit('winspec: two DLLs make %s' % fn)
        names.append(fn)
        entries, notes = parse_spec(spec)
        notes_all += ['%s: %s' % (d, x) for x in notes]
        total += len(entries)
        path = os.path.join(a.out, fn)
        old = open(path, encoding='utf-8').read() if os.path.exists(path) else ''
        new = render(module, 'dlls/%s/%s.spec' % (d, d), commit, split_file(old) if old else '', entries)
        if new != old:
            changed.append(fn)
            if not a.check:
                with open(path, 'w', encoding='utf-8') as f:
                    f.write(new)
    listing = ('# SPDX-License-Identifier: GPL-3.0-or-later\n'
               '# The virtual DLLs, one file each (tools/winspec: made again with the files; do not edit).\n'
               'list(APPEND XSPE_LISP\n' + ''.join('    ${CMAKE_CURRENT_LIST_DIR}/%s\n' % n for n in names) + ')\n')
    lpath = os.path.join(a.out, 'files.cmake')
    old = open(lpath, encoding='utf-8').read() if os.path.exists(lpath) else ''
    if listing != old:
        changed.append('files.cmake')
        if not a.check:
            with open(lpath, 'w', encoding='utf-8') as f:
                f.write(listing)
    for x in notes_all:
        print('winspec: ' + x, file=sys.stderr)
    print('winspec: %d DLLs, %d exports; %d files %s' % (len(names), total, len(changed),
                                                        'would change' if a.check else 'written'))
    if a.check and changed:
        print('\n'.join(changed[:40]))
        sys.exit(1)


if __name__ == '__main__':
    main()
