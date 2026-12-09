# SPDX-License-Identifier: GPL-3.0-or-later
# Qualcomm's Hexagon (src/isa/hexagon/README.md, package ISA.HEXAGON): one
# description, instantiated for each version of XSPE_HEXAGON_MODELS
# (model/<name>.lisp). Encodings and semantics from QEMU's tables (gen/,
# tools/hexgen); the guest role (packet, asm).
# the build's models of the family (cmake/models.cmake)
xspe_isa_models(hexagon ${CMAKE_CURRENT_LIST_DIR} v73)
# xspe_hexagon_files(<var> <models>): the files of a description of MODELS
# (a list of model names) in load order
function(xspe_hexagon_files var models)
    set(d ${CMAKE_CURRENT_FUNCTION_LIST_DIR})
    xspe_isa_model_files(model_files hexagon ${d} "${models}")
    set(l ${d}/package.lisp ${d}/model.lisp ${model_files})
    list(APPEND l ${d}/state.lisp ${d}/csem.lisp ${d}/macros.lisp ${d}/ctrl.lisp ${d}/sys.lisp ${d}/fp.lisp ${d}/hvx.lisp ${d}/defhex.lisp
        ${d}/gen/tables.lisp ${d}/gen/insns.lisp ${d}/gen/hvx.lisp ${d}/packet.lisp ${d}/asm.lisp)
    set(${var} ${l} PARENT_SCOPE)
endfunction()
xspe_hexagon_files(xspe_hexagon_l "${XSPE_HEXAGON_MODELS}")
list(APPEND XSPE_LISP ${xspe_hexagon_l})
