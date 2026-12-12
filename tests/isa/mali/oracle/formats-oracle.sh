#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Remake tests/isa/mali/formats-mesa.lisp: Mesa's own pan_format.c tables, compiled for v6, v7, v9 to v14.
#
#   tests/isa/mali/oracle/formats-oracle.sh MESA_DIR SCRATCH_DIR
#
# MESA_DIR is Mesa 26.3.1's release tarball (cpmfile.json's "mesa"). Needs a C compiler, python3 and Mako
# (gen_pack.py and u_format_table.py, the headers pan_format.c includes). Only SCRATCH_DIR is written, then the
# test file.
set -eu
src=$1/src
out=$2
here=$(cd "$(dirname "$0")" && pwd)
top=$(cd "$here/../../.." && pwd)
mkdir -p "$out/genxml" "$out/util/format"
for v in common v4 v5 v6 v7 v9 v10 v11 v12 v13 v14; do
    python3 -E -s "$src/panfrost/genxml/gen_pack.py" "$src/panfrost/genxml/$v.xml" > "$out/genxml/${v}_pack.h"
done
(cd "$src/util/format" && python3 -E -s u_format_table.py u_format.yaml --enums) > "$out/util/format/u_format_gen.h"
archs="6 7 9 10 11 12 13 14"
for a in $archs; do
    cc -w -O0 -DPAN_ARCH=$a -I"$out" -I"$src" -I"$src/../include" -I"$src/panfrost" -I"$src/panfrost/lib" \
        -I"$src/gallium/include" -o "$out/formats$a" "$here/formats.c" "$src/panfrost/lib/pan_format.c"
    "$out/formats$a" > "$out/v$a.txt"
done
python3 -I - "$out" $archs > "$top/tests/isa/mali/formats-mesa.lisp" <<'PY'
import re, sys
out, archs = sys.argv[1], sys.argv[2:]
names, n = {}, 0
body = open(out + "/util/format/u_format_gen.h").read().split("enum pipe_format {", 1)[1].split("};", 1)[0]
for m in re.finditer(r"^\s*PIPE_FORMAT_(\w+)\s*(=[^,]*)?,", body, re.M):
    if m.group(2):
        continue
    if m.group(1) == "COUNT":
        break
    names[n] = m.group(1)
    n += 1
print(";;;; formats-mesa.lisp - Mesa's pan_format.c tables as Mesa compiles them (made by tests/isa/mali/oracle/formats-oracle.sh, do not edit).")
print(";;;; SPDX-License-Identifier: MIT")
print(";;;;")
print(";;;; [MESAPAN] lib/pan_format.c built with -DPAN_ARCH=N for each architecture: (arch (:f name hw bind) ...")
print(";;;; (:b name internal writeback pu au) ...), the Gallium formats by name (u_format_table.py's enum).")
print()
print("(in-package :isa.mali)")
print()
print("(defparameter *mali-mesa-formats*")
print("  '(")
for a in archs:
    print("    (%s" % a)
    for line in open("%s/v%s.txt" % (out, a)):
        f = line.split()
        nums = " ".join("#x%s" % x.upper() for x in f[2:])
        print("     (:%s \"%s\" %s)" % (f[0].lower(), names[int(f[1])], nums))
    print("     )")
print("    ))")
PY
