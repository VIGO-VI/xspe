# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.28)
# Differential GPU test of the RSX/USSE AIR translation: tests/isel/rsxgpu.lisp
# or ussegpu.lisp with *GPU-AIR* set (ctil --eval) writes the cases and MTLB
# libraries, airgpurun.m runs them on the Metal device and compares with the
# reference interpreters. Prints "SKIP: ..." without a device.
# cmake -DCTIL=... -DCC=... "-DINPUT=files;test.lisp" -DOUT=dir -DTESTSRC=airgpurun.m -P airgpu.cmake
# ctil's options from the test (-DCTIL_OPTS=@<file>, tests/CMakeLists.txt): ctil reads no environment variable
if(CTIL_OPTS)
    list(APPEND CTIL ${CTIL_OPTS})
endif()
file(REMOVE_RECURSE ${OUT})
file(MAKE_DIRECTORY ${OUT})
file(WRITE ${OUT}/dir.lisp
    "(defvar isel::*rsxgpu-dir* \"${OUT}\")\n(defvar isel::*gpu-air* t)\n")
list(POP_BACK INPUT test)
execute_process(COMMAND ${CTIL} --eval ${INPUT} ${OUT}/dir.lisp ${test}
    OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "ctil failed (${rc}): ${out}${err}")
endif()
execute_process(COMMAND ${CC} -fno-objc-arc -O2 -Wall -Wextra -Werror
        ${TESTSRC} -framework Metal -framework Foundation -o ${OUT}/airgpurun
    ERROR_VARIABLE err RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "compiling airgpurun failed: ${err}")
endif()
execute_process(COMMAND ${CMAKE_COMMAND} -E env
        MTL_DEBUG_LAYER=1
        MTL_DEBUG_LAYER_ERROR_MODE=assert
        MTL_DEBUG_LAYER_WARNING_MODE=assert
        MTL_DEBUG_LAYER_VALIDATE_LOAD_ACTIONS=1
        MTL_DEBUG_LAYER_VALIDATE_STORE_ACTIONS=1
        ${OUT}/airgpurun ${OUT}
    OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc)
message("${out}${err}")
if(out MATCHES "SKIP: ")
    return()
endif()
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "the Metal device and the interpreters differ")
endif()
