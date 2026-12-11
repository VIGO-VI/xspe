# SPDX-License-Identifier: GPL-3.0-or-later
# The link of xcc (tools/xcc/README.md, "The link"): hello.c and xcc's C
# library, one program, to an image in the native memory mode with no call
# of the host, which xcc gives to cbcaot --exec. STUB stands for that cbcaot
# (L1 is not there yet): it copies the image to the output, and the test reads
# its head. Also: the objects of xcc -c link to the same bytes; without a
# cbcaot, with -nostdlib, with --native and when cbcaot fails, the link is
# refused by name.
# cmake -DXCC=... -DSTUB=<tests/xcc/cbcstub.sh> -DSRC=<the source tree> -DOUT=<a directory> -P cclink.cmake
set(t ${SRC}/tests/xcc)
file(REMOVE_RECURSE ${OUT})
file(MAKE_DIRECTORY ${OUT})
set(bad)

# the image's head: fourteen little-endian words (tools/xcc/README.md, "The lowering")
function(head file)
    file(READ ${file} h HEX LIMIT 112)
    foreach(k RANGE 13)
        math(EXPR at "${k} * 16")
        string(SUBSTRING "${h}" ${at} 16 w)
        set(w${k} ${w} PARENT_SCOPE)
    endforeach()
endfunction()

execute_process(COMMAND ${CMAKE_COMMAND} -E env XCC_CBCAOT=${STUB} ${XCC} -Wall -Wextra -O2 ${t}/hello.c -o ${OUT}/hello
    ERROR_VARIABLE e RESULT_VARIABLE rc)
if(NOT rc EQUAL 0 OR NOT EXISTS ${OUT}/hello OR EXISTS ${OUT}/hello.img)
    string(APPEND bad "the link of hello.c gave ${rc}:\n${e}\n")
else()
    head(${OUT}/hello)
    # "CBCEXE04"; the entry __xcc_start; flags 3, the native memory mode with the data on its own page; no host
    # table
    if(NOT w0 STREQUAL "4342434558453034" OR w2 STREQUAL "0000000000000000" OR NOT w4 STREQUAL "0300000000000000"
            OR NOT w9 STREQUAL "0000000000000000" OR NOT w10 STREQUAL "0000000000000000")
        string(APPEND bad "the image of hello.c: magic ${w0}, entry ${w2}, flags ${w4}, host table ${w9} with ${w10} "
            "entries\n")
    endif()
endif()

# the object of -c links to the same bytes as the file
execute_process(COMMAND ${XCC} -c ${t}/hello.c -o ${OUT}/hello.o RESULT_VARIABLE r1)
execute_process(COMMAND ${CMAKE_COMMAND} -E env XCC_CBCAOT=${STUB} ${XCC} ${OUT}/hello.o -o ${OUT}/hello2
    ERROR_VARIABLE e RESULT_VARIABLE r2)
execute_process(COMMAND ${CMAKE_COMMAND} -E compare_files ${OUT}/hello ${OUT}/hello2 RESULT_VARIABLE same)
if(NOT r1 EQUAL 0 OR NOT r2 EQUAL 0 OR NOT same EQUAL 0)
    string(APPEND bad "the link of hello.o (${r1}, ${r2}) is not the link of hello.c:\n${e}\n")
endif()

# ENV|ARGS|WORDS: refused, by a message with WORDS
foreach(c
        "--unset=XCC_CBCAOT|${t}/hello.c;-o;${OUT}/a|needs cbcaot, and this xcc knows none"
        "XCC_CBCAOT=${STUB}|-nostdlib;${t}/hello.c;-o;${OUT}/b|the function malloc, which no file defines"
        "XCC_CBCAOT=${STUB}|--native;${t}/hello.c;-o;${OUT}/c|the link takes xcc's own C library"
        "CBCSTUB_FAIL=5|${t}/hello.c;-o;${OUT}/d|ended with 5: the image stays")
    string(REPLACE "|" ";" c "${c}")
    list(GET c 0 env)
    list(GET c -1 want)
    list(REMOVE_AT c 0 -1)
    execute_process(COMMAND ${CMAKE_COMMAND} -E env XCC_CBCAOT=${STUB} ${env} ${XCC} ${c} ERROR_VARIABLE e RESULT_VARIABLE rc)
    string(FIND "${e}" "${want}" at)
    if(rc EQUAL 0 OR at EQUAL -1)
        string(APPEND bad "xcc ${c} (${env}) gave ${rc}, not '${want}':\n${e}\n")
    endif()
endforeach()
if(NOT EXISTS ${OUT}/d.img)
    string(APPEND bad "a cbcaot that failed: the image d.img did not stay\n")
endif()

if(bad)
    message(FATAL_ERROR "${bad}")
endif()
