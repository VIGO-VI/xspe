# SPDX-License-Identifier: GPL-3.0-or-later
# The abstract window state (src/lib/window.lisp, tools/ctil/resolute/window; docs/window.md).
set(window_t ${CMAKE_CURRENT_LIST_DIR})
set(window_rt ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/window)
# its transitions: one script evaluated on the reference bodies and lowered onto window.c's none back end, one golden
xspe_eval_test(window_state ${XSPE_CORE} ${XSPE_LIB} ${window_t}/state.lisp ${window_t}/run.lisp)
xspe_lower_test(window_state ${XSPE_CORE} ${XSPE_LIB} ${window_t}/state.lisp)
# the back ends against real window systems (backend.c): the X11 ones (x11_raw, x11_xcb, x11_xlib) on an Xvfb of
# their own, sdl3 on SDL's offscreen driver; one window, and two as a multiplexing build has them. Vulkan's surface
# on lavapipe only. Each says "skipped" without its window system (no Xvfb, no SDL 3). The X11 ones run with the
# facts asked at run time (the window build model dynamic, as CI builds); window_<host>_probe_* bake them from a
# probe of an Xvfb first (native), and window_x11_raw_probe_mismatch must be refused at connect
set(window_lvp /usr/local/share/vulkan/icd.d/lvp_icd.x86_64.json)
set(window_backends)
foreach(h x11_raw x11_xcb x11_xlib)
    if(XSPE_HOST_AVAIL_XSPE_WINDOW_HOST_${h})
        list(APPEND window_backends ${h})
    endif()
endforeach()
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
foreach(host ${window_backends})
    if(host MATCHES "^x11_")
        foreach(p ON MISMATCH)
            if(p STREQUAL "MISMATCH" AND NOT host STREQUAL "x11_raw")
                continue()
            endif()
            string(TOLOWER ${p} pl)
            if(p STREQUAL "ON")
                set(pl 1)
            endif()
            add_test(NAME window_${host}_probe_${pl}
                COMMAND ${CMAKE_COMMAND} ${XSPE_CC_ARG} -DRT=${PROJECT_SOURCE_DIR}/tools/ctil/resolute -DT=${window_t}
                    -DOUT=${CMAKE_CURRENT_BINARY_DIR}/window -DHOST=${host} -DN=1 -DPROBE=${p}
                    -DVKINC=${XSPE_VULKAN_INCLUDE} -DVKLIB=${XSPE_VULKAN_LIB} -DLVP=${window_lvp}
                    -P ${window_t}/backend.cmake)
            if(p STREQUAL "ON")
                set_tests_properties(window_${host}_probe_${pl} PROPERTIES SKIP_REGULAR_EXPRESSION "skipped"
                    RUN_SERIAL TRUE)
            else()
                # its back end says "skipped" (no display it will take): refused is the pass, the script checks it
                set_tests_properties(window_${host}_probe_${pl} PROPERTIES RUN_SERIAL TRUE)
            endif()
        endforeach()
    endif()
endforeach()
