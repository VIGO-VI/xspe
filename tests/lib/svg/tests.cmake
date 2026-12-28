# SPDX-License-Identifier: GPL-3.0-or-later
# Pure-Lisp SVG 1.1/2 static parser and path geometry tests (src/lib/svg).
include(${PROJECT_SOURCE_DIR}/src/lib/svg/files.cmake)
set(lib_svg ${XSPE_CORE} ${XSPE_LIB} ${XSPE_SVG} ${CMAKE_CURRENT_LIST_DIR}/svg.lisp)
xspe_eval_test(lib_svg ${lib_svg} ${PROJECT_SOURCE_DIR}/tests/lib/run.lisp)
xspe_lower_run(lower_lib_svg lib_svg ${lib_svg})
