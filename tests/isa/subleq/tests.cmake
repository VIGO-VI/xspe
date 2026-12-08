# SPDX-License-Identifier: GPL-3.0-or-later
# SUBLEQ (src/isa/subleq): the step of every model on sample states against
# the definitions ([ESO-SUBLEQ], [MK2011]), the decoder's words and the
# assemblers, and programs run by the interpreters (ctil --eval, and
# lowered to C).
set(subleq_isa_t ${CMAKE_CURRENT_LIST_DIR})
xspe_eval_test(subleq_sem ${XSPE_CORE} ${XSPE_SUBLEQ} ${subleq_isa_t}/sem.lisp)
xspe_eval_test(subleq_asm ${XSPE_CORE} ${XSPE_SUBLEQ} ${subleq_isa_t}/asm.lisp)
xspe_eval_test(subleq_prog ${XSPE_CORE} ${XSPE_SUBLEQ} ${subleq_isa_t}/prog.lisp ${subleq_isa_t}/run.lisp)
xspe_lower_test(subleq ${XSPE_CORE} ${XSPE_SUBLEQ} ${subleq_isa_t}/prog.lisp)
