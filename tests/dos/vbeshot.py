#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""vbeshot.py SHOT.png CON.txt: tests/dos/vbe.lisp's picture against 86Box's display (dos86.py --shot).

The console (CON.txt) says where the dos resolute put each screen of the picture in the framebuffer
(dosscr.c: "screen K: X,Y WxH at FX,FY", after "screen: VBE mode M, MW x MH, BPP bpp; ..."). Each pixel of each
screen in the display must be vbe.lisp's (x in red, y in green, x + 2y in blue, the low 8 bits, x and y the
picture's); every other pixel of the display black. 32 bpp only: the comparison is exact. Exit 0, or 1 with the
first pixels that differ.
"""
import re, struct, sys, zlib


def png(path):
    """the PNG's width, height and rows of (r, g, b): 8-bit RGB or RGBA, not interlaced"""
    with open(path, 'rb') as f:
        d = f.read()
    if d[:8] != b'\x89PNG\r\n\x1a\n':
        sys.exit('vbeshot: %s is not a PNG' % path)
    i, idat, w = 8, b'', 0
    while i < len(d):
        n, kind = struct.unpack('>I4s', d[i:i + 8])
        body = d[i + 8:i + 8 + n]
        if kind == b'IHDR':
            w, h, depth, ctype, _, _, lace = struct.unpack('>IIBBBBB', body)
            if depth != 8 or ctype not in (2, 6) or lace:
                sys.exit('vbeshot: %s: depth %d, colour type %d, interlace %d' % (path, depth, ctype, lace))
            bpp = 3 if ctype == 2 else 4
        elif kind == b'IDAT':
            idat += body
        i += 12 + n
    raw, rows, prev, at = zlib.decompress(idat), [], bytearray(w * bpp), 0
    for _ in range(h):
        ft, line = raw[at], bytearray(raw[at + 1:at + 1 + w * bpp])
        at += 1 + w * bpp
        for x in range(len(line)):
            a = line[x - bpp] if x >= bpp else 0
            b, c = prev[x], prev[x - bpp] if x >= bpp else 0
            if ft == 1:
                line[x] = (line[x] + a) & 255
            elif ft == 2:
                line[x] = (line[x] + b) & 255
            elif ft == 3:
                line[x] = (line[x] + (a + b) // 2) & 255
            elif ft == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append([tuple(line[x * bpp:x * bpp + 3]) for x in range(w)])
        prev = line
    return w, h, rows


def main():
    w, h, rows = png(sys.argv[1])
    con = open(sys.argv[2], encoding='latin-1').read()
    m = re.search(r'screen: VBE mode (\d+), (\d+) x (\d+), (\d+) bpp', con)
    if not m:
        sys.exit('vbeshot: the console has no VBE mode')
    mw, mh, bpp = int(m.group(2)), int(m.group(3)), int(m.group(4))
    if (w, h) != (mw, mh):
        sys.exit('vbeshot: the display is %d x %d, the mode %d x %d' % (w, h, mw, mh))
    if bpp != 32:
        sys.exit('vbeshot: %d bpp: only 32 is compared exactly' % bpp)
    want = {}
    spans = re.findall(r'screen (\d+): (\d+),(\d+) (\d+)x(\d+) at (\d+),(\d+)', con)
    if not spans:
        sys.exit('vbeshot: the console has no screen')
    for _, sx, sy, sw, sh, fx, fy in spans:
        sx, sy, sw, sh, fx, fy = map(int, (sx, sy, sw, sh, fx, fy))
        for y in range(sh):
            for x in range(sw):
                px, py = sx + x, sy + y
                want[(fx + x, fy + y)] = (px & 255, py & 255, (px + 2 * py) & 255)
    bad = []
    for y in range(h):
        for x in range(w):
            if rows[y][x] != want.get((x, y), (0, 0, 0)):
                bad.append((x, y, rows[y][x], want.get((x, y), (0, 0, 0))))
    print('vbeshot: %d x %d, %d screen(s), %d pixels of the picture, %d differ'
          % (w, h, len(spans), len(want), len(bad)))
    for b in bad[:8]:
        print('  (%d, %d): %s, not %s' % b)
    return 1 if bad else 0


sys.exit(main())
