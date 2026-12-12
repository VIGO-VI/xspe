# SPDX-License-Identifier: GPL-3.0-or-later
# The VAX (src/isa/vax): a program run by every model, evaluated and
# lowered to C, and gen/ against a fresh run of its generator.
set(vax_t ${CMAKE_CURRENT_LIST_DIR})

# a program assembled by vax-assemble, run by every model: evaluated and lowered to C
xspe_eval_test(vax_prog ${XSPE_CORE} ${XSPE_VAX} ${vax_t}/prog.lisp ${vax_t}/main.lisp)
xspe_eval_test(vax_dec ${XSPE_CORE} ${XSPE_VAX} ${vax_t}/dec.lisp)
xspe_lower_test(vax ${XSPE_CORE} ${XSPE_VAX} ${vax_t}/prog.lisp)

# gen/opcodes.lisp against a fresh run of its generator: vax_regen (tools/isagen/sources.cmake)
