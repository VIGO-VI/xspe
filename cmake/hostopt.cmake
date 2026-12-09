# SPDX-License-Identifier: GPL-3.0-or-later
# TEMPORARY (branch window): a copy of branch hid's xspe_host_option (cmake/switch.cmake there), until hid is on main;
# dropped at the rebase onto it. Defined only when switch.cmake has not defined it.
if(NOT COMMAND xspe_host_option)
# xspe_host_option(<VAR> <default> <doc> ROWS <row>...): a host option of the build (XSPE_INPUT_HOST, ...),
# one value a build, chosen here and never at run time. Every *_HOST option can be declared so. A row is
#   "<name>|<platforms>|<what it is>"          a concrete host: the platforms it builds on (XSPE_PLATFORM, or
#                                              <platform>:<CMAKE_SYSTEM_NAME>), comma separated
#   "<name>|=<cand>,<cand>...|<what it is>"   a generic name, an alias: the first candidate, in the order of
#                                              preference, that builds here and is available
# A concrete host is available unless the caller set XSPE_HOST_AVAIL_<VAR>_<name> OFF before (its library or
# header missing, say). The result: <VAR>_IS, the concrete host built; <VAR>_NAMES, the names; configure says
# what an alias resolved to. A host that cannot build here is refused, never swapped.
function(xspe_host_option var default doc)
    cmake_parse_arguments(ho "" "" "ROWS" ${ARGN})
    set(names)
    foreach(row ${ho_ROWS})
        string(REPLACE "|" ";" row "${row}")
        list(GET row 0 name)
        list(GET row 1 plats)
        list(APPEND names ${name})
        set(kind_${name} concrete)
        if(plats MATCHES "^=")
            string(SUBSTRING "${plats}" 1 -1 plats)
            set(kind_${name} alias)
        endif()
        string(REPLACE "," ";" list_${name} "${plats}")
    endforeach()
    string(REPLACE ";" ", " shown "${names}")
    set(${var} ${default} CACHE STRING "${doc}: ${shown}")
    set_property(CACHE ${var} PROPERTY STRINGS ${names})
    set(want ${${var}})
    if(NOT want IN_LIST names)
        message(FATAL_ERROR "${var}=${want}: one of ${shown}")
    endif()
    # a concrete host builds here when a platform of its row is this one and nothing said it is missing
    foreach(n ${names})
        set(ok_${n} OFF)
        if(kind_${n} STREQUAL "concrete")
            foreach(p ${list_${n}})
                if(p STREQUAL XSPE_PLATFORM OR p STREQUAL "${XSPE_PLATFORM}:${CMAKE_SYSTEM_NAME}")
                    set(ok_${n} ON)
                endif()
            endforeach()
            if(DEFINED XSPE_HOST_AVAIL_${var}_${n} AND NOT XSPE_HOST_AVAIL_${var}_${n})
                set(ok_${n} OFF)
            endif()
        endif()
    endforeach()
    if(kind_${want} STREQUAL "alias")
        set(is "")
        foreach(c ${list_${want}})
            if(NOT is AND ok_${c})
                set(is ${c})
            endif()
        endforeach()
        if(NOT is)
            message(FATAL_ERROR "${var}=${want}: none of its hosts (${list_${want}}) builds here (${XSPE_PLATFORM}, "
                "${CMAKE_SYSTEM_NAME})")
        endif()
        message(STATUS "${var}=${want} resolves to ${is}")
    else()
        if(NOT ok_${want})
            message(FATAL_ERROR "${var}=${want} does not build here (${XSPE_PLATFORM}, ${CMAKE_SYSTEM_NAME}): its "
                "platforms are ${list_${want}}, or what it needs is missing")
        endif()
        set(is ${want})
    endif()
    set(${var}_IS ${is} PARENT_SCOPE)
    set(${var}_NAMES ${names} PARENT_SCOPE)
endfunction()
endif()
