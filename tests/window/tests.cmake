# SPDX-License-Identifier: GPL-3.0-or-later
# The abstract window state (src/lib/window.lisp, tools/ctil/resolute/window; docs/window.md).
set(window_t ${CMAKE_CURRENT_LIST_DIR})
set(window_rt ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/window)
# its transitions: one script evaluated on the reference bodies and lowered onto window.c's none back end, one golden
xspe_eval_test(window_state ${XSPE_CORE} ${XSPE_LIB} ${window_t}/state.lisp ${window_t}/run.lisp)
xspe_lower_test(window_state ${XSPE_CORE} ${XSPE_LIB} ${window_t}/state.lisp)
# the back ends against real window systems (backend.c): x11_xcb on an Xvfb of its own, sdl3 on SDL's offscreen
# driver; one window, and two as a multiplexing build has them. Vulkan's surface on lavapipe only. Each says
# "skipped" without its window system (no Xvfb, no SDL 3)
set(window_lvp /usr/local/share/vulkan/icd.d/lvp_icd.x86_64.json)
set(window_backends)
if(XSPE_HOST_AVAIL_XSPE_WINDOW_HOST_x11_xcb)
    list(APPEND window_backends x11_xcb)
endif()
if(XSPE_HOST_AVAIL_XSPE_WINDOW_HOST_sdl3)
    list(APPEND window_backends sdl3)
endif()
get_filename_component(window_sdllib "${XSPE_SDL3_LIBRARY}" DIRECTORY)
foreach(host ${window_backends})
    foreach(n 1 2)
        add_test(NAME window_${host}_${n}
            COMMAND ${CMAKE_COMMAND} ${XSPE_CC_ARG} -DRT=${PROJECT_SOURCE_DIR}/tools/ctil/resolute -DT=${window_t}
                -DOUT=${CMAKE_CURRENT_BINARY_DIR}/window -DHOST=${host} -DN=${n} -DVKINC=${XSPE_VULKAN_INCLUDE}
                -DVKLIB=${XSPE_VULKAN_LIB} -DLVP=${window_lvp} -DSDLINC=${XSPE_SDL3_INCLUDE} -DSDLLIB=${window_sdllib}
                -P ${window_t}/backend.cmake)
        set_tests_properties(window_${host}_${n} PROPERTIES SKIP_REGULAR_EXPRESSION "skipped" RUN_SERIAL TRUE)
    endforeach()
endforeach()
