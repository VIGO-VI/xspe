# SPDX-License-Identifier: GPL-3.0-or-later
# A GPU ISA's ALU semantics judged by NIR's constant folding (tests/isa/alujudge.lisp), shared by adreno and
# mali: tests/isa/nirfold.c linked with Mesa's own libnir, from a Meson build of the pinned tarball
# (src/isa/adreno/README.md, "The ALU", has the commands). REGEN mode with XSPE_MESA_NIR_BUILD only.
#
#   xspe_nir_judge(NAME OPS FP32-FLUSH FP16-FLUSH BEFORE... FOLDS AFTER...)
#
# folds the operations of OPS (an ISA's nirops.txt) in that denormal mode into ${NAME}_folds.lisp and runs the
# eval test NAME on BEFORE..., tests/isa/alujudge.lisp's place marked by the word JUDGE, the folds where the
# word FOLDS is, then AFTER....
include_guard(GLOBAL)
set(XSPE_MESA_NIR_BUILD "" CACHE PATH
    "a Meson build tree of the Mesa tarball cpmfile.json pins that has libnir.a (src/isa/adreno/README.md), for the *_alujudge_* tests")
if(XSPE_REGEN AND XSPE_MESA_NIR_BUILD)
    foreach(lib src/compiler/nir/libnir.a src/compiler/libcompiler.a src/util/libmesa_util.a
            src/util/libmesa_util_simd.a src/util/blake3/libblake3.a)
        if(NOT EXISTS ${XSPE_MESA_NIR_BUILD}/${lib})
            message(FATAL_ERROR "XSPE_MESA_NIR_BUILD=${XSPE_MESA_NIR_BUILD}: no ${lib} there")
        endif()
        list(APPEND xspe_nir_libs ${XSPE_MESA_NIR_BUILD}/${lib})
    endforeach()
    add_executable(xspe_nirfold ${CMAKE_CURRENT_LIST_DIR}/nirfold.c)
    set_target_properties(xspe_nirfold PROPERTIES C_STANDARD 11 C_EXTENSIONS ON)
    # Mesa's own configuration macros: without them nir_op_infos has another layout
    target_compile_definitions(xspe_nirfold PRIVATE _GNU_SOURCE HAVE_ENDIAN_H HAVE_PTHREAD HAVE_STRUCT_TIMESPEC
        HAVE_FUNC_ATTRIBUTE_PACKED)
    target_include_directories(xspe_nirfold SYSTEM PRIVATE ${XSPE_MESA_DIR}/src/compiler/nir
        ${XSPE_MESA_NIR_BUILD}/src/compiler/nir ${XSPE_MESA_DIR}/src/compiler ${XSPE_MESA_NIR_BUILD}/src/compiler
        ${XSPE_MESA_DIR}/src ${XSPE_MESA_NIR_BUILD}/src ${XSPE_MESA_DIR}/include ${XSPE_MESA_DIR}/src/util
        ${XSPE_MESA_NIR_BUILD}/src/util)
    # Mesa's util takes C11's threads (thrd_create): libstdthreads on FreeBSD, the C library elsewhere
    find_library(XSPE_STDTHREADS_LIB stdthreads)
    mark_as_advanced(XSPE_STDTHREADS_LIB)
    target_link_libraries(xspe_nirfold PRIVATE ${xspe_nir_libs} m pthread z
        $<$<BOOL:${XSPE_STDTHREADS_LIB}>:${XSPE_STDTHREADS_LIB}>)
endif()
set(xspe_nir_judge_lisp ${CMAKE_CURRENT_LIST_DIR}/alujudge.lisp)

function(xspe_nir_judge name ops fp32 fp16)
    if(NOT TARGET xspe_nirfold)
        return()
    endif()
    set(folds ${CMAKE_CURRENT_BINARY_DIR}/${name}_folds.lisp)
    add_custom_command(OUTPUT ${folds} COMMAND xspe_nirfold ${ops} ${folds} ${fp32} ${fp16}
        DEPENDS xspe_nirfold ${ops} COMMENT "NIR's constant folding for ${name}")
    add_custom_target(${name}_folds ALL DEPENDS ${folds})
    set(files)
    foreach(f ${ARGN})
        if(f STREQUAL "JUDGE")
            list(APPEND files ${xspe_nir_judge_lisp})
        elseif(f STREQUAL "FOLDS")
            list(APPEND files ${folds})
        else()
            list(APPEND files ${f})
        endif()
    endforeach()
    xspe_eval_test(${name} ${files})
endfunction()
