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
