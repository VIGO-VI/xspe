# SPDX-License-Identifier: GPL-3.0-or-later
# The CDC 6000 / Cyber 170 mainframe (src/sys/cyber) with the Cyber 175's model
# (src/sys/cy175/model.lisp), lowered and run in any build: a deadstart whose panel
# program writes on the console (dstart.lisp); a PP program on the status and control
# register (scr.lisp). The deadstart tape of an OS is not in
# git; src/sys/cyber/README.md runs the machine's binary on one.
xspe_cdc12_files(cyber_pp "pp170" OFF)
xspe_cdc60_files(cyber_cp "cyber175" ON)
set(cyber_s ${PROJECT_SOURCE_DIR}/src/sys/cyber)
xspe_lower_test(cyber_dstart ${XSPE_CORE} ${XSPE_LIB} ${cyber_pp} ${cyber_cp}
    ${cyber_s}/package.lisp ${PROJECT_SOURCE_DIR}/src/sys/cy175/model.lisp ${cyber_s}/chan.lisp
    ${cyber_s}/console.lisp ${cyber_s}/mt679.lisp ${cyber_s}/dd844.lisp ${cyber_s}/dstart.lisp
    ${cyber_s}/loop.lisp ${cyber_s}/scr.lisp ${CMAKE_CURRENT_LIST_DIR}/dstart.lisp)
xspe_lower_test(cyber_scr ${XSPE_CORE} ${XSPE_LIB} ${cyber_pp} ${cyber_cp}
    ${cyber_s}/package.lisp ${PROJECT_SOURCE_DIR}/src/sys/cy175/model.lisp ${cyber_s}/chan.lisp
    ${cyber_s}/console.lisp ${cyber_s}/mt679.lisp ${cyber_s}/dd844.lisp ${cyber_s}/dstart.lisp
    ${cyber_s}/loop.lisp ${cyber_s}/scr.lisp ${CMAKE_CURRENT_LIST_DIR}/scr.lisp)
