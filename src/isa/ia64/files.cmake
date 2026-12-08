# SPDX-License-Identifier: GPL-3.0-or-later
# The Intel Itanium architecture, IA-64, at the application level (src/isa/ia64/README.md, package
# ISA.IA64): the encodings from binutils (gen/, tools/ia64gen), the semantics by hand from [ITANIUM], the
# guest role (frame, exec) and the encoder. No machine yet: the tests load it (tests/isa/ia64).
#
# XSPE_IA64_MODEL: the model the build loads (model/<name>.lisp, a core defmodel): itanium (Merced),
# itanium2 (McKinley/Madison, the default), montecito (9000/9100), tukwila (9300) or poulson (9500).
file(GLOB xspe_ia64_models RELATIVE ${CMAKE_CURRENT_LIST_DIR}/model ${CMAKE_CURRENT_LIST_DIR}/model/*.lisp)
list(TRANSFORM xspe_ia64_models REPLACE "\\.lisp$" "")
set(XSPE_IA64_MODEL itanium2 CACHE STRING "IA-64 CPU model: src/isa/ia64/model/<model>.lisp")
set_property(CACHE XSPE_IA64_MODEL PROPERTY STRINGS ${xspe_ia64_models})
if(NOT XSPE_IA64_MODEL IN_LIST xspe_ia64_models)
    message(FATAL_ERROR "XSPE_IA64_MODEL=${XSPE_IA64_MODEL}: no such model (${xspe_ia64_models})")
endif()
# xspe_ia64_files(<var> <model>): the description's files for MODEL in load order (a test of another model
# calls it for that model)
function(xspe_ia64_files var model)
    set(d ${CMAKE_CURRENT_FUNCTION_LIST_DIR})
    set(${var} ${d}/package.lisp ${d}/model/${model}.lisp ${d}/state.lisp ${d}/defia64.lisp
        ${d}/gen/opcodes.lisp ${d}/frame.lisp ${d}/int.lisp ${d}/mm.lisp ${d}/mem.lisp ${d}/fp.lisp ${d}/sys.lisp
        ${d}/branch.lisp ${d}/exec.lisp ${d}/enc.lisp PARENT_SCOPE)
endfunction()
xspe_ia64_files(xspe_ia64_l ${XSPE_IA64_MODEL})
list(APPEND XSPE_LISP ${xspe_ia64_l})
