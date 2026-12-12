# SPDX-License-Identifier: GPL-3.0-or-later
# The GameCube DSP (src/isa/gcdsp): the encodings and the decoders, the semantics on sample values,
# the flags against the manual's table, a program run by the interpreter (evaluated and lowered to C),
# and gen/ against a fresh run of its generator.
set(gcdsp_t ${CMAKE_CURRENT_LIST_DIR})
xspe_eval_test(gcdsp_enc ${XSPE_CORE} ${XSPE_GCDSP} ${gcdsp_t}/enc.lisp)
xspe_eval_test(gcdsp_sem ${XSPE_CORE} ${XSPE_GCDSP} ${gcdsp_t}/sem.lisp)
xspe_eval_test(gcdsp_flags ${XSPE_CORE} ${XSPE_GCDSP} ${gcdsp_t}/flags.lisp)
xspe_eval_test(gcdsp_prog ${XSPE_CORE} ${XSPE_GCDSP} ${gcdsp_t}/prog.lisp ${gcdsp_t}/run.lisp)
xspe_lower_test(gcdsp ${XSPE_CORE} ${XSPE_GCDSP} ${gcdsp_t}/prog.lisp)

# gen/opcodes.lisp against a fresh run of its generator: gcdsp_regen (tools/isagen/sources.cmake)
