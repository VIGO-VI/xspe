/* media.c - the platform's media layer (src/lib/media.lisp): the abstract media state (../media/media.c) and the
 * build's back end (XSPE_MEDIA_HOST, cmake/switch.cmake; docs/media.md), in this one file every platform build
 * and test compiles.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * ffmpeg (CTIL_MEDIA_FFMPEG): ../media/medffm.c, FFmpeg's libavcodec and libswscale. none: media.c's own,
 * every open answering HOST-MEDIA-UNBUILT, nothing of FFmpeg compiled or linked (the lowered tests too).
 */
#include "unix.h"

#include "../media/media.h"

#ifdef CTIL_MEDIA_FFMPEG
#include "../media/medffm.c"
#endif
#include "../media/media.c"
