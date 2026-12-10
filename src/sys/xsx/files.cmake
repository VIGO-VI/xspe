# SPDX-License-Identifier: GPL-3.0-or-later
# The Xbox Series X|S machine (README.md), after the shared x86-64 area
# (src/sys/x64): the package, the memory map, the PE32+ loader, the start.
# The entry (main.lisp) is XSPE_MACHINE_MAIN.
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${CMAKE_CURRENT_LIST_DIR}/layout.lisp
    ${CMAKE_CURRENT_LIST_DIR}/pe.lisp
    ${CMAKE_CURRENT_LIST_DIR}/boot.lisp)
