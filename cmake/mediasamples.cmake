# SPDX-License-Identifier: GPL-3.0-or-later
# FFmpeg's FATE samples of the codecs tests/media/data has no stream of (docs/media.md, "Tests"): ATRAC3 in a WAVE
# file and ATRAC3plus in an OpenMG file, each with the PCM FATE holds its decode to. Pinned in cpmfile.json
# (fate-atrac3-wav, fate-atrac3-pcm, fate-atrac3p-oma, fate-atrac3p-pcm), kept in the package cache, never in git;
# off by default, as the Opus vectors are (cmake/opus.cmake). FATE has no ATRAC9 sample.
#   XSPE_MEDIA_SAMPLE_<KEY>   each file's path, "" when it could not be had
include_guard(GLOBAL)
option(XSPE_MEDIA_SAMPLES "fetch FFmpeg's FATE samples of ATRAC3 and ATRAC3plus and add the media tests that read them (media_atrac)" OFF)
set(XSPE_MEDIA_SAMPLES_OK OFF)
if(XSPE_MEDIA_SAMPLES)
    include(${CMAKE_CURRENT_LIST_DIR}/cpmfile.cmake)
    file(READ "${PROJECT_SOURCE_DIR}/cpmfile.json" xspe_ms_json)
    set(XSPE_MEDIA_SAMPLES_OK ON)
    foreach(k fate-atrac3-wav fate-atrac3-pcm fate-atrac3p-oma fate-atrac3p-pcm)
        string(TOUPPER ${k} ku)
        string(REPLACE "-" "_" ku ${ku})
        xspe_cpm_file("${xspe_ms_json}" ${k} XSPE_MEDIA_SAMPLE_${ku} "media_atrac is not added")
        if(NOT XSPE_MEDIA_SAMPLE_${ku})
            set(XSPE_MEDIA_SAMPLES_OK OFF)
        endif()
    endforeach()
endif()
