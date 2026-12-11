# SPDX-License-Identifier: GPL-3.0-or-later
# Apple's GPUs (src/isa/agx): the tables Mesa's Asahi driver gives, the AGX as a guest and as a raw host, and the
# loop through Mesa (src/isa/agx/README.md, "The loop through Mesa").
set(agx_t ${CMAKE_CURRENT_LIST_DIR})
set(agx_src ${PROJECT_SOURCE_DIR}/src/isa/agx)
# the decoder and the encoder on the words of Mesa's own compile of vkfill.comp
xspe_eval_test(agx_tables ${XSPE_CORE} ${XSPE_AGX} ${agx_t}/tables.lisp)
# A test that needs the Mesa fork (XSPE_AGX_MESA_SRC, XSPE_AGX_MESA_BUILD) runs agxskip.cmake without it: the
# test prints why and ctest counts it as skipped.
function(agx_mesa_test name need)
    if("${${need}}" STREQUAL "")
        add_test(NAME ${name} COMMAND ${CMAKE_COMMAND} -DNEED=${need} -P ${agx_t}/agxskip.cmake)
        set_tests_properties(${name} PROPERTIES SKIP_RETURN_CODE 77)
    else()
        add_test(NAME ${name} COMMAND ${ARGN})
    endif()
    set_tests_properties(${name} PROPERTIES TIMEOUT 60 LABELS agx)
endfunction()
# (a list in one argument goes through the function with $<SEMICOLON>)
function(agx_list out)
    string(REPLACE ";" "$<SEMICOLON>" l "${ARGN}")
    set(${out} "${l}" PARENT_SCOPE)
endfunction()
# kmd.lisp's structs, numbers and constants against the fork's asahi_drm.h and drm.h
agx_list(agx_in ${XSPE_CORE} ${XSPE_AGX} ${agx_t}/kmdlayout.lisp)
agx_mesa_test(agx_kmd_layout XSPE_AGX_MESA_SRC
    ${CMAKE_COMMAND} -DCTIL=$<TARGET_FILE:ctil> ${XSPE_CC_ARG} -DDRMINC=${XSPE_AGX_MESA_SRC}/include/drm-uapi
        "-DINPUT=${agx_in}"
        -DOUT=${CMAKE_CURRENT_BINARY_DIR}/agx_kmd_layout -P ${PROJECT_SOURCE_DIR}/tests/isa/i915/kmdlayout.cmake)
# the committed gen/ against a fresh agxgen run
if(XSPE_REGEN AND TARGET agxgen)
    add_test(NAME agx_regen
        COMMAND ${CMAKE_COMMAND} -DAGXGEN=$<TARGET_FILE:agxgen> "-DARGS=${XSPE_AGXGEN_ARGS}"
            -DOUT=${CMAKE_CURRENT_BINARY_DIR}/agx_regen -DREF=${agx_src}/gen -P ${agx_t}/regen.cmake)
endif()
