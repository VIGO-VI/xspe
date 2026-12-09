# SPDX-License-Identifier: GPL-3.0-or-later
# 64-bit mode on the Q35 machine (tests/sys/q35/tests.cmake): long64.asm assembled, padded to a 1 MiB disk,
# booted by SeaBIOS; its debugcon must say 64-bit mode, five HPET ticks through the 64-bit IDT, and the end,
# as QEMU 11.1.2 -machine q35 says them for the same disk.
# cmake -DKIT=<kit> -DBIOS=<bios-256k.bin> -DNASM=<nasm> -DSRC=<long64.asm> -DOUT=<dir> -P long64.cmake
file(MAKE_DIRECTORY ${OUT})
execute_process(COMMAND ${NASM} -f bin -o ${OUT}/long64.img ${SRC} RESULT_VARIABLE rc ERROR_VARIABLE err)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "nasm: ${err}")
endif()
execute_process(COMMAND truncate -s 1M ${OUT}/long64.img RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "truncate could not pad the image to 1 MiB")
endif()
execute_process(COMMAND ${KIT} --no-gpu --headless --deterministic --bios ${BIOS} --hda ${OUT}/long64.img --frames 300
    OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc TIMEOUT 280)
file(REMOVE ${OUT}/long64.img)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "exit ${rc} (wanted 0): ${err}")
endif()
string(FIND "${out}" "Booting from 0000:7c00\nLtttttK\n" k)
if(k EQUAL -1)
    string(FIND "${out}" "Booting from 0000:7c00" b)
    string(SUBSTRING "${out}" ${b} 200 got)
    message(FATAL_ERROR "64-bit mode on the Q35: no [LtttttK] after the boot sector's start; got:\n${got}")
endif()
message("LtttttK at ${k}")
