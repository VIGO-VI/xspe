# SPDX-License-Identifier: GPL-3.0-or-later
# The Flash machine's own tests (src/sys/flash).
set(flash_t ${CMAKE_CURRENT_LIST_DIR})
set(flash_saved ${XSPE_LISP})
set(XSPE_LISP)
include(${PROJECT_SOURCE_DIR}/src/sys/flash/files.cmake)
include(${PROJECT_SOURCE_DIR}/src/sys/flash/hle/files.cmake)
set(flash_vm ${XSPE_LISP})
set(XSPE_LISP ${flash_saved})

# the character dictionary, the display list and the timeline
xspe_eval_test(flash_movie ${XSPE_CORE} ${XSPE_LIB} ${XSPE_AVM1} ${XSPE_AVM2} ${XSPE_AGAL} ${flash_vm}
    ${PROJECT_SOURCE_DIR}/tests/isa/avm2/apiabc.lisp ${flash_t}/display.lisp ${flash_t}/run.lisp)

# the AVM2 display tree, and how curves, lines, static text and images draw. The Lisp media layer
# decodes the JPEG images, since the reference decoder has no picture of its own
set(flash_media ${PROJECT_SOURCE_DIR}/tests/lower/medialisp.lisp)
xspe_eval_test(flash_tree ${XSPE_CORE} ${flash_media} ${XSPE_LIB} ${XSPE_AVM1} ${XSPE_AVM2} ${XSPE_AGAL} ${flash_vm}
    ${PROJECT_SOURCE_DIR}/tests/isa/avm2/apiabc.lisp ${flash_t}/tree.lisp ${flash_t}/treerun.lisp)
# the compiled form stops on a value out of its type's range, which the evaluator lets pass
xspe_lower_test(flash_tree ${XSPE_CORE} ${flash_media} ${XSPE_LIB} ${XSPE_AVM1} ${XSPE_AVM2} ${XSPE_AGAL} ${flash_vm}
    ${PROJECT_SOURCE_DIR}/tests/isa/avm2/apiabc.lisp ${flash_t}/tree.lisp ${flash_t}/treemain.lisp)

# what a script reads from the Flash API
xspe_eval_test(flash_facts ${XSPE_CORE} ${XSPE_LIB} ${XSPE_AVM1} ${XSPE_AVM2} ${XSPE_AGAL} ${flash_vm}
    ${PROJECT_SOURCE_DIR}/tests/isa/avm2/apiabc.lisp ${flash_t}/tree.lisp ${flash_t}/facts.lisp ${flash_t}/factrun.lisp)

# a script that makes more garbage than the heap has room. Compiled, since it clears more than 1 GB
xspe_lower_test(flash_heap ${XSPE_CORE} ${XSPE_LIB} ${XSPE_AVM1} ${XSPE_AVM2} ${XSPE_AGAL} ${flash_vm}
    ${PROJECT_SOURCE_DIR}/tests/isa/avm2/apiabc.lisp ${flash_t}/tree.lisp ${flash_t}/facts.lisp ${flash_t}/heap.lisp)

# the collector finds its roots in a list of the globals, which must be the current one
find_package(Python3 COMPONENTS Interpreter QUIET)
if(Python3_FOUND)
    add_test(NAME flash_globals COMMAND ${Python3_EXECUTABLE} ${PROJECT_SOURCE_DIR}/tools/flashgen/globals.py --check)
endif()
