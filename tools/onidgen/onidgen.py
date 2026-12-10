#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""onidgen: the Orbis libraries' functions by NID (PS4 and PS5), src/sys/orbis/gen/nids.lisp (cmake/orbis.cmake).

  tools/onidgen/onidgen.py --anyps5 DIR --kyty DIR --out FILE

Facts only, no code is taken (both projects are GPL-2.0-only; docs/refs.md [ANYPS5], [KYTYPS5]):
- AnyPS5's core/libs/prx/<library>/: the functions each library declares in its include/ headers, by
  name. A name AnyPS5 writes as <Prefix>Unknown_<nid>_nid_no_patch or <Prefix>Inventory_<nid>_nid_no_patch
  is a function known by its NID only (_plus_ is '+', _minus_ '-'); another *_nid_no_patch name is
  AnyPS5's own helper, not an export, and is left out. A name AnyPS5 writes as NAME_nid_postfix (an
  export whose name its C++ cannot take as is) is NAME: KytyPS5's NIDs match NAME's, never the whole.
- KytyPS5's src/libs: LIB_NAME("Library", "Module") and the NIDs of its LIB_FUNC("nid", Function) lines.
  A NID that AnyPS5's names give already is one function; another is added to the library LIB_NAME
  names (libSce<Library>, or <Library> when it starts with "lib"), with its function's name when that
  name's NID is the NID (the name is then the export's own), else with no name.
A NID is SHA-1(name ++ salt)'s first 8 bytes, little-endian, in the base-64 alphabet of
src/sys/orbis/nid.lisp ([SHADPS4]). The output is sorted, so a run on the same trees gives the same file."""

import argparse
import hashlib
import os
import re
import subprocess
import sys

SALT = bytes([0x51, 0x8D, 0x64, 0xA6, 0x35, 0xDE, 0xD8, 0xC1, 0xE6, 0xB0, 0x39, 0xB1, 0xC3, 0xE5, 0x52, 0x30])
ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+-'


def nid(name):
    """the eleven characters of NAME's NID"""
    v = int.from_bytes(hashlib.sha1(name.encode() + SALT).digest()[:8], 'little')
    return ''.join(ALPHABET[(v >> (58 - 6 * i)) & 63] for i in range(10)) + ALPHABET[4 * (v & 15)]


DECL = re.compile(r'APS5_VABI\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(')
NID_ONLY = re.compile(r'^[A-Za-z0-9]*(?:Unknown|Inventory)_(.+)_nid_no_patch$')


def anyps5(top):
    """{library: {nid: name or None}} from AnyPS5's core/libs/prx"""
    prx = os.path.join(top, 'core', 'libs', 'prx')
    out = {}
    for lib in sorted(os.listdir(prx)):
        d = os.path.join(prx, lib)
        if not os.path.isdir(d):
            continue
        for root, dirs, files in os.walk(d):
            dirs.sort()
            if os.path.basename(root) != 'include':
                continue
            for f in sorted(files):
                if not f.endswith(('.hpp', '.h')):
                    continue
                with open(os.path.join(root, f), encoding='utf-8', errors='replace') as fh:
                    text = fh.read()
                for m in DECL.finditer(text):
                    name = m.group(1)
                    if name.endswith('_nid_no_patch'):
                        k = NID_ONLY.match(name)
                        if not k:
                            continue
                        code = k.group(1).replace('_plus_', '+').replace('_minus_', '-')
                        if len(code) != 11 or any(c not in ALPHABET for c in code):
                            continue
                        out.setdefault(lib, {}).setdefault(code, None)
                    else:
                        if name.endswith('_nid_postfix'):
                            name = name[:-len('_nid_postfix')]
                        out.setdefault(lib, {})[nid(name)] = name
    return out


LIB_NAME = re.compile(r'LIB_NAME\(\s*"([^"]+)"\s*,\s*"([^"]+)"\s*\)')
LIB_FUNC = re.compile(r'LIB_FUNC\(\s*"([A-Za-z0-9+-]{11})"\s*,\s*([A-Za-z_][A-Za-z0-9_:]*)\s*\)')


def kyty(top):
    """[(library, nid, name or None)] from KytyPS5's src/libs, in file order"""
    out = []
    base = os.path.join(top, 'src', 'libs')
    for root, dirs, files in os.walk(base):
        dirs.sort()
        for f in sorted(files):
            if not f.endswith('.cpp'):
                continue
            with open(os.path.join(root, f), encoding='utf-8', errors='replace') as fh:
                text = fh.read()
            lib = None
            for m in re.finditer(LIB_NAME.pattern + '|' + LIB_FUNC.pattern, text):
                if m.group(1):
                    name = m.group(1).split('.')[0]
                    lib = name if name.startswith('lib') else 'libSce' + name
                elif lib:
                    code, fn = m.group(3), m.group(4).split('::')[-1]
                    out.append((lib, code, fn if nid(fn) == code else None))
    return out


def merge(a, k):
    known = {c for funcs in a.values() for c in funcs}
    lower = {lib.lower(): lib for lib in a}
    for lib, code, name in k:
        if code in known:
            continue
        lib = lower.get(lib.lower(), lib)
        funcs = a.setdefault(lib, {})
        if funcs.get(code) is None:
            funcs[code] = name
        known.add(code)
    return a


def rev(d):
    try:
        return subprocess.run(['git', '-C', d, 'rev-parse', 'HEAD'], check=True, capture_output=True,
                              text=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return 'a tree of no git commit'


def lisp_string(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'


def write(libs, out, a_from, k_from):
    n = sum(len(f) for f in libs.values())
    lines = [';;;; nids.lisp - the Orbis libraries\' functions by NID (PS4, PS5), generated by tools/onidgen: do not edit.',
             ';;;; SPDX-License-Identifier: GPL-3.0-or-later',
             ';;;;',
             ';;;; Facts only (names, NIDs, library names), no code: AnyPS5 %s' % a_from,
             ";;;; (core/libs/prx: each library's declared functions) and KytyPS5 %s (src/libs:" % k_from,
             ';;;; LIB_NAME and LIB_FUNC), both GPL-2.0-only ([ANYPS5], [KYTYPS5] in docs/refs.md). %d functions' % n,
             ';;;; in %d libraries; a NID with nil has no known name. Not loaded by a build: the universe of the' % len(libs),
             ';;;; Orbis functions, for counting the HLE against. Made again with the target orbis_nid_gen (XSPE_REGEN).',
             '',
             '(in-package :sys.orbis)',
             '']
    for lib in sorted(libs):
        lines.append('(deforbis-library %s' % lisp_string(lib))
        funcs = libs[lib]
        for code in sorted(funcs, key=lambda c: (funcs[c] is None, funcs[c] or '', c)):
            name = funcs[code]
            lines.append('  (%s %s)' % (lisp_string(code), lisp_string(name) if name else 'nil'))
        lines[-1] += ')'
        lines.append('')
    with open(out, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines))


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--anyps5', required=True)
    ap.add_argument('--kyty', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--anyps5-from', help='the AnyPS5 version the header names (default: its git commit)')
    ap.add_argument('--kyty-from', help='the KytyPS5 version the header names (default: its git commit)')
    a = ap.parse_args(argv)
    libs = merge(anyps5(a.anyps5), kyty(a.kyty))
    write(libs, a.out, 'commit ' + (a.anyps5_from or rev(a.anyps5)), 'commit ' + (a.kyty_from or rev(a.kyty)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
