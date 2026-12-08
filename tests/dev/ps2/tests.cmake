# SPDX-License-Identifier: GPL-3.0-or-later
# The i8042 and its PS/2 keyboard and mouse (src/dev/ps2), in every build: the files it stands on (src/dev/dev)
# and its own, a controller of the test's own. dev_ps2 evaluates tests/dev/ps2/ps2.lisp; lower_dev_ps2 lowers
# the same file to C and runs it.
set(xspe_ps2_saved ${XSPE_LISP})
set(XSPE_LISP)
include(${PROJECT_SOURCE_DIR}/src/dev/dev/files.cmake)
include(${PROJECT_SOURCE_DIR}/src/dev/ps2/files.cmake)
set(xspe_ps2_files ${XSPE_LISP})
set(XSPE_LISP ${xspe_ps2_saved})
xspe_eval_test(dev_ps2 ${XSPE_CORE} ${XSPE_LIB} ${xspe_ps2_files} ${CMAKE_CURRENT_LIST_DIR}/ps2.lisp
    ${CMAKE_CURRENT_LIST_DIR}/run.lisp)
add_test(NAME lower_dev_ps2
    COMMAND ${CMAKE_COMMAND} -DCTIL=$<TARGET_FILE:ctil> -DPREFIX=${XSPE_PREFIX} ${XSPE_CC_ARG}
        -DRT=${PROJECT_SOURCE_DIR}/tools/ctil/resolute -DOUT=${CMAKE_CURRENT_BINARY_DIR}/lower
        "-DINPUT=${XSPE_CORE};${XSPE_LIB};${xspe_ps2_files};${CMAKE_CURRENT_LIST_DIR}/ps2.lisp"
        -DNAME=dev_ps2 -DEXPECTED=${XSPE_GOLDEN_DIR}/lower_dev_ps2.out ${xspe_golden_args}
        -P ${xspe_tests}/lowcmp.cmake)
set_tests_properties(lower_dev_ps2 PROPERTIES LABELS golden)
