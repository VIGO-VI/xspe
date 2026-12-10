# SPDX-License-Identifier: GPL-3.0-or-later
# The PS3 (src/sys/ps3), in any build:
# - ps3_funcs_regen: the committed table src/sys/ps3/gen/funcs.lisp against a fresh run of tools/p3fngen on the
#   RPCS3 tree XSPE_RPCS3_DIR names (XSPE_REGEN, cmake/ps3.cmake)
if(XSPE_REGEN AND XSPE_P3FNGEN)
    add_test(NAME ps3_funcs_regen
        COMMAND ${CMAKE_COMMAND} "-DCMD=${XSPE_P3FNGEN};--out;@OUT@"
            -DOUT=${CMAKE_CURRENT_BINARY_DIR}/p3fngen/funcs.lisp -DREF=${XSPE_PS3_FUNCS_LISP}
            -P ${PROJECT_SOURCE_DIR}/tests/regenfile.cmake)
endif()
