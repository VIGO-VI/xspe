# SPDX-License-Identifier: GPL-3.0-or-later
# tools/gui/tests/relpath.cmake: file(RELATIVE_PATH) of the GUI's CMake reader (cmk.c) against CMake's, which
# cmake/vkdevice.cmake uses. relpath.txt is what cmake 4.5.1 prints for this script
# (`cmake -P relpath.cmake 2> relpath.txt`); `make check` runs it with the GUI.
foreach(pair
        "/a/b|/a/b/c/d.h" "/a/b|/a/b" "/a/b|/a" "/a/b|/" "/a/b/c|/a/x/y" "/a/bc|/a/b/c" "/a/b|/a/bc"
        "/src|/src/tools/ctil/resolute/vulkan/bans.h" "/src/x|/other/bans.h" "/|/a/b" "/a/b/|/a/b/c"
        "/a/b|/a/b/" "/a//b|/a/b/c")
    string(REPLACE "|" ";" p "${pair}")
    list(GET p 0 dir)
    list(GET p 1 file)
    file(RELATIVE_PATH r "${dir}" "${file}")
    message("[${dir}] [${file}] -> [${r}]")
endforeach()
