# SPDX-License-Identifier: GPL-3.0-or-later
# The flattened devicetree (README.md): the blob and the source, read and written, and a machine's builder, in
# load order. Not in every build: src/files.cmake keeps the list in XSPE_FDT, for the machines, the tools
# (tools/fdt) and the tests that use it.
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${CMAKE_CURRENT_LIST_DIR}/tree.lisp
    ${CMAKE_CURRENT_LIST_DIR}/out.lisp
    ${CMAKE_CURRENT_LIST_DIR}/dtb.lisp
    ${CMAKE_CURRENT_LIST_DIR}/dtsout.lisp
    ${CMAKE_CURRENT_LIST_DIR}/dts.lisp
    ${CMAKE_CURRENT_LIST_DIR}/build.lisp)
