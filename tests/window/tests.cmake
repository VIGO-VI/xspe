# SPDX-License-Identifier: GPL-3.0-or-later
# The abstract window state (src/lib/window.lisp, tools/ctil/resolute/window; docs/window.md).
set(window_t ${CMAKE_CURRENT_LIST_DIR})
set(window_rt ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/window)
# its transitions: one script evaluated on the reference bodies and lowered onto window.c's none back end, one golden
xspe_eval_test(window_state ${XSPE_CORE} ${XSPE_LIB} ${window_t}/state.lisp ${window_t}/run.lisp)
xspe_lower_test(window_state ${XSPE_CORE} ${XSPE_LIB} ${window_rt}/window.h ${window_rt}/window.c ${window_t}/state.lisp)
