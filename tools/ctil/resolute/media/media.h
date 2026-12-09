/* media.h - the abstract media state (src/lib/media.lisp, docs/media.md): streams by handle, their staged input,
 * their output described as data, and the copies each path made.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Not a resolute of its own name: unix/media.c, which every platform build and test compiles, includes media.c
 * and, in a build whose media host (XSPE_MEDIA_HOST, cmake/switch.cmake) is not none, the back end's one file
 * before it (CTIL_MEDIA_FFMPEG: medffm.c), so that media.c calls the back end with no indirection. The none back
 * end is media.c's own: every open answers HOST-MEDIA-UNBUILT, and nothing of a codec library is compiled.
 *
 * The state is a structure of arrays, by handle (a stream: one decoder and what it gave last). The back end
 * writes a decode's output description (its layout, plane pointers and pitches, colour model, chroma siting,
 * range, matrix, timestamp); media.c answers the host-media- interface from it, and a presenter may read the
 * planes in place (docs/media.md, "Copies"): they are the back end's buffers, which stay as they are until the
 * stream's next decode or its close.
 */
#ifndef CTIL_MEDIA_H
#define CTIL_MEDIA_H

#include <stddef.h>
#include <stdint.h>

#include "ctilrt.h"

/* the build's name before XSPE_MEDIA_HOST (XSPE_WITH_FFMPEG's define) */
#if defined(CTIL_HAVE_FFMPEG) && !defined(CTIL_MEDIA_FFMPEG)
#define CTIL_MEDIA_FFMPEG 1
#endif

enum {
	CTIL_MEDIA_MAX = 16,          /* streams */
	CTIL_MEDIA_PLANES = 8,        /* a picture's planes, or a planar audio frame's channels */
	CTIL_MEDIA_PAD = 64,          /* zero bytes after a staged packet: a bit reader's overread (FFmpeg's
	                               * AV_INPUT_BUFFER_PADDING_SIZE) */
	CTIL_MEDIA_SLOTS = 24         /* picture buffers a stream may hold: H.264's 16 references, its reorder,
	                               * the one shown and the one being decoded */
};
#define CTIL_MEDIA_IN_MAX (64u << 20) /* a packet or picture of 64 MiB at most */

/* host-media- answers (media.lisp) */
enum { CTIL_MEDIA_UNBUILT = -1, CTIL_MEDIA_UNKNOWN = -2, CTIL_MEDIA_FULL = -3, CTIL_MEDIA_INVALID = -4 };

/* codecs, media.lisp's MEDIA- */
enum {
	CTIL_MEDIA_MP3 = 1, CTIL_MEDIA_ATRAC3, CTIL_MEDIA_ATRAC3PLUS, CTIL_MEDIA_JPEG, CTIL_MEDIA_ATRAC9, CTIL_MEDIA_AAC,
	CTIL_MEDIA_H264, CTIL_MEDIA_CODECS
};

/* what a stream gives */
enum { CTIL_MEDIA_KIND_NONE, CTIL_MEDIA_KIND_AUDIO, CTIL_MEDIA_KIND_PICTURE };

/* the layout of a decode's output, as data: ctil_media_layouts below says its planes and subsampling */
enum {
	CTIL_ML_NONE,
	CTIL_ML_YUV420P, CTIL_ML_YUV422P, CTIL_ML_YUV444P, CTIL_ML_YUV440P, CTIL_ML_YUV411P, /* 8-bit planar Y Cb Cr */
	CTIL_ML_GRAY8, CTIL_ML_NV12, CTIL_ML_RGB24, CTIL_ML_RGBA,
	CTIL_ML_S16, CTIL_ML_S16P, CTIL_ML_S32, CTIL_ML_S32P, CTIL_ML_FLT, CTIL_ML_FLTP,     /* audio */
	CTIL_ML_OTHER,      /* one the state has no name for: only the back end converts it */
	CTIL_ML_COUNT
};

struct ctil_media_layout {
	uint8_t planes;     /* pictures: planes; audio: 0 interleaved, 1 a plane a channel */
	uint8_t bytes;      /* a sample's, or a pixel's in a packed plane */
	uint8_t log2_sx;    /* chroma subsampling, horizontal and vertical */
	uint8_t log2_sy;
};
static const struct ctil_media_layout ctil_media_layouts[CTIL_ML_COUNT] = {
	[CTIL_ML_YUV420P] = {3, 1, 1, 1}, [CTIL_ML_YUV422P] = {3, 1, 1, 0}, [CTIL_ML_YUV444P] = {3, 1, 0, 0},
	[CTIL_ML_YUV440P] = {3, 1, 0, 1}, [CTIL_ML_YUV411P] = {3, 1, 2, 0}, [CTIL_ML_GRAY8] = {1, 1, 0, 0},
	[CTIL_ML_NV12] = {2, 1, 1, 1}, [CTIL_ML_RGB24] = {1, 3, 0, 0}, [CTIL_ML_RGBA] = {1, 4, 0, 0},
	[CTIL_ML_S16] = {0, 2, 0, 0}, [CTIL_ML_S16P] = {1, 2, 0, 0}, [CTIL_ML_S32] = {0, 4, 0, 0},
	[CTIL_ML_S32P] = {1, 4, 0, 0}, [CTIL_ML_FLT] = {0, 4, 0, 0}, [CTIL_ML_FLTP] = {1, 4, 0, 0},
};

/* where a picture's chroma samples sit (ITU-T H.273's chroma sample location) */
enum { CTIL_MEDIA_SITING_UNKNOWN, CTIL_MEDIA_SITING_LEFT, CTIL_MEDIA_SITING_CENTER, CTIL_MEDIA_SITING_TOPLEFT };
/* its sample range, and its Y'CbCr matrix */
enum { CTIL_MEDIA_RANGE_UNKNOWN, CTIL_MEDIA_RANGE_LIMITED, CTIL_MEDIA_RANGE_FULL };
enum { CTIL_MEDIA_MATRIX_UNKNOWN, CTIL_MEDIA_MATRIX_BT601, CTIL_MEDIA_MATRIX_BT709, CTIL_MEDIA_MATRIX_BT2020,
       CTIL_MEDIA_MATRIX_RGB };

/* the copies' paths (docs/media.md, "Copies"): each counted, with its bytes, by stream */
enum {
	CTIL_MEDIA_COPY_STAGE,     /* guest memory (or put's bytes) into the stream's staging: the decoder reads it there */
	CTIL_MEDIA_COPY_CONVERT,   /* the planes into guest memory in the pixel format asked: the conversion is the copy */
	CTIL_MEDIA_COPY_PLAIN,     /* a plane into guest memory as it is (grey from a full-range Y) */
	CTIL_MEDIA_COPY_BOUNCE,    /* a converted picture through the stream's bounce buffer: guest memory not one span */
	CTIL_MEDIA_COPY_SAMPLE,    /* audio samples read out one at a time (the HLE's store into guest memory) */
	CTIL_MEDIA_COPY_GROW,      /* staging moved: it grew, or the decoder still held the old one */
	CTIL_MEDIA_COPY_FOREIGN,   /* a picture in the library's own buffers (no slot of ours free): not a copy, but
	                            * not ours to keep */
	CTIL_MEDIA_PATHS
};

struct ctil_media_state {
	/* the stream: 0 codec when the handle is free */
	uint8_t codec[CTIL_MEDIA_MAX];
	uint8_t kind[CTIL_MEDIA_MAX];
	/* the last decode's output, as the back end wrote it */
	uint8_t layout[CTIL_MEDIA_MAX];
	uint8_t color[CTIL_MEDIA_MAX];          /* media.lisp's MEDIA-COLOR- of the coded picture */
	uint8_t components[CTIL_MEDIA_MAX];     /* its colour components, alpha not counted */
	uint8_t siting[CTIL_MEDIA_MAX];
	uint8_t range[CTIL_MEDIA_MAX];
	uint8_t matrix[CTIL_MEDIA_MAX];
	uint32_t width[CTIL_MEDIA_MAX];         /* a picture's, 0 for none */
	uint32_t height[CTIL_MEDIA_MAX];
	uint32_t samples[CTIL_MEDIA_MAX];       /* audio: samples a channel, 0 for none */
	uint32_t channels[CTIL_MEDIA_MAX];
	uint32_t rate[CTIL_MEDIA_MAX];
	const uint8_t *plane[CTIL_MEDIA_PLANES][CTIL_MEDIA_MAX]; /* by plane, then stream */
	int32_t pitch[CTIL_MEDIA_PLANES][CTIL_MEDIA_MAX];
	int64_t pts[CTIL_MEDIA_MAX];            /* the output's packet number (decoders reorder: H.264's B frames) */
	uint64_t packets[CTIL_MEDIA_MAX];       /* packets decoded */
	uint64_t frames[CTIL_MEDIA_MAX];        /* outputs given */
	/* the staged input: the back end's memory, CTIL_MEDIA_PAD bytes past its size */
	uint8_t *in[CTIL_MEDIA_MAX];
	uint32_t in_size[CTIL_MEDIA_MAX];
	/* the copies made, by path then stream */
	uint32_t copies[CTIL_MEDIA_PATHS][CTIL_MEDIA_MAX];
	uint64_t copied[CTIL_MEDIA_PATHS][CTIL_MEDIA_MAX];
};
extern struct ctil_media_state CTIL_N(media);

static inline void ctil_media_count(uint32_t h, int path, uint64_t bytes)
{
	CTIL_N(media).copies[path][h]++;
	CTIL_N(media).copied[path][h] += bytes;
}

/* ---- a back end's side (the none back end is media.c's own) ----
 * open: stream H of CODEC, EXTRA's N bytes its configuration (copied), ALIGN its block size or 0 -> 0, or a
 * CTIL_MEDIA_ answer; it sets the stream's kind. close: H's decoder and buffers gone. room: H's staging with room
 * for N bytes and CTIL_MEDIA_PAD more, what it held before kept -> its memory (also in the state's in and
 * in_size), or NULL. decode: the N bytes staged for H (CTIL_MEDIA_PAD zero bytes after them) -> samples a
 * channel, 1 for a picture, 0 for nothing yet, or a CTIL_MEDIA_ answer; the output described in the state.
 * convert: H's picture into DST (host memory, rows PITCH bytes apart) in media.lisp's MEDIA-PIXEL- FORMAT -> 0,
 * or a CTIL_MEDIA_ answer. */
int32_t CTIL_N(mediab_open)(uint32_t h, uint32_t codec, const uint8_t *extra, uint32_t n, uint32_t align);
void CTIL_N(mediab_close)(uint32_t h);
uint8_t *CTIL_N(mediab_room)(uint32_t h, uint32_t n);
int32_t CTIL_N(mediab_decode)(uint32_t h, uint32_t n);
int32_t CTIL_N(mediab_convert)(uint32_t h, uint8_t *dst, uint32_t pitch, uint32_t format);

#endif
