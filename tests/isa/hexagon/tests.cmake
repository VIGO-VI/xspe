# SPDX-License-Identifier: GPL-3.0-or-later
# Hexagon (src/isa/hexagon): semantics and packet rules on hand-worked values.
set(hexagon_t ${CMAKE_CURRENT_LIST_DIR})
xspe_eval_test(hexagon_sem ${XSPE_CORE} ${XSPE_HEXAGON} ${hexagon_t}/run.lisp ${hexagon_t}/sem.lisp)
