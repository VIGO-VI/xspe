# SPDX-License-Identifier: GPL-3.0-or-later
# gen.cmake: a file of tools/mediagen written by ctil --eval to a file.
# cmake -DCTIL=<ctil> "-DINPUT=<core;lib;...;generator.lisp>" -DOUT=<file> -P gen.cmake
# (INPUT's files apart by ; or |, the second where the command is itself in a list)
# ctil's options from the test (-DCTIL_OPTS=@<file>, tests/CMakeLists.txt): ctil reads no environment variable
if(CTIL_OPTS)
    list(APPEND CTIL ${CTIL_OPTS})
endif()
string(REPLACE "|" ";" INPUT "${INPUT}")
execute_process(COMMAND ${CTIL} --eval ${INPUT} OUTPUT_FILE ${OUT}.tmp RESULT_VARIABLE rc ERROR_VARIABLE err)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "tools/mediagen: ${INPUT}: ${err}")
endif()
file(RENAME ${OUT}.tmp ${OUT})
