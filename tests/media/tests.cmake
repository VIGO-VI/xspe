# SPDX-License-Identifier: GPL-3.0-or-later
# The media formats' descriptions (src/lib/mediafmt) and what is derived from them, the media state against
# FFmpeg (docs/media.md). The parsers are made at build time (tools/mediagen/c.lisp -> gen/mfmt.h), never
# committed.
include(${PROJECT_SOURCE_DIR}/src/lib/mediafmt/files.cmake)
set(media_gen_in ${PROJECT_SOURCE_DIR}/src/core/package.lisp ${PROJECT_SOURCE_DIR}/src/lib/package.lisp ${XSPE_MEDIAFMT}
    ${PROJECT_SOURCE_DIR}/tools/mediagen/c.lisp)
list(JOIN media_gen_in "|" media_gen_list)
set(media_gen_dir ${CMAKE_CURRENT_BINARY_DIR}/media/gen)
add_custom_command(OUTPUT ${media_gen_dir}/mfmt.h
    COMMAND ${CMAKE_COMMAND} -E make_directory ${media_gen_dir}
    COMMAND ${CMAKE_COMMAND} -DCTIL=$<TARGET_FILE:ctil> "-DINPUT=${media_gen_list}" -DOUT=${media_gen_dir}/mfmt.h
        -P ${PROJECT_SOURCE_DIR}/tools/mediagen/gen.cmake
    DEPENDS ctil ${media_gen_in} ${PROJECT_SOURCE_DIR}/tools/mediagen/gen.cmake
    COMMENT "tools/mediagen: the media formats' parsers (gen/mfmt.h)" VERBATIM)
add_custom_target(media_mfmt DEPENDS ${media_gen_dir}/mfmt.h)
# the i915 MFX back end's tables (tools/mediagen/mfx.lisp -> gen/mfxcmd.h): the commands of the model's genxml,
# the batch check, the kernel's structures, the H.264 mappings of src/isa/i915/mfx.lisp
set(i9 ${PROJECT_SOURCE_DIR}/src/isa/i915)
set(mfx_gen_in ${XSPE_CORE} ${i9}/package.lisp ${i9}/model/${XSPE_I915_MODEL}.lisp ${i9}/genxml.lisp
    ${i9}/gen/structs.lisp ${i9}/gen/cmds.lisp ${i9}/kmd.lisp ${i9}/mfx.lisp ${PROJECT_SOURCE_DIR}/tools/mediagen/mfx.lisp)
list(JOIN mfx_gen_in "|" mfx_gen_list)
add_custom_command(OUTPUT ${media_gen_dir}/mfxcmd.h
    COMMAND ${CMAKE_COMMAND} -E make_directory ${media_gen_dir}
    COMMAND ${CMAKE_COMMAND} -DCTIL=$<TARGET_FILE:ctil> "-DINPUT=${mfx_gen_list}" -DOUT=${media_gen_dir}/mfxcmd.h
        -P ${PROJECT_SOURCE_DIR}/tools/mediagen/gen.cmake
    DEPENDS ctil ${mfx_gen_in} ${PROJECT_SOURCE_DIR}/tools/mediagen/gen.cmake
    COMMENT "tools/mediagen: the MFX back end's tables (gen/mfxcmd.h)" VERBATIM)
add_custom_target(media_mfxcmd DEPENDS ${media_gen_dir}/mfxcmd.h)
# media_mfxcs: the MFX back end's command streams alone (no GPU, no FFmpeg), each picture's batch held to a
# golden file (mfxcs.c)
add_executable(media_mfxcs ${CMAKE_CURRENT_LIST_DIR}/mfxcs.c ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/media.c
    ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/oss.c)
add_dependencies(media_mfxcs media_mfmt media_mfxcmd)
target_compile_definitions(media_mfxcs PRIVATE CTIL_PREFIX=${XSPE_PREFIX} CTIL_MEDIA_I915 "CTIL_ENV_PREFIX=\"KIT_\"")
target_include_directories(media_mfxcs PRIVATE ${media_gen_dir} ${CMAKE_CURRENT_LIST_DIR}
    ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/common ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix)
add_test(NAME media_mfxcs COMMAND media_mfxcs ${CMAKE_CURRENT_LIST_DIR}/data/mfx)
if(TARGET FFmpeg::avcodec)
    # media_fmt: the derived parsers read tests/media/data's streams as libavcodec does (fmt.c)
    add_executable(media_fmt ${CMAKE_CURRENT_LIST_DIR}/fmt.c)
    add_dependencies(media_fmt media_mfmt)
    target_include_directories(media_fmt PRIVATE ${media_gen_dir} ${CMAKE_CURRENT_LIST_DIR})
    target_link_libraries(media_fmt PRIVATE FFmpeg::avcodec)
    add_test(NAME media_fmt COMMAND media_fmt ${CMAKE_CURRENT_LIST_DIR}/data)
    # media_target, media_target_unsafe: pictures into the guest's target (target.c; docs/media.md, "Decoding
    # into guest memory"), without and with CTIL_MEDIA_UNSAFE_DECODE (XSPE_MEDIA_UNSAFE_DECODE)
    foreach(t media_target media_target_unsafe)
        add_executable(${t} ${CMAKE_CURRENT_LIST_DIR}/target.c ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/media.c
            ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/oss.c)
        add_dependencies(${t} media_mfmt)
        target_compile_definitions(${t} PRIVATE CTIL_PREFIX=${XSPE_PREFIX} CTIL_MEDIA_FFMPEG "CTIL_ENV_PREFIX=\"KIT_\""
            CTIL_MEDIA_SLICE_THREADS=4)
        target_include_directories(${t} PRIVATE ${media_gen_dir} ${CMAKE_CURRENT_LIST_DIR}
            ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/common ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix)
        target_link_libraries(${t} PRIVATE FFmpeg::avcodec FFmpeg::swscale)
        add_test(NAME ${t} COMMAND ${t} ${CMAKE_CURRENT_LIST_DIR}/data)
    endforeach()
    target_compile_definitions(media_target_unsafe PRIVATE CTIL_MEDIA_UNSAFE_DECODE=1)
    # media_mfx: the i915 MFX back end against libavcodec on tests/media/data/mfx, 0 differences, the time a
    # picture of each (mfx.c). It needs the model's GPU (its render node); without it, skipped
    add_executable(media_mfx ${CMAKE_CURRENT_LIST_DIR}/mfx.c ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/media.c
        ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/oss.c)
    add_dependencies(media_mfx media_mfmt media_mfxcmd)
    target_compile_definitions(media_mfx PRIVATE CTIL_PREFIX=${XSPE_PREFIX} CTIL_MEDIA_I915 "CTIL_ENV_PREFIX=\"KIT_\"")
    target_include_directories(media_mfx PRIVATE ${media_gen_dir} ${CMAKE_CURRENT_LIST_DIR}
        ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/common ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix)
    target_link_libraries(media_mfx PRIVATE FFmpeg::avcodec)
    add_test(NAME media_mfx COMMAND media_mfx ${CMAKE_CURRENT_LIST_DIR}/data/mfx)
    set_tests_properties(media_mfx PROPERTIES SKIP_RETURN_CODE 77 TIMEOUT 120 RUN_SERIAL ON)
    # media_atrac: FFmpeg's FATE samples of ATRAC3 and ATRAC3plus (-DXSPE_MEDIA_SAMPLES=ON, cmake/mediasamples.cmake)
    # read with the derived parsers and decoded within 1 of FATE's PCM (atrac.c)
    include(${PROJECT_SOURCE_DIR}/cmake/mediasamples.cmake)
    if(XSPE_MEDIA_SAMPLES_OK)
        add_executable(media_atrac ${CMAKE_CURRENT_LIST_DIR}/atrac.c)
        add_dependencies(media_atrac media_mfmt)
        target_include_directories(media_atrac PRIVATE ${media_gen_dir})
        target_link_libraries(media_atrac PRIVATE FFmpeg::avcodec m)
        add_test(NAME media_atrac COMMAND media_atrac ${XSPE_MEDIA_SAMPLE_FATE_ATRAC3_WAV}
            ${XSPE_MEDIA_SAMPLE_FATE_ATRAC3_PCM} ${XSPE_MEDIA_SAMPLE_FATE_ATRAC3P_OMA} ${XSPE_MEDIA_SAMPLE_FATE_ATRAC3P_PCM})
    endif()
    # media_bench: FFmpeg's decoders per codec and stage, and the derived header parsers against FFmpeg's own
    # (bench.c; docs/media.md, "The benchmark"). Label bench: not in the default runs (ctest -L bench)
    add_executable(media_bench ${CMAKE_CURRENT_LIST_DIR}/bench.c)
    add_dependencies(media_bench media_mfmt)
    # FFmpeg's own header parsers' declarations (libavcodec/adts_header.h, mpegaudiodecheader.h)
    target_include_directories(media_bench PRIVATE ${media_gen_dir} ${CMAKE_CURRENT_LIST_DIR} ${FFmpeg_SOURCE_DIR})
    target_link_libraries(media_bench PRIVATE FFmpeg::avcodec FFmpeg::swscale)
    add_test(NAME media_bench COMMAND media_bench ${CMAKE_CURRENT_LIST_DIR}/data 1)
    set_tests_properties(media_bench PROPERTIES LABELS bench TIMEOUT 300)
endif()
# the ffmpeg back end's command table (src/hostisa/media/ffmpeg.lisp) read back and priced: each codec's decode
# from its splits, the conversion by its pixels
xspe_eval_test(isel_hostisa_media ${XSPE_CORE} ${PROJECT_SOURCE_DIR}/src/isel/package.lisp ${XSPE_ISEL_HOSTISA}
    ${PROJECT_SOURCE_DIR}/src/hostisa/media/ffmpeg.lisp ${PROJECT_SOURCE_DIR}/tests/hostisa/media.lisp)
