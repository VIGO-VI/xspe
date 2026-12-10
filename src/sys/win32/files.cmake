# SPDX-License-Identifier: GPL-3.0-or-later
# The Windows DLLs as virtual shared libraries (README.md), an area a machine names in its
# XSPE_MACHINE_HLE_AREAS: the package, the forms, then one file a DLL (dll/files.cmake, made by
# tools/winspec with the files).
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${CMAKE_CURRENT_LIST_DIR}/win32.lisp)
include(${CMAKE_CURRENT_LIST_DIR}/dll/files.cmake)
