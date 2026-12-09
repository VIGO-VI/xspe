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
# The other device hosts (tools/ctil/resolute/unix/alsa.c, pulse.c, pipewire.c; docs/audio.md, "Hosts"), each with
# no kit (tests/audio/pcm.c built with the host's define), wherever its library is, whatever the build's own
# XSPE_AUDIO_HOST: audio_<host>_refuse, a device that is not there refused with its reason; audio_<host>_probe,
# what the default grants (never started: no sound); audio_<host>_play_<period>x<periods>, a second of SILENCE
# through the device (ALSA: XSPE_TEST_ALSA_DEV; the servers: their default sink), paced by it: the pace against
# the clock, the latency measured, an underrun made on purpose counted. No server, no device: skipped (77).
set(XSPE_TEST_ALSA_DEV "" CACHE STRING "an ALSA PCM the audio tests may play SILENCE through, for a second (e.g. oss:/dev/dsp2 on FreeBSD, hw:1 on Linux); empty: those tests skip")
foreach(h "alsa;ALSA;nosuchpcm;snd_pcm_open" "pulse;PULSE;xspe-no-such-sink;(the stream|pa_context_connect)"
          "pipewire;PIPEWIRE;;")
    list(GET h 0 name)
    list(GET h 1 v)
    list(GET h 2 bad)
    list(GET h 3 why)
    if(NOT TARGET PkgConfig::XSPE_PC_${v})
        continue()
    endif()
    add_executable(audio_${name} ${audio_t}/pcm.c ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix/${name}.c)
    target_include_directories(audio_${name} PRIVATE ${PROJECT_SOURCE_DIR}/tools/ctil/resolute/unix)
    target_compile_definitions(audio_${name} PRIVATE CTIL_AUDIO_${v})
    target_link_libraries(audio_${name} PRIVATE PkgConfig::XSPE_PC_${v})
    if(bad)
        # PipeWire has none: a target that is not there leaves the stream to the session manager's default
        add_test(NAME audio_${name}_refuse COMMAND audio_${name} refuse ${bad})
        set_tests_properties(audio_${name}_refuse PROPERTIES PASS_REGULAR_EXPRESSION "${bad}: refused: ${why}")
    endif()
    add_test(NAME audio_${name}_probe COMMAND audio_${name} probe -)
    set_tests_properties(audio_${name}_probe PROPERTIES SKIP_RETURN_CODE 77 SKIP_REGULAR_EXPRESSION "skipped" PASS_REGULAR_EXPRESSION "granted")
    if(name STREQUAL "alsa")
        set(dev "${XSPE_TEST_ALSA_DEV}")
    else()
        set(dev -)
    endif()
    foreach(p "256;4" "128;4")
        list(GET p 0 period)
        list(GET p 1 periods)
        if(dev)
            add_test(NAME audio_${name}_play_${period}x${periods}
                COMMAND audio_${name} play "${dev}" 1000 ${period} ${periods})
        else()
            add_test(NAME audio_${name}_play_${period}x${periods}
                COMMAND ${CMAKE_COMMAND} -E echo "no device: XSPE_TEST_ALSA_DEV is not set: skipped")
        endif()
        set_tests_properties(audio_${name}_play_${period}x${periods} PROPERTIES SKIP_RETURN_CODE 77 RUN_SERIAL ON SKIP_REGULAR_EXPRESSION "skipped"
            PASS_REGULAR_EXPRESSION "pace: .*latency: .*underrun on purpose: [1-9]")
    endforeach()
endforeach()
