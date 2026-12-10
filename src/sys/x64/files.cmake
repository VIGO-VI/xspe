# SPDX-License-Identifier: GPL-3.0-or-later
# An x86-64 guest run by the interpreter (README.md), in load order: what the
# machines that use it share. The machine's parameters (XSPE_X64_PARAMS, its
# machine.cmake) come right after the package.
if(NOT XSPE_X64_PARAMS)
    message(FATAL_ERROR "src/sys/x64: the machine sets no XSPE_X64_PARAMS")
endif()
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${XSPE_X64_PARAMS}
    ${CMAKE_CURRENT_LIST_DIR}/cpu.lisp
    ${CMAKE_CURRENT_LIST_DIR}/pe.lisp)
