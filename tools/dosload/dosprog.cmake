# SPDX-License-Identifier: GPL-3.0-or-later
# dosprog.cmake: a program for the loader XSPE.COM (tools/dosload/README.md), included by the scripts
# that make one (tests/doscmp.cmake). The program is a static i386 ELF for the i486, freestanding,
# linked at 0x80400000 (the loader's program area, above its alias of the low 4 MiB: README.md), with the dos resolute
# (tools/ctil/resolute/dos: dos.c, dosrt.c, vdpci.c, isa.c, dosaud.c and the audio host's files, DOS_AUDIO_SOURCES;
# dosrt.c has the math.h functions) and the 32-bit compiler-rt of the building system for what the C needs beyond them.
#
# dos_audio(<host> <rt> <srcs-var> <def-var>): the resolute's audio files and define for XSPE_AUDIO_HOST <host>
# (cmake/switch.cmake): pcm (or empty) a Sound Blaster or a GUS, the one found (sbhost.c, gushost.c) and the real
# OPL a machine's OPL may use (oplhost.c); sb or gus that card alone (XSPE_AUDIO_CARD 2, 1) and oplhost.c; opl2 and opl3 the clock-paced ring (synhost.c) and oplhost.c; speaker
# synhost.c alone; none no audio file (XSPE_AUDIO_CARD 3: dosaud.c answers). The define XSPE_AUDIO_CHIP: 0 pcm,
# sb, gus or none, 1 the speaker, 2 an OPL2, 3 an OPL3.
function(dos_audio host rt srcs_var def_var)
    set(d ${rt}/dos)
    set(chip 0)
    set(card 0)
    if(host STREQUAL "opl2" OR host STREQUAL "opl3")
        set(srcs ${d}/synhost.c ${d}/oplhost.c)
        string(REPLACE "opl" "" chip ${host})
    elseif(host STREQUAL "speaker")
        set(srcs ${d}/synhost.c)
        set(chip 1)
    elseif(host STREQUAL "sb")
        set(srcs ${d}/sbhost.c ${d}/oplhost.c)
        set(card 2)
    elseif(host STREQUAL "gus")
        set(srcs ${d}/gushost.c ${d}/oplhost.c)
        set(card 1)
    elseif(host STREQUAL "none")
        set(srcs)
        set(card 3)
    else()
        set(srcs ${d}/sbhost.c ${d}/gushost.c ${d}/oplhost.c)
    endif()
    set(${srcs_var} ${srcs} PARENT_SCOPE)
    set(${def_var} XSPE_AUDIO_CHIP=${chip} XSPE_AUDIO_CARD=${card} PARENT_SCOPE)
endfunction()
#
# DOS_AUDIO (in the caller's scope): the program's XSPE_AUDIO_HOST, pcm when unset.
# dos_program(OUT CC LLD RT LIBDIR CFLAGS... -- SOURCES...): RT is the resolute folder, LIBDIR where
# libcompiler_rt.a is (FreeBSD: /usr/lib32); CFLAGS end at "--".
function(dos_program out cc lld rt libdir)
    set(flags)
    set(srcs)
    set(in_src FALSE)
    foreach(a ${ARGN})
        if(a STREQUAL "--")
            set(in_src TRUE)
        elseif(in_src)
            list(APPEND srcs ${a})
        else()
            list(APPEND flags ${a})
        endif()
    endforeach()
    dos_audio("${DOS_AUDIO}" ${rt} audio_srcs audio_def)
    list(APPEND srcs ${rt}/dos/dos.c ${rt}/dos/dosrt.c ${rt}/dos/vdpci.c ${rt}/dos/isa.c ${rt}/dos/dosaud.c ${audio_srcs})
    foreach(d ${audio_def})
        list(APPEND flags -D${d})
    endforeach()
    get_filename_component(dir ${out} DIRECTORY)
    get_filename_component(name ${out} NAME_WE)
    set(objs)
    foreach(s ${srcs})
        get_filename_component(b ${s} NAME_WE)
        set(o ${dir}/${name}.${b}.o)
        execute_process(COMMAND ${cc} -m32 -march=i486 -ffreestanding -fno-pic -fno-stack-protector -std=c99
                -ffp-contract=off -O2 -DCTIL_ONE_THREAD ${flags} -I${rt}/dos -I${rt}/unix -I${rt}/common -c ${s} -o ${o}
            OUTPUT_VARIABLE cout ERROR_VARIABLE cerr RESULT_VARIABLE rc)
        if(NOT rc EQUAL 0)
            message(FATAL_ERROR "compiling ${s} for DOS failed (${rc}): ${cerr}${cout}")
        endif()
        list(APPEND objs ${o})
    endforeach()
    execute_process(COMMAND ${lld} -m elf_i386 -static -e _start --image-base=0x80400000 -z max-page-size=4096
            -z norelro --no-dynamic-linker -o ${out} ${objs} ${libdir}/libcompiler_rt.a
        OUTPUT_VARIABLE lout ERROR_VARIABLE lerr RESULT_VARIABLE rc)
    if(NOT rc EQUAL 0)
        message(FATAL_ERROR "linking ${out} failed (${rc}): ${lerr}${lout}")
    endif()
endfunction()
