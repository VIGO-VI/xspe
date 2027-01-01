# SPDX-License-Identifier: GPL-3.0-or-later
# The Flash Player machine (src/sys/flash): SWF loader, AVM1/AVM2 runtime, HLE hooks.
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${CMAKE_CURRENT_LIST_DIR}/link.lisp
    ${CMAKE_CURRENT_LIST_DIR}/movie.lisp
    ${CMAKE_CURRENT_LIST_DIR}/shape.lisp
    ${CMAKE_CURRENT_LIST_DIR}/draw.lisp
    ${CMAKE_CURRENT_LIST_DIR}/bitmap.lisp
    ${CMAKE_CURRENT_LIST_DIR}/font.lisp
    ${CMAKE_CURRENT_LIST_DIR}/sound.lisp
    ${CMAKE_CURRENT_LIST_DIR}/video.lisp
    ${CMAKE_CURRENT_LIST_DIR}/vm2.lisp
    ${CMAKE_CURRENT_LIST_DIR}/input.lisp
    ${CMAKE_CURRENT_LIST_DIR}/rt.lisp
    ${CMAKE_CURRENT_LIST_DIR}/gen/globals.lisp
    ${CMAKE_CURRENT_LIST_DIR}/gc.lisp)
