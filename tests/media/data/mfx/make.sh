#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# make.sh - the H.264 corpus of the i915 MFX back end's tests (tests/media/mfx.c; docs/media.md, "The i915 MFX
# back end"): synthetic patterns of FFmpeg's lavfi sources, nothing of a game. Made 2026-12-09 on fbsd-srv
# with FFmpeg 9.0.2 (FreeBSD's package) and x264 core 165 r3223 00852f5. Run in this folder to make them again
# (the bytes may differ with other versions; the tests compare the MFX decode with FFmpeg's on the same bytes).
#   i_cavlc   I pictures only, CAVLC, 4x4 transform only (Main profile tools), 176x144
#   i_cabac   I pictures only, CABAC, 8x8 transform (High), 176x144
#   p_cavlc   I and P, CAVLC, 3 references, 176x144
#   p_cabac   I and P, CABAC, a fade (explicit weighted prediction: weightp=2), 320x240
#   b_cabac   I, P and B, CABAC, 3 B-frames as a pyramid, implicit weights (weightb), spatial direct, 320x240
#   b_tempo   I, P and B, CAVLC, temporal direct, 2 B-frames, 176x144
#   odd_98    98x70 (cropped from 112x80), I, P and B, CABAC
#   odd_250   250x142 (cropped from 256x144), I, P and B, CAVLC
#   cqm       x264's JVT scaling matrices: the PPS's flag, no list (Table 7-2's rule A: the defaults), 4x4 and
#             8x8, I, P and B, CABAC, 176x144
#   cqm_own   lists of our own, each row and column apart (the engine's raster order against the stream's
#             zig-zag), I, P and B, CABAC, 176x144
#   slices    4 slices a picture, I, P and B, CABAC, weighted P, 320x240
#   hd720     1280x720, I, P and B, CABAC, 10 pictures (the timing's)
set -e
x() {
	name=$1 size=$2 frames=$3 src=$4
	shift 4
	ffmpeg -hide_banner -loglevel error -y -f lavfi -i "$src=size=$size:rate=30" -frames:v "$frames" -c:v libx264 \
		-pix_fmt yuv420p "$@" -bsf:v h264_mp4toannexb -f h264 "$name.h264"
}
x i_cavlc 176x144 8 testsrc2 -profile:v main -x264-params keyint=1:cabac=0:bframes=0
x i_cabac 176x144 8 testsrc2 -profile:v high -x264-params keyint=1:cabac=1:8x8dct=1:bframes=0
x p_cavlc 176x144 16 testsrc2 -profile:v main -x264-params keyint=16:cabac=0:bframes=0:ref=3
ffmpeg -hide_banner -loglevel error -y -f lavfi -i "testsrc2=size=320x240:rate=30" -frames:v 20 \
	-vf "fade=in:0:20" -c:v libx264 -pix_fmt yuv420p -profile:v high \
	-x264-params keyint=20:cabac=1:bframes=0:weightp=2:ref=2 -bsf:v h264_mp4toannexb -f h264 p_cabac.h264
x b_cabac 320x240 24 testsrc2 -profile:v high -x264-params keyint=24:cabac=1:bframes=3:b-pyramid=normal:weightb=1:direct=spatial:ref=3
x b_tempo 176x144 16 testsrc2 -profile:v main -x264-params keyint=16:cabac=0:bframes=2:direct=temporal:weightb=0
x odd_98 98x70 12 testsrc2 -profile:v high -x264-params keyint=12:cabac=1:bframes=2
x odd_250 250x142 12 testsrc -profile:v main -x264-params keyint=12:cabac=0:bframes=2
x cqm 176x144 12 testsrc2 -profile:v high -x264-params keyint=12:cabac=1:bframes=2:8x8dct=1:cqm=jvt
# a list of 16 or 64 (N) rising across faster than down, from BASE
cq() { awk -v n=$1 -v b=$2 'BEGIN { w = n == 16 ? 4 : 8; for (i = 0; i < n; i++) printf "%s%d", i ? "," : "", b + (i % w) * 3 + int(i / w) }'; }
x cqm_own 176x144 12 testsrc2 -profile:v high -x264-params "keyint=12:cabac=1:bframes=2:8x8dct=1:cqm4i=$(cq 16 6):cqm4p=$(cq 16 9):cqm8i=$(cq 64 7):cqm8p=$(cq 64 10)"
x slices 320x240 16 testsrc2 -profile:v high -x264-params keyint=16:cabac=1:bframes=2:slices=4:weightp=1:ref=2
x hd720 1280x720 10 testsrc2 -profile:v high -x264-params keyint=10:cabac=1:bframes=2
