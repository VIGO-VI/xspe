/* fmt.c - the parsers derived from the format descriptions (src/lib/mediafmt -> the build's gen/mfmt.h,
 * tools/isagen/mfmt.lisp) read the test streams as FFmpeg's decoders do: the description is complete enough to
 * derive from (docs/media.md, "Format descriptions").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * fmt DATA-DIR. For each stream of tests/media/data, the fields the derived parser gives against what
 * libavcodec reports after decoding the same stream:
 *   qcif.h264  the SPS (profile, level, size after cropping, references, reorder, chroma format and depth,
 *              VUI's range and chroma siting) and the PPS, the access units cut by the derived Annex B framing
 *              and the NAL headers each decoded;
 *   test.jpg   the markers to the scan, the frame header's size, components and sampling (as the pixel format),
 *              the tables' counts;
 *   tone.mp3   every frame found by the derived sync framing back to back to the file's end, each one's rate,
 *              channels, samples and bitrate as the decoder gives them, its layer III side information;
 *   tone.aac   every ADTS frame the same, and an AudioSpecificConfig made from the first frame's fields, parsed
 *              and given to libavcodec for the raw frames, which must decode to the same samples;
 *   ATRAC9     every block configuration and rate's configuration word: libavcodec's rate and channels;
 *   ATRAC3     a WAVE extradata parsed, its frame size accepted by libavcodec.
 */
#define MFMT_PRINT
#include "medtest.h"

static int bad;

#define CHECK(what, got, want)                                                                                      \
	do {                                                                                                            \
		long long g_ = (long long)(got), w_ = (long long)(want);                                                    \
		if (g_ != w_) {                                                                                             \
			printf("FAIL %s: %lld, FFmpeg's %lld\n", what, g_, w_);                                                 \
			bad++;                                                                                                  \
		}                                                                                                           \
	} while (0)

static void h264(const char *dir)
{
	struct medtest_file f = medtest_read(dir, "qcif.h264");
	struct mfmt_h264_sps sps;
	struct mfmt_h264_pps pps;
	struct medtest_pkt units[64];
	uint8_t rbsp[256];
	uint32_t at = 0, unit, len;
	int nals = 0, have_sps = 0, have_pps = 0, n, i, frames = 0;
	AVCodecContext *ctx;
	AVPacket *pkt = av_packet_alloc();
	AVFrame *fr = av_frame_alloc();
	if (!f.p) {
		printf("FAIL: no qcif.h264 in %s\n", dir);
		bad++;
		return;
	}
	while (mfmt_h264_annexb_next(f.p, f.n, &at, &unit, &len)) {
		struct mfmt_h264_nal_unit nal;
		struct mfmt_bits b = {f.p + unit, 8, 0, 0, 0, NULL};
		nals++;
		if (mfmt_h264_nal_unit(&b, &nal) < 0) {
			printf("FAIL NAL %d: its header refused (%s)\n", nals, b.why ? b.why : "short");
			bad++;
			continue;
		}
		if ((nal.nal_unit_type == 7 || nal.nal_unit_type == 8) && len - 1 <= sizeof rbsp) {
			struct mfmt_bits r = {rbsp, 0, 0, 0, 0, NULL};
			r.bits = mfmt_h264_nal_unit_unescape(f.p + unit + 1, len - 1, rbsp) * 8u;
			if (nal.nal_unit_type == 7 && !have_sps) {
				have_sps = mfmt_h264_sps(&r, &sps) == 0;
				printf("sps:");
				mfmt_h264_sps_print(stdout, &sps);
			} else if (nal.nal_unit_type == 8 && have_sps && !have_pps) {
				have_pps = mfmt_h264_pps(&r, (int64_t)sps.chroma_format_idc, &pps) == 0;
				printf("pps:");
				mfmt_h264_pps_print(stdout, &pps);
			}
			if (r.err) {
				printf("FAIL NAL %d (type %u): refused (%s)\n", nals, nal.nal_unit_type, r.why ? r.why : "short");
				bad++;
			}
		}
	}
	if (!have_sps || !have_pps) {
		printf("FAIL H.264: SPS %d, PPS %d\n", have_sps, have_pps);
		bad++;
		return;
	}
	ctx = medtest_open("h264", NULL, 0, 0);
	n = medtest_h264_units(&f, units, 64);
	for (i = 0; ctx && i < n && i < 64; i++)
		frames += medtest_decode(ctx, pkt, fr, NULL, f.p + units[i].at, units[i].n) == 1;
	while (ctx && medtest_decode(ctx, pkt, fr, NULL, NULL, 0) == 1)
		frames++;
	CHECK("H.264 frames", frames, 30);
	CHECK("H.264 access units", n, 30);
	CHECK("SPS width", sps.width, ctx->width);
	CHECK("SPS height", sps.height, ctx->height);
	CHECK("SPS profile_idc", sps.profile_idc, ctx->profile & 0xFF);
	CHECK("SPS level_idc", sps.level_idc, ctx->level);
	CHECK("SPS max_num_ref_frames", sps.max_num_ref_frames, ctx->refs);
	CHECK("SPS max_num_reorder_frames", sps.max_num_reorder_frames, ctx->has_b_frames);
	CHECK("SPS 4:2:0 8-bit", sps.chroma_format_idc == 1 && sps.bit_depth_luma_minus8 == 0,
	      ctx->pix_fmt == AV_PIX_FMT_YUV420P);
	CHECK("SPS full range", sps.video_full_range_flag, ctx->color_range == AVCOL_RANGE_JPEG);
	CHECK("SPS chroma siting", sps.chroma_loc_info_present_flag ? sps.chroma_sample_loc_type_top_field + 1 : 1,
	      ctx->chroma_sample_location);
	if (sps.timing_info_present_flag)
		CHECK("SPS frame rate (time_scale / 2 num_units_in_tick, x1000)",
		      sps.time_scale * 1000LL / (2LL * sps.num_units_in_tick),
		      ctx->framerate.den ? ctx->framerate.num * 1000LL / ctx->framerate.den : 0);
	printf("ok H.264: %d NAL units, %d access units, %d frames; SPS %ux%u profile %u level %u, refs %u, reorder %u; PPS "
	       "CABAC %u, 8x8 %u\n", nals, n, frames, (unsigned)sps.width, (unsigned)sps.height, sps.profile_idc,
	       sps.level_idc, sps.max_num_ref_frames, sps.max_num_reorder_frames, pps.entropy_coding_mode_flag,
	       pps.transform_8x8_mode_flag);
	avcodec_free_context(&ctx);
	av_packet_free(&pkt);
	av_frame_free(&fr);
	free(f.p);
}

static void jpeg(const char *dir)
{
	struct medtest_file f = medtest_read(dir, "test.jpg");
	struct mfmt_jpeg_sof sof;
	uint32_t at = 0, seg, len;
	int code, markers = 0, dqt = 0, dht = 0, codes = 0, have_sof = 0, sos = 0;
	AVCodecContext *ctx;
	AVPacket *pkt = av_packet_alloc();
	AVFrame *fr = av_frame_alloc();
	enum AVPixelFormat want = AV_PIX_FMT_NONE;
	if (!f.p) {
		printf("FAIL: no test.jpg\n");
		bad++;
		return;
	}
	while ((code = mfmt_jpeg_markers_next(f.p, f.n, &at, &seg, &len)) >= 0) {
		struct mfmt_bits b = {f.p + seg, len * 8u, 0, 0, 0, NULL};
		markers++;
		if (code == 0xC0 || code == 0xC1 || code == 0xC2) {
			have_sof = mfmt_jpeg_sof(&b, &sof) == 0;
			printf("sof:");
			mfmt_jpeg_sof_print(stdout, &sof);
		} else if (code == 0xDB) {
			struct mfmt_jpeg_dqt q;
			if (mfmt_jpeg_dqt(&b, &q) == 0)
				dqt += (int)q.tables;
		} else if (code == 0xC4) {
			struct mfmt_jpeg_dht h;
			if (mfmt_jpeg_dht(&b, &h) == 0) {
				dht += (int)h.tables;
				codes += (int)h.codes;
			}
		} else if (code == 0xDA) {
			struct mfmt_jpeg_sos s;
			sos = mfmt_jpeg_sos(&b, &s) == 0;
			break;
		}
		if (b.err && len) {
			printf("FAIL JPEG marker %02X: refused (%s)\n", code, b.why ? b.why : "short");
			bad++;
		}
	}
	ctx = medtest_open("mjpeg", NULL, 0, 0);
	if (!ctx || medtest_decode(ctx, pkt, fr, NULL, f.p, f.n) != 1 || !have_sof || !sos) {
		printf("FAIL JPEG: no frame (SOF %d, SOS %d)\n", have_sof, sos);
		bad++;
		return;
	}
	if (sof.nf == 3 && sof.h[1] == 1 && sof.v[1] == 1 && sof.h[2] == 1 && sof.v[2] == 1)
		want = sof.h[0] == 2 && sof.v[0] == 2 ? AV_PIX_FMT_YUVJ420P : sof.h[0] == 2 && sof.v[0] == 1
		     ? AV_PIX_FMT_YUVJ422P : sof.h[0] == 1 && sof.v[0] == 1 ? AV_PIX_FMT_YUVJ444P : AV_PIX_FMT_NONE;
	CHECK("SOF X", sof.x, fr->width);
	CHECK("SOF Y", sof.y, fr->height);
	CHECK("SOF sampling as the pixel format", want, fr->format);
	CHECK("SOF precision", sof.p, 8);
	printf("ok JPEG: %d markers to the scan, %ux%u, %u components, %d quantisation and %d Huffman tables (%d codes)\n",
	       markers, sof.x, sof.y, sof.nf, dqt, dht, codes);
	avcodec_free_context(&ctx);
	av_packet_free(&pkt);
	av_frame_free(&fr);
	free(f.p);
}

static void mp3(const char *dir)
{
	struct medtest_file f = medtest_read(dir, "tone.mp3");
	struct medtest_pkt units[256];
	int n = f.p ? medtest_mpa_units(&f, units, 256) : 0, i, frames = 0;
	uint32_t end = 0;
	AVCodecContext *ctx = medtest_open("mp3", NULL, 0, 0);
	AVPacket *pkt = av_packet_alloc();
	AVFrame *fr = av_frame_alloc();
	if (n < 2 || !ctx) {
		printf("FAIL MP3: %d frames\n", n);
		bad++;
		return;
	}
	for (i = 0; i < n && i < 256; i++) {
		struct mfmt_mpa_header h;
		struct mfmt_mpa_l3_side side;
		struct mfmt_bits b = {f.p + units[i].at, units[i].n * 8u, 0, 0, 0, NULL};
		if (i > 0 && units[i].at != end) {
			printf("FAIL MP3 frame %d: at %u, the last ended at %u\n", i, units[i].at, end);
			bad++;
		}
		end = units[i].at + units[i].n;
		mfmt_mpa_header(&b, &h);
		{
			struct mfmt_bits s = {f.p + units[i].at + b.pos / 8, (units[i].n - b.pos / 8) * 8u, 0, 0, 0, NULL};
			if (mfmt_mpa_l3_side(&s, h.version != 3, h.channels, &side) < 0 ||
			    side.side_bytes != (h.version == 3 ? (h.channels == 1 ? 17 : 32) : (h.channels == 1 ? 9 : 17))) {
				printf("FAIL MP3 frame %d: side information %lld bytes\n", i, (long long)side.side_bytes);
				bad++;
			}
		}
		if (i == 0) {
			printf("mp3:");
			mfmt_mpa_header_print(stdout, &h);
		}
		if (medtest_decode(ctx, pkt, fr, NULL, f.p + units[i].at, units[i].n) == 1) {
			frames++;
			CHECK("MP3 rate", h.rate, fr->sample_rate);
			CHECK("MP3 channels", h.channels, fr->ch_layout.nb_channels);
			CHECK("MP3 samples", h.samples, fr->nb_samples);
			CHECK("MP3 bitrate", h.kbps * 1000, ctx->bit_rate);
		}
	}
	CHECK("MP3 frames to the file's end", end, f.n);
	printf("ok MP3: %d frames back to back to byte %u, %d decoded, each one's rate, channels, samples and bitrate as "
	       "FFmpeg's, side information read\n", n, end, frames);
	avcodec_free_context(&ctx);
	av_packet_free(&pkt);
	av_frame_free(&fr);
	free(f.p);
}

static void aac(const char *dir)
{
	struct medtest_file f = medtest_read(dir, "tone.aac");
	struct medtest_pkt units[256];
	struct mfmt_aac_adts first;
	struct mfmt_aac_asc asc;
	int n = f.p ? medtest_adts_units(&f, units, 256) : 0, i, frames = 0, same = 0;
	uint32_t end = 0;
	uint8_t cfg[2];
	AVCodecContext *ctx = medtest_open("aac", NULL, 0, 0), *raw;
	AVPacket *pkt = av_packet_alloc();
	AVFrame *fr = av_frame_alloc(), *fr2 = av_frame_alloc();
	if (n < 2 || !ctx) {
		printf("FAIL AAC: %d frames\n", n);
		bad++;
		return;
	}
	{
		struct mfmt_bits b = {f.p + units[0].at, 56, 0, 0, 0, NULL};
		mfmt_aac_adts(&b, &first);
	}
	/* AudioSpecificConfig from the ADTS fields ([AAC4] 1.A.2.2: the object type is profile + 1), parsed back */
	cfg[0] = (uint8_t)((first.profile_object_type + 1) << 3 | first.sampling_frequency_index >> 1);
	cfg[1] = (uint8_t)((first.sampling_frequency_index & 1) << 7 | first.channel_configuration << 3);
	{
		struct mfmt_bits b = {cfg, 16, 0, 0, 0, NULL};
		if (mfmt_aac_asc(&b, &asc) < 0) {
			printf("FAIL AAC: AudioSpecificConfig refused\n");
			bad++;
		}
		printf("asc:");
		mfmt_aac_asc_print(stdout, &asc);
	}
	raw = medtest_open("aac", cfg, 2, 0);
	for (i = 0; i < n && i < 256; i++) {
		struct mfmt_aac_adts h;
		struct mfmt_bits b = {f.p + units[i].at, units[i].n * 8u, 0, 0, 0, NULL};
		uint32_t head;
		if (i > 0 && units[i].at != end) {
			printf("FAIL ADTS frame %d: at %u, the last ended at %u\n", i, units[i].at, end);
			bad++;
		}
		end = units[i].at + units[i].n;
		mfmt_aac_adts(&b, &h);
		head = b.pos / 8;
		if (medtest_decode(ctx, pkt, fr, NULL, f.p + units[i].at, units[i].n) == 1) {
			frames++;
			CHECK("ADTS rate", h.rate, fr->sample_rate);
			CHECK("ADTS channels", h.channel_configuration, fr->ch_layout.nb_channels);
			CHECK("ADTS samples", h.samples, fr->nb_samples);
			CHECK("ADTS object type", h.profile_object_type, ctx->profile);
		}
		/* the raw frame, its ADTS header left out, through the decoder opened with the derived config */
		if (raw && medtest_decode(raw, pkt, fr2, NULL, f.p + units[i].at + head, units[i].n - head) == 1 &&
		    fr->nb_samples == fr2->nb_samples &&
		    !memcmp(fr->extended_data[0], fr2->extended_data[0], (size_t)fr->nb_samples * 4))
			same++;
	}
	CHECK("ADTS frames to the file's end", end, f.n);
	CHECK("AudioSpecificConfig rate", asc.rate, raw ? raw->sample_rate : 0);
	CHECK("raw frames decoded as their ADTS frames", same, frames);
	printf("ok AAC: %d ADTS frames back to back to byte %u, %d decoded, each as FFmpeg's; the AudioSpecificConfig "
	       "derived from them decodes the raw frames to the same samples\n", n, end, frames);
	avcodec_free_context(&ctx);
	avcodec_free_context(&raw);
	av_packet_free(&pkt);
	av_frame_free(&fr);
	av_frame_free(&fr2);
	free(f.p);
}

static void atrac(void)
{
	int sri, cfg, ok = 0;
	for (cfg = 0; cfg < 6; cfg++)
		for (sri = 0; sri < 16; sri++) {
			/* version 2, then FEh, sri 4, config 3, 0, frame bytes - 1 = 383 (11), superframe index 2 */
			uint32_t w = 0xFEu << 24 | (uint32_t)sri << 20 | (uint32_t)cfg << 17 | 383u << 5 | 2u << 3;
			uint8_t extra[12] = {2, 0, 0, 0, (uint8_t)(w >> 24), (uint8_t)(w >> 16), (uint8_t)(w >> 8), (uint8_t)w,
					     0, 0, 0, 0};
			struct mfmt_atrac9_config c;
			struct mfmt_bits b = {extra + 4, 32, 0, 0, 0, NULL};
			AVCodecContext *ctx;
			if (mfmt_atrac9_config(&b, &c) < 0) {
				printf("FAIL ATRAC9 config %d rate %d: refused (%s)\n", cfg, sri, b.why ? b.why : "short");
				bad++;
				continue;
			}
			ctx = medtest_open("atrac9", extra, 12, (int)c.superframe_bytes);
			if (!ctx) {
				printf("FAIL ATRAC9 config %d rate %d: FFmpeg refuses it\n", cfg, sri);
				bad++;
				continue;
			}
			CHECK("ATRAC9 rate", c.rate, ctx->sample_rate);
			CHECK("ATRAC9 channels", c.channels, ctx->ch_layout.nb_channels);
			ok += c.rate == ctx->sample_rate && c.channels == ctx->ch_layout.nb_channels;
			avcodec_free_context(&ctx);
		}
	{
		/* ATRAC3 in a WAVE file: 1, 1024 samples, joint stereo twice, frame factor 1, 0 */
		static const uint8_t wav[14] = {1, 0, 0, 4, 0, 0, 1, 0, 1, 0, 1, 0, 0, 0};
		struct mfmt_atrac3_wav w;
		struct mfmt_bits b = {wav, 112, 0, 0, 0, NULL};
		AVCodecContext *ctx;
		const AVCodec *c = avcodec_find_decoder_by_name("atrac3");
		if (mfmt_atrac3_wav(&b, &w) < 0 || w.coding_mode != 1 || w.frame_factor != 1 ||
		    (w.samples_lo | w.samples_hi << 16) != 1024) {
			printf("FAIL ATRAC3 WAVE extradata\n");
			bad++;
		}
		/* its frames: 192 bytes a channel times the frame factor, as the decoder requires */
		ctx = c ? avcodec_alloc_context3(c) : NULL;
		if (ctx) {
			ctx->extradata = av_mallocz(14 + AV_INPUT_BUFFER_PADDING_SIZE);
			memcpy(ctx->extradata, wav, 14);
			ctx->extradata_size = 14;
			ctx->block_align = (int)(192 * 2 * w.frame_factor);
			av_channel_layout_default(&ctx->ch_layout, 2);
			ctx->sample_rate = 44100;
			CHECK("ATRAC3 WAVE frame size accepted", avcodec_open2(ctx, c, NULL) >= 0, 1);
			avcodec_free_context(&ctx);
		}
	}
	printf("ok ATRAC9: %d configuration words (6 block configurations x 16 rates) read as FFmpeg reads them; ATRAC3's "
	       "WAVE extradata\n", ok);
}

/* H.264's slice headers (7.3.3), derived, on every slice of FILE: each read to its slice data (CABAC's alignment
 * bits all ones), SLICES a picture covering it from macroblock 0 up; each picture's slice type, IDR and POC held to
 * libavcodec's decode of the same access units (its frames' picture type and key flag, their output order) */
static void slice_headers(const char *dir, const char *file, int slices)
{
	struct medtest_file f = medtest_read(dir, file);
	struct mfmt_h264_sps sps;
	struct mfmt_h264_pps pps;
	static struct medtest_pkt au[64];
	int kind[64], idr[64], poc[64], n, i, have = 0, total = 0, out = 0, last_poc = -1, ok = 1;
	uint8_t rbsp[256];
	AVCodecContext *ctx;
	AVPacket *pkt = av_packet_alloc();
	AVFrame *fr = av_frame_alloc();
	if (!f.p) {
		printf("FAIL: no %s\n", file);
		bad++;
		return;
	}
	n = medtest_h264_units(&f, au, 64);
	for (i = 0; i < n && ok; i++) {
		uint32_t at = au[i].at, unit, len, end = au[i].at + au[i].n;
		int count = 0, next_mb = 0;
		while (ok && at < end && mfmt_h264_annexb_next(f.p, end, &at, &unit, &len)) {
			struct mfmt_h264_nal_unit nal;
			struct mfmt_bits b = {f.p + unit, 8, 0, 0, 0, NULL};
			struct mfmt_bits r = {rbsp, 0, 0, 0, 0, NULL};
			struct mfmt_h264_slice_header sh;
			if (mfmt_h264_nal_unit(&b, &nal) < 0)
				continue;
			r.bits = mfmt_h264_nal_unit_unescape(f.p + unit + 1, len - 1 < sizeof rbsp ? len - 1 : sizeof rbsp, rbsp) * 8u;
			if (nal.nal_unit_type == 7)
				have |= mfmt_h264_sps(&r, &sps) == 0;
			else if (nal.nal_unit_type == 8 && (have & 1))
				have |= (mfmt_h264_pps(&r, (int64_t)sps.chroma_format_idc, &pps) == 0) << 1;
			if ((nal.nal_unit_type != 1 && nal.nal_unit_type != 5) || have != 3)
				continue;
			if (mfmt_h264_slice_header(&r, nal.nal_unit_type, nal.nal_ref_idc, sps.chroma_format_idc,
						   sps.separate_colour_plane_flag, sps.log2_max_frame_num_minus4,
						   sps.frame_mbs_only_flag, sps.pic_order_cnt_type,
						   sps.log2_max_pic_order_cnt_lsb_minus4, sps.delta_pic_order_always_zero_flag,
						   pps.bottom_field_pic_order_in_frame_present_flag,
						   pps.redundant_pic_cnt_present_flag, pps.weighted_pred_flag, pps.weighted_bipred_idc,
						   pps.entropy_coding_mode_flag, pps.deblocking_filter_control_present_flag,
						   pps.num_ref_idx_l0_default_active_minus1, pps.num_ref_idx_l1_default_active_minus1,
						   pps.num_slice_groups_minus1, pps.slice_group_map_type, &sh) < 0 ||
			    (count && (int)sh.first_mb_in_slice <= next_mb) || (!count && sh.first_mb_in_slice) ||
			    (sh.idr && sh.frame_num)) {
				printf("FAIL %s access unit %d slice %d: %s (first macroblock %u)\n", file, i, count,
				       r.why ? r.why : "out of order", sh.first_mb_in_slice);
				ok = 0;
				break;
			}
			next_mb = (int)sh.first_mb_in_slice;
			if (!count) {
				kind[i] = (int)sh.kind;
				idr[i] = (int)sh.idr;
				poc[i] = (int)sh.pic_order_cnt_lsb;
			}
			count++;
			total++;
		}
		if (ok && count != slices) {
			printf("FAIL %s access unit %d: %d slices, want %d\n", file, i, count, slices);
			ok = 0;
		}
	}
	/* libavcodec's frames, in output order, each with the access unit it came from (its packet's pts) */
	ctx = medtest_open("h264", NULL, 0, 0);
	for (i = 0; ok && ctx && i <= n; i++) {
		int got;
		if (i < n)
			pkt->pts = i;
		got = medtest_decode(ctx, pkt, fr, NULL, i < n ? f.p + au[i].at : NULL, i < n ? au[i].n : 0);
		while (got == 1) {
			int a = (int)fr->pts, want = kind[a] == 2 ? AV_PICTURE_TYPE_I : kind[a] == 1 ? AV_PICTURE_TYPE_B
						       : AV_PICTURE_TYPE_P;
			if (a < 0 || a >= n || fr->pict_type != want || !!(fr->flags & AV_FRAME_FLAG_KEY) != idr[a] ||
			    poc[a] <= last_poc) {
				printf("FAIL %s output %d (access unit %d): type %d key %d, derived slice type %d IDR %d POC %d "
				       "after %d\n", file, out, a, fr->pict_type, !!(fr->flags & AV_FRAME_FLAG_KEY), kind[a], idr[a],
				       poc[a], last_poc);
				ok = 0;
				break;
			}
			last_poc = poc[a];
			out++;
			got = i < n ? 0 : medtest_decode(ctx, pkt, fr, NULL, NULL, 0);
		}
	}
	if (ok && out != n) {
		printf("FAIL %s: %d outputs of %d access units\n", file, out, n);
		ok = 0;
	}
	if (!ok)
		bad++;
	else
		printf("ok %s: %d slice headers read to their slice data, %d a picture from macroblock 0; each picture's "
		       "type, IDR and POC order as libavcodec's %d frames\n", file, total, slices, out);
	avcodec_free_context(&ctx);
	av_frame_free(&fr);
	av_packet_free(&pkt);
}

int main(int argc, char **argv)
{
	const char *dir = argc > 1 ? argv[1] : ".";
	av_log_set_level(AV_LOG_FATAL);
	h264(dir);
	slice_headers(dir, "qcif.h264", 1);
	slice_headers(dir, "slices.h264", 4);
	jpeg(dir);
	mp3(dir);
	aac(dir);
	atrac();
	if (bad)
		printf("FAIL: %d\n", bad);
	return bad != 0;
}
