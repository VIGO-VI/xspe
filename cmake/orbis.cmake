# SPDX-License-Identifier: GPL-3.0-or-later
# The Orbis libraries' functions (PS4, PS5), made from other projects' trees and committed (docs/design.md,
# "Tables of another project"); facts only, names and NIDs (docs/refs.md [ANYPS5], [KYTYPS5]):
#   src/sys/orbis/gen/nids.lisp   every library function by NID (tools/onidgen), from AnyPS5's core/libs/prx
#                                 headers and KytyPS5's src/libs LIB_NAME/LIB_FUNC tables
# No build loads it: it is the universe the HLE is counted against. Made again only on request: with
# -DXSPE_REGEN=ON, -DXSPE_ANYPS5_DIR=<an AnyPS5 checkout> and -DXSPE_KYTY_DIR=<a KytyPS5 checkout>, the target
# orbis_nid_gen rewrites it and the test orbis_nid_regen (tests/sys/orbis/tests.cmake) checks it.
set(XSPE_ANYPS5_DIR "" CACHE PATH "an AnyPS5 checkout: with XSPE_REGEN, an input of src/sys/orbis/gen/nids.lisp")
set(XSPE_KYTY_DIR "" CACHE PATH "a KytyPS5 checkout: with XSPE_REGEN, an input of src/sys/orbis/gen/nids.lisp")
set(XSPE_ORBIS_NIDS_LISP ${PROJECT_SOURCE_DIR}/src/sys/orbis/gen/nids.lisp)
if(XSPE_REGEN AND XSPE_ANYPS5_DIR AND XSPE_KYTY_DIR)
    find_package(Python3 COMPONENTS Interpreter REQUIRED)
    if(NOT EXISTS ${XSPE_ANYPS5_DIR}/core/libs/prx OR NOT EXISTS ${XSPE_KYTY_DIR}/src/libs)
        message(FATAL_ERROR "XSPE_ANYPS5_DIR=${XSPE_ANYPS5_DIR}, XSPE_KYTY_DIR=${XSPE_KYTY_DIR}: no core/libs/prx or src/libs")
    endif()
    set(XSPE_ONIDGEN ${Python3_EXECUTABLE} -B ${PROJECT_SOURCE_DIR}/tools/onidgen/onidgen.py
        --anyps5 ${XSPE_ANYPS5_DIR} --kyty ${XSPE_KYTY_DIR} CACHE INTERNAL "")
    add_custom_target(orbis_nid_gen
        COMMAND ${XSPE_ONIDGEN} --out ${XSPE_ORBIS_NIDS_LISP}
        COMMENT "onidgen: src/sys/orbis/gen/nids.lisp from AnyPS5's and KytyPS5's library tables"
        VERBATIM)
else()
    unset(XSPE_ONIDGEN CACHE)
endif()
