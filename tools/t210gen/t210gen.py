#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""t210gen: the reset values and writable bits of a Tegra X1 block's registers, from the TRM's text.

Reads [T210TRM] (docs/refs.md) as `pdftotext -layout` gives it and writes a Lisp table that a device of
src/dev/tegra loads: the registers of the TRM's sections the block names, each as four words

    block offset reset writable

BLOCK the window's index (the BLOCKS list below), OFFSET the register's byte offset in it, RESET its value at reset
(the "Reset: 0x... (0b...)" pattern with each unknown bit, x, read as 0; else the field table's Reset column),
WRITABLE the bits a write changes (the field table's R/W column: RW, R/W, W; a register whose table gives no column
is writable whole, one marked "Read/Write: R" with no table read-only). A range ("0x18-0x28") is a word each; an
array ("+ (n * 0x04)") is left out. What the TRM leaves unknown (a status bit, a counter) is the device's to model.

The table is committed (docs/design.md, "Tables of another project"); this script makes it again:

    t210gen.py --trm t210trm.txt --out src/dev/tegra/gen/xusb.lisp xusb

The output is only rewritten when it changes.
"""
import argparse, re, sys

# the XUSB complex ([T210TRM] 22.16): section -> (block, its name, its window)
BLOCKS = {
    'xusb': [
        ('22.16.7', 0, 'XUSB_PADCTL', 0x7009F000),
        ('22.16.8', 1, 'XUSB host IPFS', 0x70099000),
        ('22.16.9', 2, 'XUSB host PCI config', 0x70098000),
        ('22.16.10', 2, 'XUSB host mailbox (PCI config)', 0x70098000),
        ('22.16.11', 3, 'XUSB host xHCI', 0x70090000),
        ('22.16.13', 4, 'XUSB device IPFS', 0x700D9000),
        ('22.16.14', 5, 'XUSB device PCI config', 0x700D8000),
        ('22.16.15', 6, 'XUSB device controller', 0x700D0000),
    ],
}

HEAD = re.compile(r'^(22\.\d+\.\d+)\.(\d+)\s+(\S+)')
OFF = re.compile(r'Offset:\s*(0x[0-9a-fA-F]+)(?:\s*(?:-|\.\.)\s*(0x[0-9a-fA-F]+))?(\s*\+\s*\(n)?')
RW = re.compile(r'Read/Write:\s*([A-Za-z/0-9]+)')
PATTERN = re.compile(r'\(0b([01xX]{32})\)')
WHOLE = re.compile(r'Reset:\s*0x([0-9a-fA-F]{8})\b')
FIELD = re.compile(r'^\s*(\d+)(?::(\d+))?\s+(?:(RW|R/W|RO|R|W|WO|W1C|R/W1C|RWC)\s+(\S+)|(\S+)\s+(RW|R/W|RO|R|W|WO|W1C|R/W1C|RWC))\s')

def value(s):
    s = s.strip()
    for p, b in ((r'([0-9a-fA-F]+)h', 16), (r'0x([0-9a-fA-F]+)', 16), (r'(\d+)', 10)):
        m = re.fullmatch(p, s)
        if m:
            return int(m.group(1), b)
    return None

def registers(lines, sections):
    regs, cur = [], None
    for line in lines:
        m = HEAD.match(line)
        if m:
            cur = None
            if m.group(1) in sections:
                cur = {'sec': m.group(1), 'name': m.group(3), 'off': None, 'end': None, 'array': False,
                       'reset': None, 'fr': 0, 'wm': 0, 'fields': 0, 'rw': None}
                regs.append(cur)
            continue
        if cur is None:
            continue
        if cur['off'] is None:
            m = OFF.search(line)
            if m:
                cur['off'] = int(m.group(1), 16)
                cur['end'] = int(m.group(2), 16) if m.group(2) else None
                cur['array'] = bool(m.group(3))
                r = RW.search(line)
                cur['rw'] = r.group(1) if r else None
                p = PATTERN.search(line)
                w = WHOLE.search(line)
                if p:
                    cur['reset'] = int(p.group(1).replace('x', '0').replace('X', '0'), 2)
                elif w:
                    cur['reset'] = int(w.group(1), 16)
            continue
        m = FIELD.match(line)
        if m:
            hi = int(m.group(1))
            lo = int(m.group(2)) if m.group(2) else hi
            if hi > 31 or lo > hi:
                continue
            access, reset = (m.group(3), m.group(4)) if m.group(3) else (m.group(6), m.group(5))
            mask = ((1 << (hi - lo + 1)) - 1) << lo
            v = value(reset)
            cur['fields'] += 1
            if v is not None:
                cur['fr'] |= (v << lo) & mask
            if 'W' in access:
                cur['wm'] |= mask
    return regs

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--trm', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('which', choices=sorted(BLOCKS))
    a = ap.parse_args()
    lines = open(a.trm, errors='replace').read().split('\n')
    spec = BLOCKS[a.which]
    sec = {s: (b, name, base) for s, b, name, base in spec}
    rows, seen = [], set()
    for r in registers(lines, sec):
        if r['off'] is None or r['array']:
            continue
        b = sec[r['sec']][0]
        reset = r['reset'] if r['reset'] is not None else (r['fr'] if r['fields'] else 0)
        if r['fields']:
            wm = r['wm']
        else:
            wm = 0 if r['rw'] == 'R' else 0xFFFFFFFF
        last = r['end'] if r['end'] is not None else r['off']
        for off in range(r['off'], last + 1, 4):
            if (b, off) in seen or off >= 0x4000:
                continue
            seen.add((b, off))
            rows.append((b, off, reset, wm, r['name']))
    out = []
    out.append(';;;; %s.lisp - generated by tools/t210gen/t210gen.py from [T210TRM]: do not edit.' % a.which)
    out.append(';;;; SPDX-License-Identifier: GPL-3.0-or-later')
    out.append(';;;;')
    out.append(';;;; The registers\' reset values and writable bits (tools/t210gen/t210gen.py), four words each: block,')
    out.append(';;;; byte offset, reset value, writable bits. The blocks:')
    for s, b, name, base in spec:
        out.append(';;;;   %d  %s at %08Xh ([T210TRM] %s)' % (b, name, base, s))
    out.append('')
    out.append('(in-package :dev.tegra)')
    out.append('')
    n = 4 * len(rows)
    var = '*%s-regs*' % a.which
    out.append('(defconstant +%s-rows+ %d)' % (a.which, len(rows)))
    out.append('(declaim (type (simple-array u32 (%d)) %s))' % (n, var))
    out.append('(defparameter %s (make-array %d :element-type \'u32 :initial-contents \'(' % (var, n))
    for b, off, reset, wm, name in rows:
        out.append('  %d #x%03X #x%08X #x%08X  ; %s' % (b, off, reset, wm, name))
    out.append(')))')
    text = '\n'.join(out) + '\n'
    try:
        old = open(a.out).read()
    except OSError:
        old = None
    if old != text:
        open(a.out, 'w').write(text)
    return 0

if __name__ == '__main__':
    sys.exit(main())
