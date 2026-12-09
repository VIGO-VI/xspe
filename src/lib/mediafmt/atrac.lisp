;;;; atrac.lisp - Sony's ATRAC3, ATRAC3plus and ATRAC9: their configurations and frame starts, as data.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; There is no public specification. The facts are FFmpeg's decoders' reading of the formats ([FFMPEG]
;;;; libavcodec/atrac3.c atrac3_decode_init and decode_channel_sound_unit, atrac3plusdec.c
;;;; atrac3p_decode_frame, atrac3plus.h, atrac9dec.c atrac9_decode_init, atrac9tab.h), facts only, no code:
;;;;   - ATRAC3 in a WAVE file: the 14 bytes of extradata after WAVEFORMATEX (little-endian: 1, the samples a
;;;;     channel, the coding mode twice, the frame factor, 0); its frames 96, 152 or 192 bytes a channel times
;;;;     the frame factor, each channel's sound unit starting with the 6-bit id 28h (in joint stereo the second
;;;;     channel's with the 2-bit 3), then the number of coded QMF bands;
;;;;   - ATRAC3plus: a frame starts with a 0 bit, then channel units, each a 2-bit type (0 mono, 1 stereo, 2
;;;;     extension, 3 the terminator);
;;;;   - ATRAC9: the configuration a Vita SDK hands over (the 4 bytes after a 32-bit version, 12 bytes of
;;;;     extradata): its fields below, the frames a superframe 1 << superframe_index.
;;;; The rest of their frames (the spectral units, the gain control, the tables) is the derived decoder's.

(in-package :lib)

(defmediatable atrac9-rate
  :spec "[FFMPEG] atrac9tab.h at9_tab_samplerates"
  :dims (16)
  :values (11025 12000 16000 22050 24000 32000 44100 48000 44100 48000 64000 88200 96000 128000 176400 192000))

;; samples a frame: 1 << this, by the sample rate's index
(defmediatable atrac9-frame-log2
  :spec "[FFMPEG] atrac9tab.h at9_tab_sri_frame_log2"
  :dims (16)
  :values (6 6 7 7 7 8 8 8 6 6 7 7 7 8 8 8))

;; channels by block configuration: mono, stereo (two blocks), stereo (one), 5.1, 7.1, quad
(defmediatable atrac9-channels
  :spec "[FFMPEG] atrac9tab.h at9_block_layout"
  :dims (6)
  :values (1 2 2 6 8 4))

(defmediasyntax atrac9-config (:spec "[FFMPEG] atrac9dec.c atrac9_decode_init" :root t :layer :bytes)
  (magic (u 8) :equal #xFE)
  (sample-rate-index (u 4))
  (block-config (u 3) :max 5)
  (verification (u 1) :equal 0)
  (frame-bytes-minus1 (u 11))
  (superframe-index (u 2))
  (:check (= (logand superframe-index 1) 0))
  (:let rate (:table atrac9-rate sample-rate-index) :keep t)
  (:let channels (:table atrac9-channels block-config) :keep t)
  (:let frames (ash 1 superframe-index) :keep t)
  (:let superframe-bytes (* (+ frame-bytes-minus1 1) frames) :keep t)
  (:let samples (* frames (ash 1 (:table atrac9-frame-log2 sample-rate-index))) :keep t))

;; the 14 bytes after WAVEFORMATEX in an ATRAC3 WAVE file, little-endian 16-bit words
(defmediasyntax atrac3-wav (:spec "[FFMPEG] atrac3.c atrac3_decode_init (WAV)" :root t :layer :bytes)
  (unknown (ul 16) :doc "1")
  (samples-lo (ul 16))
  (samples-hi (ul 16))
  (coding-mode (ul 16) :doc "1 joint stereo")
  (coding-mode-dup (ul 16))
  (frame-factor (ul 16))
  (zero (ul 16)))

;; a channel's sound unit, as it starts
(defmediasyntax atrac3-unit (:spec "[FFMPEG] atrac3.c decode_channel_sound_unit" :root t :layer :bytes)
  (id (u 6) :equal #x28)
  (bands-coded (u 2) :doc "QMF bands coded, less 1"))

;; an ATRAC3plus frame's channel units, to the terminator
(defmediasyntax atrac3p-frame (:spec "[FFMPEG] atrac3plusdec.c atrac3p_decode_frame, atrac3plus.h" :root t
                               :layer :bytes)
  (start (u 1) :equal 0)
  (:let units 0 :keep t)
  (:let unit-type 0)
  (:while (and (>= (:bits-left) 2) (/= unit-type 3))
    (ch-unit-id (u 2) :local t)
    (:set unit-type ch-unit-id)
    (:when (/= ch-unit-id 3) (:set units (+ units 1)))
    ;; the unit's body: the derived decoder's; the description stops at the first unit
    (:set unit-type 3)))
