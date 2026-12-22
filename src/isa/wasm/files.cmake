# SPDX-License-Identifier: GPL-3.0-or-later
set(d ${CMAKE_CURRENT_LIST_DIR})
list(APPEND XSPE_LISP ${d}/package.lisp ${d}/state.lisp ${d}/binary.lisp ${d}/gen/opcodes.lisp
    ${d}/number.lisp ${d}/simd.lisp ${d}/memory.lisp ${d}/object.lisp ${d}/flow.lisp ${d}/exec.lisp)
# the cost models: the generic CPU model's use of each instruction's semantics, and one measured
# model per engine (docs/cost.md)
list(APPEND XSPE_LISP ${d}/cost.lisp ${d}/cost/jsc.lisp ${d}/cost/v8.lisp)
