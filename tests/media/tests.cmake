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
if(TARGET FFmpeg::avcodec)
    # media_fmt: the derived parsers read tests/media/data's streams as libavcodec does (fmt.c)
    add_executable(media_fmt ${CMAKE_CURRENT_LIST_DIR}/fmt.c)
    add_dependencies(media_fmt media_mfmt)
    target_include_directories(media_fmt PRIVATE ${media_gen_dir} ${CMAKE_CURRENT_LIST_DIR})
    target_link_libraries(media_fmt PRIVATE FFmpeg::avcodec)
    add_test(NAME media_fmt COMMAND media_fmt ${CMAKE_CURRENT_LIST_DIR}/data)
endif()
