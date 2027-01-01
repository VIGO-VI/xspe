#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""list the global variables of the Flash machine and its AVM2, among which the collector finds its roots

usage: tools/flashgen/globals.py > src/sys/flash/gen/globals.lisp
       tools/flashgen/globals.py --check     exit 1 if the committed list is not the current one

Run it after a DEFPARAMETER or DEFVAR came or went in src/sys/flash or src/isa/avm2: a global that the list
lacks does not keep the objects that it points to."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / 'src/sys/flash/gen/globals.lisp'
HEAD = ''';;;; globals.lisp - the global variables of the machine, for the roots of the collector (tools/flashgen/globals.py).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Do not edit: run the generator.

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *flash-globals*
    '('''


def names(folder, prefix):
    found = set()
    for p in sorted((ROOT / folder).rglob('*.lisp')):
        if p.parent.name != 'gen':
            found |= set(re.findall(r'^\s*\(def(?:parameter|var)\s+(\*[^\s()]+\*)', p.read_text(), re.M))
    return [prefix + n for n in sorted(found)]


def text():
    lines, line = [], ''
    for n in names('src/isa/avm2', 'isa.avm2::') + names('src/sys/flash', ''):
        if len(line) + len(n) > 105:
            lines.append(line)
            line = ''
        line += (' ' if line else '') + n
    return HEAD + '\n      '.join(lines + [line]) + ')))\n'


if '--check' in sys.argv[1:]:
    if OUT.read_text() != text():
        sys.exit('src/sys/flash/gen/globals.lisp is old: run tools/flashgen/globals.py > src/sys/flash/gen/globals.lisp')
    print('OK: the list of globals is current')
else:
    sys.stdout.write(text())
