# SPDX-License-Identifier: GPL-3.0-or-later
# xcc.cmake: a toolchain file that makes tools/xcc the C compiler of a CMake build (tools/xcc/README.md, "CMake"),
# the maintainer's choice of a compiler module for xcc over the macros of another compiler.
#   cmake -S SRC -B OUT -DCMAKE_TOOLCHAIN_FILE=<this tree>/cmake/xcc.cmake -DXCC=<an xcc>
# CMake knows a compiler by the macros of CMakeCCompilerId.c ([CMAKE45]), and xcc defines none of another's: so
# the compiler is given here, as forced, with its id XCC, and Compiler/XCC-C.cmake (beside this file) says what its
# flags are. The test of the compiler that CMake makes is not made (CMAKE_C_COMPILER_FORCED): it would link, and the
# link needs cbcaot --exec (L1). A try_compile (check_c_compiler_flag) makes a static library, not a program.
if(NOT XCC)
    message(FATAL_ERROR "cmake/xcc.cmake: give -DXCC=<the path of an xcc>")
endif()
set(CMAKE_C_COMPILER ${XCC})
set(CMAKE_C_COMPILER_ID XCC)
set(CMAKE_C_COMPILER_ID_RUN TRUE)
set(CMAKE_C_COMPILER_FORCED TRUE)
set(CMAKE_C_COMPILER_WORKS TRUE)
set(CMAKE_C_COMPILER_VERSION 0)
# what xcc reads (README.md, "The cc command line"): C99 to C23, C23 when no -std= is given
set(CMAKE_C_STANDARD_COMPUTED_DEFAULT 23)
set(CMAKE_C_STANDARD_DEFAULT 23)
set(CMAKE_C99_COMPILE_FEATURES c_std_99)
set(CMAKE_C11_COMPILE_FEATURES c_std_11)
set(CMAKE_C17_COMPILE_FEATURES c_std_17)
set(CMAKE_C23_COMPILE_FEATURES c_std_23)
set(CMAKE_C_COMPILE_FEATURES c_std_99 c_std_11 c_std_17 c_std_23)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
set(CMAKE_TRY_COMPILE_PLATFORM_VARIABLES XCC)
list(APPEND CMAKE_MODULE_PATH ${CMAKE_CURRENT_LIST_DIR})
