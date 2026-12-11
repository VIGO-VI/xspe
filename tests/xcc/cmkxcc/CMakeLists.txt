# SPDX-License-Identifier: GPL-3.0-or-later
# A project that cmake/xcc.cmake builds with xcc (tests/xcc/cmkxcc.cmake): C99 required, a definition, an include
# directory, the flags of a kit's compile and a check of a flag, into objects of xcc -c.
cmake_minimum_required(VERSION 3.20)
project(cmkxcc C)
set(CMAKE_C_STANDARD 99)
set(CMAKE_C_STANDARD_REQUIRED ON)
include(CheckCCompilerFlag)
check_c_compiler_flag(-ffp-contract=off CMKXCC_FP_OK)
if(NOT CMKXCC_FP_OK)
    message(FATAL_ERROR "xcc does not take -ffp-contract=off")
endif()
add_library(cmkxcc OBJECT ${CMKXCC_SRC}/ccline.c)
target_include_directories(cmkxcc PRIVATE ${CMKXCC_SRC}/inc)
target_compile_definitions(cmkxcc PRIVATE CCLINE_A=5)
target_compile_options(cmkxcc PRIVATE -ffp-contract=off -O2 -Wall -Wextra -Wno-unused-parameter)
