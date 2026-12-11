# SPDX-License-Identifier: GPL-3.0-or-later
# check_include_file(<header> <var>) for tools/gui, which has no CMake modules of its own: cmake/kit.cmake includes
# CMake's CheckIncludeFile, and the GUI's reader of the CMake language finds this one first (tools/gui/README.md).
# As CMake's: <var> is 1 when the C compiler compiles a program that includes <header>, and the answer is cached.
function(check_include_file header var)
    if(DEFINED CACHE{${var}})
        return()
    endif()
    file(WRITE ${CMAKE_BINARY_DIR}/gui/inccheck.c "#include <${header}>\nint main(void) { return 0; }\n")
    execute_process(COMMAND ${CMAKE_C_COMPILER} -c ${CMAKE_BINARY_DIR}/gui/inccheck.c
        -o ${CMAKE_BINARY_DIR}/gui/inccheck.o RESULT_VARIABLE rc OUTPUT_QUIET ERROR_QUIET)
    if(rc EQUAL 0)
        set(${var} 1 CACHE INTERNAL "check_include_file(${header})")
    else()
        set(${var} "" CACHE INTERNAL "check_include_file(${header})")
    endif()
endfunction()
