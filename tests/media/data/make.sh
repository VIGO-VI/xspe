#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# make.sh - how the media tests' streams were made: synthetic test patterns and tones of FFmpeg's lavfi
# sources, nothing of a game. Made 2026-12-09 on fbsd-srv with FFmpeg 9.0.2 (FreeBSD's package), x264 core 165
# r3223 00852f5, LAME 4.0 and FFmpeg's own AAC and MJPEG encoders. Run in this folder to make them again (the
# bytes may differ with other versions; the tests read the fields, not the bytes).
#   qcif.h264  H.264 High, level 1.1, 176x144, 30 frames, 2 B-frames, Annex B (libx264, testsrc2)
#   tone.aac   AAC LC in ADTS, 48 kHz stereo, 96 kbit/s, 0.5 s of 440 Hz
#   tone.mp3   MPEG-1 layer III, 48 kHz stereo, 128 kbit/s, 0.5 s of 440 Hz, no Xing or ID3 header
#   test.jpg   baseline JPEG, 320x240, 4:2:0 full range (yuvj420p), q 4 (testsrc2)
set -e
ffmpeg -hide_banner -loglevel error -y -f lavfi -i testsrc2=size=176x144:rate=30 -frames:v 30 -c:v libx264 \
	-profile:v high -preset medium -bf 2 -g 30 -x264-params keyint=30 -bsf:v h264_mp4toannexb -f h264 qcif.h264
ffmpeg -hide_banner -loglevel error -y -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=0.5" -ac 2 \
	-c:a aac -b:a 96k -f adts tone.aac
ffmpeg -hide_banner -loglevel error -y -f lavfi -i testsrc2=size=320x240 -frames:v 1 -pix_fmt yuvj420p -q:v 4 test.jpg
ffmpeg -hide_banner -loglevel error -y -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=0.5" -ac 2 \
	-c:a libmp3lame -b:a 128k -f mp3 -write_xing 0 -id3v2_version 0 tone.mp3
# four slices a picture (x264's slices=4): the decoder's slice threads (docs/media.md, "Which calls block")
ffmpeg -hide_banner -loglevel error -y -f lavfi -i testsrc2=size=320x240:rate=30 -frames:v 10 -c:v libx264 \
	-profile:v high -preset medium -bf 2 -g 30 -x264-params keyint=30:slices=4 -bsf:v h264_mp4toannexb -f h264 slices.h264
