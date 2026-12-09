# SPDX-License-Identifier: GPL-3.0-or-later
# The wayland_raw window back end (wayland.c) against a Wayland server of the test's own, a child on a socketpair
# (WAYLAND_SOCKET): never the session's compositor, no socket path, WAYLAND_DISPLAY unset for the run.
# WINS: the windows (CTIL_WIN_N): 1, or 2 for the multiplexer's case as well.
# cmake -DCC=... -DRT=<resolute dir> -DT=<tests/window> -DOUT=dir [-DWINS=1|2] -P wayland.cmake
if(NOT WINS)
    set(WINS 1)
endif()
set(dir ${OUT}/wayland_raw_${WINS})
file(MAKE_DIRECTORY ${dir})
execute_process(COMMAND ${CC} -std=c99 -O1 -Wall -Wextra -Werror -DCTIL_PREFIX=t_ -DCTIL_WINDOW_WAYLAND -DCTIL_WIN_N=${WINS}
        -DCTIL_WINDOW_NO_VULKAN -I${RT}/common -I${RT}/window ${T}/wayland.c ${RT}/window/window.c
        ${RT}/window/winwlraw.c -o ${dir}/wayland
    ERROR_VARIABLE err RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "wayland.c: ${err}")
endif()
execute_process(COMMAND ${CMAKE_COMMAND} -E env --unset=WAYLAND_DISPLAY --unset=WAYLAND_SOCKET
        ${dir}/wayland
    OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc TIMEOUT 60)
message("${out}${err}")
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "the wayland_raw back end: exit ${rc}")
endif()
