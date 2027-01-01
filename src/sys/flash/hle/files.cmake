# SPDX-License-Identifier: GPL-3.0-or-later
# Flash Player's HLE builtins (src/sys/flash/machine.cmake's XSPE_MACHINE_HLE_AREAS).
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/cls.lisp
    ${CMAKE_CURRENT_LIST_DIR}/../gen/api.lisp
    ${CMAKE_CURRENT_LIST_DIR}/listen.lisp
    ${CMAKE_CURRENT_LIST_DIR}/flash.lisp
    ${CMAKE_CURRENT_LIST_DIR}/nat.lisp
    ${CMAKE_CURRENT_LIST_DIR}/event.lisp
    ${CMAKE_CURRENT_LIST_DIR}/date.lisp
    ${CMAKE_CURRENT_LIST_DIR}/scene.lisp
    ${CMAKE_CURRENT_LIST_DIR}/sys.lisp
    ${CMAKE_CURRENT_LIST_DIR}/tree.lisp
    ${CMAKE_CURRENT_LIST_DIR}/button.lisp
    ${CMAKE_CURRENT_LIST_DIR}/mouse.lisp
    ${CMAKE_CURRENT_LIST_DIR}/symbits.lisp
    ${CMAKE_CURRENT_LIST_DIR}/num.lisp
    ${CMAKE_CURRENT_LIST_DIR}/e4x.lisp
    ${CMAKE_CURRENT_LIST_DIR}/qname.lisp
    ${CMAKE_CURRENT_LIST_DIR}/xml.lisp
    ${CMAKE_CURRENT_LIST_DIR}/dtype.lisp
    ${CMAKE_CURRENT_LIST_DIR}/json.lisp
    ${CMAKE_CURRENT_LIST_DIR}/geom3d.lisp
    ${CMAKE_CURRENT_LIST_DIR}/ctx3d.lisp
    ${CMAKE_CURRENT_LIST_DIR}/ras3d.lisp
    ${CMAKE_CURRENT_LIST_DIR}/atf.lisp
    ${CMAKE_CURRENT_LIST_DIR}/bdbits.lisp
    ${CMAKE_CURRENT_LIST_DIR}/props.lisp
    ${CMAKE_CURRENT_LIST_DIR}/array.lisp
    ${CMAKE_CURRENT_LIST_DIR}/amf.lisp
    ${CMAKE_CURRENT_LIST_DIR}/amf0.lisp
    ${CMAKE_CURRENT_LIST_DIR}/shared.lisp
    ${CMAKE_CURRENT_LIST_DIR}/swfavm1.lisp
    ${CMAKE_CURRENT_LIST_DIR}/loadswf.lisp
    ${CMAKE_CURRENT_LIST_DIR}/loader.lisp
    ${CMAKE_CURRENT_LIST_DIR}/regex.lisp
    ${CMAKE_CURRENT_LIST_DIR}/netvid.lisp
    ${CMAKE_CURRENT_LIST_DIR}/roots.lisp)
