# SPDX-License-Identifier: GPL-3.0-or-later
# Hexagon (src/isa/hexagon): semantics and packet rules on hand-worked values;
# every encoding against llvm-mc's text (encref.lisp, made by encref.py from
# encgen.lisp's packets; the test itself needs no llvm-mc).
set(hexagon_t ${CMAKE_CURRENT_LIST_DIR})
xspe_eval_test(hexagon_sem ${XSPE_CORE} ${XSPE_HEXAGON} ${hexagon_t}/run.lisp ${hexagon_t}/sem.lisp)
xspe_eval_test(hexagon_enc ${XSPE_CORE} ${XSPE_HEXAGON} ${hexagon_t}/run.lisp ${hexagon_t}/encref.lisp ${hexagon_t}/enc.lisp)
