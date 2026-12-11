# SPDX-License-Identifier: GPL-3.0-or-later
# pin.cmake - one field of an entry of cpmfile.json, to the standard output, for tools/dist/dist.sh.
#
#   cmake -DJSON=cpmfile.json -DKEY=android-ndk -DFIELD=version -P tools/dist/pin.cmake
cmake_minimum_required(VERSION 3.19)
foreach(v JSON KEY FIELD)
    if(NOT DEFINED ${v} OR "${${v}}" STREQUAL "")
        message(FATAL_ERROR "pin.cmake: -D${v}=... is missing")
    endif()
endforeach()
file(READ "${JSON}" json)
string(JSON value ERROR_VARIABLE err GET "${json}" ${KEY} ${FIELD})
if(err)
    message(FATAL_ERROR "pin.cmake: cpmfile.json has no ${FIELD} for \"${KEY}\": ${err}")
endif()
execute_process(COMMAND "${CMAKE_COMMAND}" -E echo "${value}")
