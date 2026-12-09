/* atrac.c - media_atrac: FFmpeg's FATE samples of ATRAC3 (a WAVE file) and ATRAC3plus (an OpenMG file) read with
 * the parsers derived from src/lib/mediafmt/atrac.lisp, as libavformat reads them, and decoded as FATE holds
 * them: every sample within 1 of FATE's PCM (FATE's "oneoff" comparison). The samples come from the package
 * cache (cmake/mediasamples.cmake, -DXSPE_MEDIA_SAMPLES=ON), never from git.
 * SPDX-License-Identifier: GPL-3.0-or-later
 * Usage: media_atrac ATRAC3.wav ATRAC3.pcm ATRAC3P.oma ATRAC3P.pcm
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <libavcodec/avcodec.h>
#include <libavutil/channel_layout.h>

#include "mfmt.h"

struct file {
	uint8_t *p;
	uint32_t n;
};

static struct file slurp(const char *path)
{
	struct file f = {NULL, 0};
	FILE *fp = fopen(path, "rb");
	long n;
	if (!fp || fseek(fp, 0, SEEK_END) || (n = ftell(fp)) < 0 || fseek(fp, 0, SEEK_SET))
		return f;
	f.p = calloc(1, (size_t)n + AV_INPUT_BUFFER_PADDING_SIZE);
	if (f.p && fread(f.p, 1, (size_t)n, fp) == (size_t)n)
		f.n = (uint32_t)n;
	fclose(fp);
	return f;
}

static uint32_t le16(const uint8_t *p)
{
	return p[0] | (uint32_t)p[1] << 8;
}

static uint32_t le32(const uint8_t *p)
{
	return le16(p) | le16(p + 2) << 16;
}

/* the frames FRAMES (each N bytes) decoded by CODEC as FATE decodes them (float to 16 bits, rounded and
 * clipped, interleaved), held to REF -> the samples that differ by more than 1, or -1 */
static long decode(const char *codec, const uint8_t *extra, int extra_n, int channels, int rate, const uint8_t *frames,
		   uint32_t count, uint32_t n, const struct file *ref, long *compared, int *worst)
{
	const AVCodec *c = avcodec_find_decoder_by_name(codec);
	AVCodecContext *ctx = c ? avcodec_alloc_context3(c) : NULL;
	AVPacket *pkt = av_packet_alloc();
	AVFrame *fr = av_frame_alloc();
	long off = 0, bad = 0, at = 0;
	uint32_t i;
	if (!ctx || !pkt || !fr)
		return -1;
	if (extra_n) {
		ctx->extradata = av_mallocz((size_t)extra_n + AV_INPUT_BUFFER_PADDING_SIZE);
		memcpy(ctx->extradata, extra, (size_t)extra_n);
		ctx->extradata_size = extra_n;
	}
	ctx->block_align = (int)n;
	ctx->sample_rate = rate;
	av_channel_layout_default(&ctx->ch_layout, channels);
	if (avcodec_open2(ctx, c, NULL) < 0) {
		printf("%s: not opened\n", codec);
		return -1;
	}
	*worst = 0;
	for (i = 0; i < count; i++) {
		pkt->data = (uint8_t *)frames + (size_t)i * n;
		pkt->size = (int)n;
		if (avcodec_send_packet(ctx, pkt) < 0) {
			printf("%s: frame %u refused\n", codec, i);
			return -1;
		}
		while (avcodec_receive_frame(ctx, fr) == 0) {
			int s, ch;
			for (s = 0; s < fr->nb_samples; s++)
				for (ch = 0; ch < channels; ch++) {
					float v = ((const float *)fr->extended_data[ch])[s] * 32768.0f;
					long q = v >= 32767.0f ? 32767 : v <= -32768.0f ? -32768 : lrintf(v), d;
					if ((uint32_t)(at + 2) > ref->n)
						break;
					d = labs(q - (int16_t)le16(ref->p + at));
					at += 2;
					*worst = d > *worst ? (int)d : *worst;
					bad += d > 1;
					off++;
				}
		}
	}
	*compared = off;
	av_frame_free(&fr);
	av_packet_free(&pkt);
	avcodec_free_context(&ctx);
	return bad;
}

static int atrac3(const char *wav_path, const char *pcm_path)
{
	struct file wav = slurp(wav_path), pcm = slurp(pcm_path);
	uint32_t at = 12, channels = 0, rate = 0, align = 0, data = 0, data_n = 0, i, units = 0;
	const uint8_t *extra = NULL;
	struct mfmt_atrac3_wav w;
	long bad, compared;
	int worst;
	if (wav.n < 12 || memcmp(wav.p, "RIFF", 4) || memcmp(wav.p + 8, "WAVE", 4) || !pcm.n) {
		printf("FAIL ATRAC3: %s is not a WAVE file\n", wav_path);
		return 1;
	}
	/* the RIFF chunks: fmt (WAVEFORMATEX, its 14 bytes of extradata) and data (cut short in FATE's file) */
	while (at + 8 <= wav.n) {
		uint32_t size = le32(wav.p + at + 4);
		if (!memcmp(wav.p + at, "fmt ", 4) && size >= 18 + 14 && le16(wav.p + at + 8) == 0x270 &&
		    le16(wav.p + at + 24) == 14) {
			channels = le16(wav.p + at + 10);
			rate = le32(wav.p + at + 12);
			align = le16(wav.p + at + 20);
			extra = wav.p + at + 26;
		} else if (!memcmp(wav.p + at, "data", 4)) {
			data = at + 8;
			data_n = size < wav.n - data ? size : wav.n - data;
			break;
		}
		at += 8 + size + (size & 1);
	}
	if (!extra || !data) {
		printf("FAIL ATRAC3: no fmt chunk of ATRAC3 (0x270) with its extradata, or no data\n");
		return 1;
	}
	{
		struct mfmt_bits b = {extra, 14 * 8, 0, 0, 0, NULL};
		if (mfmt_atrac3_wav(&b, &w) < 0 || w.unknown != 1 || w.coding_mode != w.coding_mode_dup ||
		    !w.frame_factor || align % (w.frame_factor * channels) ||
		    (align / (w.frame_factor * channels) != 96 && align / (w.frame_factor * channels) != 152 &&
		     align / (w.frame_factor * channels) != 192)) {
			printf("FAIL ATRAC3: the WAVE extradata (coding mode %u, frame factor %u) against block align %u\n",
			       w.coding_mode, w.frame_factor, align);
			return 1;
		}
	}
	/* each frame: the first channel's sound unit starts with id 28h */
	for (i = 0; i + align <= data_n; i += align) {
		struct mfmt_bits b = {wav.p + data + i, 8 * 8, 0, 0, 0, NULL};
		struct mfmt_atrac3_unit u;
		if (mfmt_atrac3_unit(&b, &u) < 0) {
			printf("FAIL ATRAC3: frame %u: no sound unit (%s)\n", i / align, b.why ? b.why : "?");
			return 1;
		}
		units++;
	}
	bad = decode("atrac3", extra, 14, (int)channels, (int)rate, wav.p + data, data_n / align, align, &pcm, &compared,
		     &worst);
	if (bad != 0 || compared * 2 != (long)pcm.n) {
		printf("FAIL ATRAC3: %ld of %ld samples more than 1 from FATE's (worst %d), FATE has %u\n", bad, compared,
		       worst, pcm.n / 2);
		return 1;
	}
	printf("ok ATRAC3 (FATE mc_sich_at3_132_small.wav): %u channels, %u Hz, joint stereo %u, frame factor %u, %u "
	       "frames of %u bytes each starting with a sound unit; %ld samples within %d of FATE's\n",
	       channels, rate, w.coding_mode, w.frame_factor, units, align, compared, worst);
	return 0;
}

static int atrac3p(const char *oma_path, const char *pcm_path)
{
	struct file oma = slurp(oma_path), pcm = slurp(pcm_path);
	uint32_t at = 0, i, frames = 0;
	struct mfmt_oma_ea3 e;
	long bad, compared, units = 0;
	int worst;
	if (!oma.n || !pcm.n)
		return 1;
	/* an ID3v2 tag of its own ("ea3", its size in 7-bit bytes) before the EA3 header, when there is one */
	if (oma.n > 10 && !memcmp(oma.p, "ea3", 3))
		at = 10 + ((uint32_t)oma.p[6] << 21 | (uint32_t)oma.p[7] << 14 | (uint32_t)oma.p[8] << 7 | oma.p[9]);
	{
		struct mfmt_bits b = {oma.p + at, 96 * 8, 0, 0, 0, NULL};
		if (at + 96 > oma.n || mfmt_oma_ea3(&b, &e) < 0 || e.codec_id != 1 || !e.atrac3p_channels || !e.rate) {
			printf("FAIL ATRAC3plus: the EA3 header (%s)\n", b.why ? b.why : "not ATRAC3plus");
			return 1;
		}
	}
	at += 96;
	for (i = at; i + e.atrac3p_frame_bytes <= oma.n; i += (uint32_t)e.atrac3p_frame_bytes) {
		struct mfmt_bits b = {oma.p + i, (uint64_t)e.atrac3p_frame_bytes * 8, 0, 0, 0, NULL};
		struct mfmt_atrac3p_frame f;
		if (mfmt_atrac3p_frame(&b, &f) < 0 || f.units < 1) {
			printf("FAIL ATRAC3plus: frame %u (%s)\n", frames, b.why ? b.why : "no channel unit");
			return 1;
		}
		units += f.units;
		frames++;
	}
	bad = decode("atrac3plus", NULL, 0, (int)e.atrac3p_channels, (int)e.rate, oma.p + at, frames,
		     (uint32_t)e.atrac3p_frame_bytes, &pcm, &compared, &worst);
	if (bad != 0 || compared * 2 != (long)pcm.n) {
		printf("FAIL ATRAC3plus: %ld of %ld samples more than 1 from FATE's (worst %d), FATE has %u\n", bad, compared,
		       worst, pcm.n / 2);
		return 1;
	}
	printf("ok ATRAC3plus (FATE at3p_sample1.oma): EA3 header, channel id %lld (%lld channels), %lld Hz, %u frames "
	       "of %lld bytes, each starting with a channel unit; %ld samples within %d of FATE's\n",
	       (long long)e.channel_id, (long long)e.atrac3p_channels, (long long)e.rate, frames,
	       (long long)e.atrac3p_frame_bytes, compared, worst);
	return 0;
}

int main(int argc, char **argv)
{
	if (argc < 5)
		return 2;
	av_log_set_level(AV_LOG_ERROR);
	return atrac3(argv[1], argv[2]) | atrac3p(argv[3], argv[4]);
}
