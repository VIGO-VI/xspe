# SPDX-License-Identifier: GPL-3.0-or-later
# The Orbis area (src/sys/orbis, shared by ps4 and ps5), in any build:
# - orbis_nid_regen: the committed table src/sys/orbis/gen/nids.lisp against a fresh run of tools/onidgen on
#   the AnyPS5 and KytyPS5 trees XSPE_ANYPS5_DIR and XSPE_KYTY_DIR name (XSPE_REGEN, cmake/orbis.cmake)
if(XSPE_REGEN AND XSPE_ONIDGEN)
    add_test(NAME orbis_nid_regen
        COMMAND ${CMAKE_COMMAND} "-DCMD=${XSPE_ONIDGEN};--out;@OUT@"
            -DOUT=${CMAKE_CURRENT_BINARY_DIR}/onidgen/nids.lisp -DREF=${XSPE_ORBIS_NIDS_LISP}
            -P ${PROJECT_SOURCE_DIR}/tests/regenfile.cmake)
endif()
