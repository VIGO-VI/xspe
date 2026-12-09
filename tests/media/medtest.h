/* medtest.h - what tests/media/fmt.c and bench.c share: a stream file read whole, its packets cut with the
 * parsers derived from src/lib/mediafmt (the build's gen/mfmt.h), a libavcodec decoder.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#ifndef MEDTEST_H
#define MEDTEST_H

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <libavcodec/avcodec.h>

#include "mfmt.h"

struct medtest_file {
	uint8_t *p;
	uint32_t n;
};

static struct medtest_file medtest_read(const char *dir, const char *name)
{
	struct medtest_file f = {NULL, 0};
	char path[1024];
	FILE *fp;
	long n;
	snprintf(path, sizeof path, "%s/%s", dir, name);
	fp = fopen(path, "rb");
	if (!fp)
		return f;
	fseek(fp, 0, SEEK_END);
	n = ftell(fp);
	fseek(fp, 0, SEEK_SET);
	f.p = malloc((size_t)n + AV_INPUT_BUFFER_PADDING_SIZE);
	if (f.p && fread(f.p, 1, (size_t)n, fp) == (size_t)n) {
		f.n = (uint32_t)n;
		memset(f.p + n, 0, AV_INPUT_BUFFER_PADDING_SIZE);
	}
	fclose(fp);
	return f;
}

/* a packet: its span in the file */
struct medtest_pkt {
	uint32_t at, n;
};

/* H.264's access units ([H264] 7.4.1.2.3): a new one before an AUD, SEI, SPS or PPS after a slice, or before a
 * slice whose first_mb_in_slice is 0 after a slice; the start code prefixes kept -> the count */
static int medtest_h264_units(const struct medtest_file *f, struct medtest_pkt *out, int max)
{
	uint32_t at = 0, unit, len, start = 0;
	int count = 0, slice = 0;
	while (mfmt_h264_annexb_next(f->p, f->n, &at, &unit, &len)) {
		int type = f->p[unit] & 31, first_mb0 = len > 1 && (f->p[unit + 1] & 0x80);
		uint32_t prefix = unit >= 4 && f->p[unit - 4] == 0 ? unit - 4 : unit - 3;
		int vcl = type == 1 || type == 5;
		if (slice && ((type >= 6 && type <= 9) || (vcl && first_mb0))) {
			if (count < max) {
				out[count].at = start;
				out[count].n = prefix - start;
			}
			count++;
			start = prefix;
			slice = 0;
		}
		slice |= vcl;
	}
	if (slice) {
		if (count < max) {
			out[count].at = start;
			out[count].n = f->n - start;
		}
		count++;
	}
	return count;
}

/* MP3 frames or ADTS frames as the derived header parsers find them -> the count */
static int medtest_mpa_units(const struct medtest_file *f, struct medtest_pkt *out, int max)
{
	struct mfmt_mpa_header h;
	uint32_t at = 0;
	int64_t i;
	int count = 0;
	while ((i = mfmt_mpa_frames_next(f->p, f->n, &at, &h)) >= 0) {
		if (count < max) {
			out[count].at = (uint32_t)i;
			out[count].n = (uint32_t)h.frame_bytes;
		}
		count++;
	}
	return count;
}

static int medtest_adts_units(const struct medtest_file *f, struct medtest_pkt *out, int max)
{
	struct mfmt_aac_adts h;
	uint32_t at = 0;
	int64_t i;
	int count = 0;
	while ((i = mfmt_aac_adts_next(f->p, f->n, &at, &h)) >= 0) {
		if (count < max) {
			out[count].at = (uint32_t)i;
			out[count].n = (uint32_t)h.aac_frame_length;
		}
		count++;
	}
	return count;
}

static AVCodecContext *medtest_open(const char *name, const uint8_t *extra, int n, int align)
{
	const AVCodec *c = avcodec_find_decoder_by_name(name);
	AVCodecContext *ctx = c ? avcodec_alloc_context3(c) : NULL;
	if (!ctx)
		return NULL;
	if (n) {
		ctx->extradata = av_mallocz((size_t)n + AV_INPUT_BUFFER_PADDING_SIZE);
		memcpy(ctx->extradata, extra, (size_t)n);
		ctx->extradata_size = n;
	}
	ctx->block_align = align;
	if (avcodec_open2(ctx, c, NULL) < 0)
		avcodec_free_context(&ctx);
	return ctx;
}

static void medtest_nofree(void *opaque, uint8_t *data)
{
	(void)opaque;
	(void)data;
}

/* the file as one buffer of libavcodec's: its packets given by reference, as the media state gives its staging
 * (send_packet copies a packet that has none) */
static AVBufferRef *medtest_buf(const struct medtest_file *f)
{
	return av_buffer_create(f->p, f->n + AV_INPUT_BUFFER_PADDING_SIZE, medtest_nofree, NULL, AV_BUFFER_FLAG_READONLY);
}

/* a packet decoded (P in BUF's memory, or BUF NULL) -> 1 with a frame, 0 without, -1 refused */
static int medtest_decode(AVCodecContext *ctx, AVPacket *pkt, AVFrame *fr, AVBufferRef *buf, const uint8_t *p,
			  uint32_t n)
{
	int r;
	if (p && buf) {
		pkt->buf = av_buffer_ref(buf);
		if (!pkt->buf)
			return -1;
	}
	pkt->data = (uint8_t *)p;
	pkt->size = (int)n;
	r = avcodec_send_packet(ctx, p ? pkt : NULL);
	av_packet_unref(pkt);
	if (r < 0 && r != AVERROR(EAGAIN) && r != AVERROR_EOF)
		return -1;
	av_frame_unref(fr);
	r = avcodec_receive_frame(ctx, fr);
	return r == 0 ? 1 : r == AVERROR(EAGAIN) || r == AVERROR_EOF ? 0 : -1;
}

#endif
