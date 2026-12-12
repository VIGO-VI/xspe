# SPDX-License-Identifier: GPL-3.0-or-later
# buildgen.cmake: one file of a tools/isagen generator, written by ctil --eval (a build-time header, or a table a test compares
# with its committed copy).
# cmake -DCTIL=<ctil> "-DINPUT=<core;lib;...;generator.lisp>" -DOUT=<file> -P buildgen.cmake
# (INPUT's files apart by ; or |, the second where the command is itself in a list)
# ctil's options from the test (-DCTIL_OPTS=@<file>, tests/CMakeLists.txt): ctil reads no environment variable
if(CTIL_OPTS)
    list(APPEND CTIL ${CTIL_OPTS})
endif()
string(REPLACE "|" ";" INPUT "${INPUT}")
execute_process(COMMAND ${CTIL} --eval ${INPUT} OUTPUT_FILE ${OUT}.tmp RESULT_VARIABLE rc ERROR_VARIABLE err)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "tools/isagen: ${INPUT}: ${err}")
endif()
file(RENAME ${OUT}.tmp ${OUT})
