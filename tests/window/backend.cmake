# SPDX-License-Identifier: GPL-3.0-or-later
# A window back end against a real window system (backend.c): compiled as a build with that window host compiles
# it, then run; x11_xcb on an Xvfb of its own (xvfb.sh, never the user's display), sdl3 on SDL's offscreen driver.
# Vulkan's surface is checked on lavapipe (LVP, its ICD) when VKINC is given. "skipped" when there is no display.
# cmake -DCC=... -DRT=<resolute dir> -DT=<tests/window> -DOUT=dir -DHOST=x11_xcb|sdl3 -DN=1|2
#       [-DVKINC=... -DVKLIB=... -DLVP=icd.json] [-DSDLINC=... -DSDLLIB=...] -P backend.cmake
file(MAKE_DIRECTORY ${OUT})
set(defs -DCTIL_PREFIX=t_ "-DCTIL_WINDOW_HOST=\"${HOST}\"" -DCTIL_WIN_N=${N})
set(inc -I${RT}/common -I${RT}/window)
set(libs)
set(env)
if(HOST STREQUAL "x11_xcb")
    list(APPEND defs -DCTIL_WINDOW_X11_XCB -DCTIL_WINDOW_X11 -DCTIL_HAVE_XCB_RANDR -DCTIL_HAVE_XCB_RENDER)
    set(srcs ${RT}/window/winx11.c)
    list(APPEND inc -I/usr/local/include)
    set(libs -L/usr/local/lib -lxcb -lxcb-shm -lxcb-randr -lxcb-render)
    set(run sh ${T}/xvfb.sh ${OUT})
elseif(HOST STREQUAL "sdl3")
    list(APPEND defs -DCTIL_WINDOW_SDL3 -DCTIL_WINDOW_SDL -DCTIL_HAVE_SDL3)
    set(srcs ${RT}/window/winsdl.c ${RT}/sdl3/sdl3.c)
    list(APPEND inc -I${RT}/sdl3 -I${SDLINC})
    set(libs -L${SDLLIB} -lSDL3 -Wl,-rpath,${SDLLIB} -lm -pthread)
    # SDL's offscreen driver: windows with no display, Vulkan through VK_EXT_headless_surface
    set(run ${CMAKE_COMMAND} -E env SDL_VIDEODRIVER=offscreen)
else()
    message(FATAL_ERROR "backend.cmake: HOST=${HOST}: x11_xcb or sdl3")
endif()
if(VKINC AND VKLIB AND LVP AND EXISTS ${LVP})
    list(APPEND defs -DCTIL_TEST_VK)
    list(APPEND inc -I${VKINC})
    list(APPEND libs ${VKLIB})
    # lavapipe only: never the desktop's GPU
    set(run ${CMAKE_COMMAND} -E env VK_DRIVER_FILES=${LVP} VK_ICD_FILENAMES=${LVP} ${run})
else()
    list(APPEND defs -DCTIL_WINDOW_NO_VULKAN -DCTIL_SDL3_NO_VULKAN)
endif()
execute_process(COMMAND ${CC} -std=c99 -O1 -Wall -Wextra -Werror ${defs} ${inc} ${T}/backend.c ${RT}/window/window.c
        ${srcs} ${libs} -o ${OUT}/backend_${HOST}_${N}
    ERROR_VARIABLE err RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "backend.c on ${HOST}: ${err}")
endif()
execute_process(COMMAND ${run} ${OUT}/backend_${HOST}_${N}
    OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc TIMEOUT 120)
message("${out}${err}")
if(rc EQUAL 77 OR "${out}" MATCHES "^skipped")
    message("skipped (${HOST})")
elseif(NOT rc EQUAL 0)
    message(FATAL_ERROR "the ${HOST} back end, ${N} window(s): exit ${rc}")
endif()
