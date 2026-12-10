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
# - orbis_hookdecl: the syntax check of the HLE declarations (hookdecl.cmake): every file of the machine read and
#   expanded by ctil with no kit, and the declarations that tools/ipclist collects all in ctil's table
if(XSPE_MACHINE STREQUAL "ps4" OR XSPE_MACHINE STREQUAL "ps5")
    find_program(XSPE_PYTHON3 python3)
    set(orbis_hle_dirs ${PROJECT_SOURCE_DIR}/src/sys/orbis/hle)
    if(XSPE_MACHINE STREQUAL "ps5")
        list(APPEND orbis_hle_dirs ${PROJECT_SOURCE_DIR}/src/sys/ps5/hle)
    endif()
    # the machine's files without the recompiler's, whose plans are searched as they load
    set(orbis_hookdecl_in ${XSPE_LISP})
    list(FILTER orbis_hookdecl_in EXCLUDE REGEX "/src/rec/|/src/isel/(recplans|synth|stoke|search|egraph)")
    add_test(NAME orbis_hookdecl
        COMMAND ${CMAKE_COMMAND} -DCTIL=$<TARGET_FILE:ctil> -DPYTHON=${XSPE_PYTHON3}
            -DIPCLIST=${PROJECT_SOURCE_DIR}/tools/ipclist/ipclist.py "-DDIR=${orbis_hle_dirs}"
            "-DINPUT=${orbis_hookdecl_in};${CMAKE_CURRENT_LIST_DIR}/hookdecl.lisp"
            -DOUT=${CMAKE_CURRENT_BINARY_DIR} -P ${CMAKE_CURRENT_LIST_DIR}/hookdecl.cmake)
    set_tests_properties(orbis_hookdecl PROPERTIES PASS_REGULAR_EXPRESSION "PASS")
endif()
