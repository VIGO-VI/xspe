#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Remake tests/isa/mali/bifrost-mesa.lisp: Mesa's own Bifrost disassembler's text for the words words.py picks.
#
#   tests/isa/mali/oracle/bifrost-oracle.sh MESA_DIR SCRATCH_DIR
#
# MESA_DIR is Mesa 26.3.1's release tarball (cpmfile.json's "mesa", XSPE_MESA_DIR in a REGEN build). Needs a C
# compiler, python3 and Mako (gen_disasm.py's template engine). Only SCRATCH_DIR is written, then the test file.
set -eu
mesa=$1
out=$2
here=$(cd "$(dirname "$0")" && pwd)
top=$(cd "$here/../../.." && pwd)
b=$mesa/src/panfrost/compiler/bifrost
mkdir -p "$out"
# gen_disasm.py imports bifrost_isa.py from its own directory
(cd "$b" && python3 -E -s gen_disasm.py bifrost/ISA.xml) > "$out/bi_disasm_gen.c"
cc -O1 -w -DNDEBUG -I"$mesa/src" -I"$mesa/include" -I"$b" -I"$b/bifrost" -I"$mesa/src/panfrost" \
    -I"$mesa/src/compiler" -I"$mesa/src/gallium/include" -o "$out/oracle" \
    "$here/oracle.c" "$out/bi_disasm_gen.c" "$b/bifrost/disassemble.c" "$b/bi_print_common.c"
python3 -I "$here/words.py" "$top/src/isa/mali/gen/bifrost.lisp" > "$out/words.txt"
"$out/oracle" < "$out/words.txt" > "$out/texts.txt"
n=$(wc -l < "$out/words.txt" | tr -d ' ')
{
    printf ';;;; bifrost-mesa.lisp - Mesa'"'"'s Bifrost disassembler on %s words (made by tests/isa/mali/oracle/bifrost-oracle.sh, do not edit).\n' "$n"
    printf ';;;; SPDX-License-Identifier: MIT\n;;;;\n'
    printf ';;;; Each word as Mesa 26.3.1'"'"'s bi_disasm_fma / bi_disasm_add print it ([MESABI]: gen_disasm.py on bifrost/ISA.xml,\n'
    printf ';;;; with bifrost/disassemble.c), the register block reg0 1, reg1 2, reg2 3, reg3 4, ctrl 1, FAU index 0, the staging\n'
    printf ';;;; register 0: every state'"'"'s exact bits, twice with random other bits, then 1500 random words per unit.\n\n'
    printf '(in-package :isa.mali)\n\n(defparameter *bi-mesa*\n  '"'"'(\n'
    paste -d'|' "$out/words.txt" "$out/texts.txt" | awk -F'|' '{
        u = ($1 ~ /^f/) ? ":fma" : ":add"; split($1, a, " "); t = $2; sub(/^    /, "", t)
        printf "    (%s #x%s \"%s\")\n", u, a[2], t }'
    printf '    ))\n'
} > "$top/tests/isa/mali/bifrost-mesa.lisp"
