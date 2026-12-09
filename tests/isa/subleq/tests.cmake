# SPDX-License-Identifier: GPL-3.0-or-later
# SUBLEQ (src/isa/subleq): the step of every model on sample states against
# the definitions ([ESO-SUBLEQ], [MK2011]), the decoder's words and the
# assemblers, and programs run by the interpreters (ctil --eval, and
# lowered to C).
set(subleq_isa_t ${CMAKE_CURRENT_LIST_DIR})
# every model, in one order, whatever XSPE_SUBLEQ_MODELS the build has (the machine's first
# model is its CPU): the goldens list them in this order
xspe_subleq_files(XSPE_SUBLEQ_ALL "sq32;sq8;sq16;sq64;eso32;sn32")
xspe_eval_test(subleq_sem ${XSPE_CORE} ${XSPE_SUBLEQ_ALL} ${subleq_isa_t}/sem.lisp)
xspe_eval_test(subleq_asm ${XSPE_CORE} ${XSPE_SUBLEQ_ALL} ${subleq_isa_t}/asm.lisp)
xspe_eval_test(subleq_prog ${XSPE_CORE} ${XSPE_SUBLEQ_ALL} ${subleq_isa_t}/prog.lisp ${subleq_isa_t}/run.lisp)
xspe_lower_test(subleq ${XSPE_CORE} ${XSPE_SUBLEQ_ALL} ${subleq_isa_t}/prog.lisp)
# the idioms (src/isa/subleq/idiom.lisp): the step rule from the definsn by SAT (isel's
# symexec and prover), each entry derived from it, and runs with and without them
xspe_eval_test(subleq_idiom ${XSPE_CORE} ${XSPE_SUBLEQ_ALL} ${XSPE_ISEL_CORE} ${subleq_isa_t}/idiom.lisp)
