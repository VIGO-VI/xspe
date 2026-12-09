# SPDX-License-Identifier: GPL-3.0-or-later
# The audio state's output stage on two hosts (docs/audio.md, "Cross-verification"): audio_xvgen runs the reference
# host's rules on a signal of our own and keeps each stream's hash (its golden) and its frames in the test folder;
# audio_xverify_<rule> converts the same signal with SDL 3's resampler (tests/audio/xverify.c, no device) and
# compares, within the floor that the two hosts' rules agree to: SINC (the rule SDL's windowed sinc lowers) to
# 55 dB, the others to what their own error allows; audio_xverify_identity: SDL at equal rates gives the frames
# unchanged, as every rule does.
set(audio_t ${CMAKE_CURRENT_LIST_DIR})
xspe_eval_test(audio_xvgen ${XSPE_CORE} ${audio_t}/xvgen.lisp)
set_tests_properties(audio_xvgen PROPERTIES FIXTURES_SETUP audio_xv)
if(XSPE_SDL3_INCLUDE AND XSPE_SDL3_LIBRARY)
    add_executable(audio_xverify ${audio_t}/xverify.c)
    target_include_directories(audio_xverify PRIVATE ${XSPE_SDL3_INCLUDE})
    target_link_libraries(audio_xverify PRIVATE ${XSPE_SDL3_LIBRARY} m)
    # rule, rate, the rule's delay in input frames, the floor in dB
    foreach(c "hold;48000;0;12" "nearest;48000;1;16" "linear;48000;1;30" "linear;32000;1;30" "gauss-spu;48000;2;25"
              "sinc;48000;4;55" "sinc;32000;4;55")
        list(GET c 0 rule)
        list(GET c 1 rate)
        list(GET c 2 delay)
        list(GET c 3 floor)
        add_test(NAME audio_xverify_${rule}_${rate}
            COMMAND audio_xverify check xv-in.raw 44100 ${rate} ${delay} xv-${rule}-${rate}.raw 4 ${floor})
        set_tests_properties(audio_xverify_${rule}_${rate} PROPERTIES FIXTURES_REQUIRED audio_xv)
    endforeach()
    add_test(NAME audio_xverify_identity COMMAND audio_xverify check xv-in.raw 44100 44100 0 xv-in.raw 0 0 1)
    set_tests_properties(audio_xverify_identity PROPERTIES FIXTURES_REQUIRED audio_xv)
endif()
# The OSS host's device (tools/ctil/resolute/unix/oss.c; docs/audio.md, "Hosts"), with no kit (tests/audio/oss.c):
# audio_oss_refuse: /dev/null is no OSS device, and the open says so; audio_oss_probe: what the default device
# grants and whether its buffer maps, the device never started (no sound); audio_oss_play: 300 ms of SILENCE through
# XSPE_TEST_OSS_DEV, the ring mapped and then written, paced by the device: the latency measured, the driver's feeder
# chain, and an underrun made on purpose counted. A device that is not there, or busy, skips (77).
if(XSPE_HAVE_OSS)
    set(XSPE_TEST_OSS_DEV "" CACHE STRING "an OSS device the audio tests may play SILENCE through, for under a second (e.g. /dev/dsp2); empty: those tests skip")
    add_executable(audio_oss ${audio_t}/oss.c ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/oss.c)
    target_include_directories(audio_oss PRIVATE ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix)
    target_compile_definitions(audio_oss PRIVATE CTIL_HAVE_OSS)
    if(CMAKE_SYSTEM_NAME STREQUAL "FreeBSD" AND EXISTS /usr/include/sys/sndstat.h)
        # /dev/sndstat's channels (FreeBSD's libnv, in the base system): the device's own buffer and feeder chain
        target_compile_definitions(audio_oss PRIVATE XSPE_HAVE_SNDSTAT)
        target_link_libraries(audio_oss PRIVATE nv)
    endif()
    add_test(NAME audio_oss_refuse COMMAND audio_oss refuse /dev/null)
    set_tests_properties(audio_oss_refuse PROPERTIES PASS_REGULAR_EXPRESSION "/dev/null: refused: SNDCTL_DSP_GETCAPS")
    add_test(NAME audio_oss_probe COMMAND audio_oss probe /dev/dsp)
    set_tests_properties(audio_oss_probe PROPERTIES SKIP_RETURN_CODE 77 PASS_REGULAR_EXPRESSION "mmap: (yes|no)")
    foreach(how map write)
        add_test(NAME audio_oss_play_${how} COMMAND audio_oss play "${XSPE_TEST_OSS_DEV}" 300 ${how})
        set_tests_properties(audio_oss_play_${how} PROPERTIES SKIP_RETURN_CODE 77 RUN_SERIAL ON)
    endforeach()
endif()
