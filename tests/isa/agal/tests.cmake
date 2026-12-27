# SPDX-License-Identifier: GPL-3.0-or-later
# AGAL (src/isa/agal): each operation, the check of a program, a quad's derivatives (ctil --eval, golden output)
set(agal_t ${CMAKE_CURRENT_LIST_DIR})
xspe_eval_test(agal_ops ${XSPE_CORE} ${XSPE_AGAL} ${agal_t}/ops.lisp ${agal_t}/run.lisp)
xspe_lower_test(agal_ops ${XSPE_CORE} ${XSPE_AGAL} ${agal_t}/ops.lisp)
