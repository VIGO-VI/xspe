# SPDX-License-Identifier: GPL-3.0-or-later
# keypad.cmake: cmake -DCTIL=<ctil> "-DINPUT=<core;lib;hidkeys.lisp;keypad.lisp>" -DOUT=<header> -P keypad.cmake
execute_process(COMMAND ${CTIL} --eval ${INPUT} OUTPUT_FILE ${OUT}.tmp RESULT_VARIABLE rc ERROR_VARIABLE err)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "the keyboard's pad table (tools/hidgen/keypad.lisp): ${err}")
endif()
file(RENAME ${OUT}.tmp ${OUT})
