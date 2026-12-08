# SPDX-License-Identifier: GPL-3.0-or-later
# ACPI tables and AML, parsed and generated, and the fw_cfg table loader (README.md), in load order. Not in every
# build: src/files.cmake keeps the list in XSPE_ACPI, for the machines, tools and tests that use it.
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${CMAKE_CURRENT_LIST_DIR}/out.lisp
    ${CMAKE_CURRENT_LIST_DIR}/option.lisp
    ${CMAKE_CURRENT_LIST_DIR}/layout.lisp
    ${CMAKE_CURRENT_LIST_DIR}/tables.lisp
    ${CMAKE_CURRENT_LIST_DIR}/sexp.lisp
    ${CMAKE_CURRENT_LIST_DIR}/amlop.lisp
    ${CMAKE_CURRENT_LIST_DIR}/aml.lisp
    ${CMAKE_CURRENT_LIST_DIR}/amldec.lisp
    ${CMAKE_CURRENT_LIST_DIR}/amlenc.lisp
    ${CMAKE_CURRENT_LIST_DIR}/res.lisp
    ${CMAKE_CURRENT_LIST_DIR}/asl.lisp
    ${CMAKE_CURRENT_LIST_DIR}/lform.lisp
    ${CMAKE_CURRENT_LIST_DIR}/form.lisp
    ${CMAKE_CURRENT_LIST_DIR}/aslread.lisp
    ${CMAKE_CURRENT_LIST_DIR}/loader.lisp
    ${CMAKE_CURRENT_LIST_DIR}/input.lisp
    ${CMAKE_CURRENT_LIST_DIR}/dump.lisp
    ${CMAKE_CURRENT_LIST_DIR}/check.lisp)
