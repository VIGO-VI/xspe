# SPDX-License-Identifier: GPL-3.0-or-later
# XSPE_SEARCH_CACHE: the folder where a pair's plan search keeps its plans (src/isel/front.lisp,
# PAIR-SEARCH), as CPM_SOURCE_CACHE keeps CPM's sources. Each entry is named by the digest of ctil and of
# everything ctil read before the search (ctil's %INPUT-DIGEST, docs/ctil.md): a build or a test that
# read the same takes the plans from there, and a change to any input is a new entry, searched whole.
#   (empty)        <build>/search-cache: each tree keeps its own
#   /an/abs/path   a folder that trees share (an entry serves the trees whose ctil is the same but for where
#                  its sources are: the same sources, compiler and flags, docs/ctil.md)
#   OFF            nothing kept: every search runs
# Nothing is ever removed from it; delete the folder to empty it.
set(XSPE_SEARCH_CACHE "" CACHE STRING
    "the folder of the plan searches' cache (empty: <build>/search-cache; OFF: none)")
if(XSPE_SEARCH_CACHE STREQUAL "")
    set(xspe_search_cache ${CMAKE_BINARY_DIR}/search-cache)
elseif(XSPE_SEARCH_CACHE STREQUAL "OFF")
    set(xspe_search_cache "")
elseif(IS_ABSOLUTE "${XSPE_SEARCH_CACHE}")
    set(xspe_search_cache ${XSPE_SEARCH_CACHE})
else()
    message(FATAL_ERROR "XSPE_SEARCH_CACHE=${XSPE_SEARCH_CACHE} is neither an absolute path nor OFF "
        "(empty: ${CMAKE_BINARY_DIR}/search-cache)")
endif()
if(xspe_search_cache)
    file(MAKE_DIRECTORY ${xspe_search_cache})
    message(STATUS "the plan searches' cache: ${xspe_search_cache}")
else()
    message(STATUS "the plan searches' cache: OFF (every search runs)")
endif()

# ctil's options of the build, which it reads from no environment variable (docs/ctil.md, "Usage"): a
# response file that each step and test that runs ctil names first, "ctil @<build>/ctil.rsp --eval ...", or
# gives a script as -DCTIL_OPTS=@<build>/ctil.rsp (the scripts add CTIL_OPTS to CTIL). ctil.rsp has the
# search cache (--set search-cache=DIR; none when OFF); ctilw.rsp also the build's workers (--workers
# XSPE_CTIL_WORKERS), for the steps and tests that search in them
set(xspe_ctil_rsp ${CMAKE_BINARY_DIR}/ctil.rsp)
set(xspe_ctilw_rsp ${CMAKE_BINARY_DIR}/ctilw.rsp)
if(xspe_search_cache)
    set(xspe_ctil_rsp_text "--set \"search-cache=${xspe_search_cache}\"\n")
else()
    set(xspe_ctil_rsp_text "")
endif()
file(CONFIGURE OUTPUT ${xspe_ctil_rsp} CONTENT "${xspe_ctil_rsp_text}")
file(CONFIGURE OUTPUT ${xspe_ctilw_rsp} CONTENT "${xspe_ctil_rsp_text}--workers ${XSPE_CTIL_WORKERS}\n")
