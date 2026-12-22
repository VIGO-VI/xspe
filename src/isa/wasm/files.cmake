# SPDX-License-Identifier: GPL-3.0-or-later
set(d ${CMAKE_CURRENT_LIST_DIR})
set(XSPE_WASM_SPEC_DIR "" CACHE PATH "the W3C WebAssembly spec test suite (test/core) for wasm_spec")
list(APPEND XSPE_LISP ${d}/package.lisp ${d}/state.lisp ${d}/module.lisp ${d}/binary.lisp ${d}/gen/opcodes.lisp
    ${d}/number.lisp ${d}/simd.lisp ${d}/memory.lisp ${d}/object.lisp ${d}/flow.lisp ${d}/instance.lisp ${d}/exec.lisp ${d}/validate.lisp)
