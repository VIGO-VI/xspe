;;;; h264.lisp - H.264's byte stream, NAL units and parameter sets, as data ([H264] 7.3, Annex B, Annex E).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The syntax tables of [H264] transcribed (syntax.lisp's vocabulary): the byte stream's start codes (B.1),
;;;; the NAL unit with its emulation prevention (7.3.1, 7.4.1), the sequence parameter set with its scaling
;;;; lists and VUI (7.3.2.1.1, 7.3.2.1.1.1, E.1.1, E.1.2), the picture parameter set (7.3.2.2), the RBSP
;;;; trailing bits (7.3.2.11), and what the semantics infer for an element not present (7.4.2.1.1) and derive
;;;; (the cropped size, 7.4.2.1.1's frame_crop_*_offset with Table 6-1's SubWidthC and SubHeightC). The slice
;;;; header (7.3.3) and the macroblock layer (7.3.4, 7.3.5: CAVLC 9.2, CABAC 9.3) come with a derived decoder
;;;; (docs/media.md, "Deriving codecs").

(in-package :lib)

(defmediaframing h264-annexb
  :spec "[H264] B.1.1, B.2"
  :kind :start-code :prefix #x000001 :prefix-bytes 3   ; a zero_byte before it makes the 4-byte form
  :unit h264-nal-unit
  :dispatch ((7 h264-sps) (8 h264-pps)))               ; nal_unit_type -> its RBSP (Table 7-1)

(defmediasyntax h264-nal-unit
    (:spec "[H264] 7.3.1" :root t :layer :bytes
     ;; within the payload, a byte 03h after two zero bytes is emulation_prevention_three_byte, dropped:
     ;; what remains is the RBSP (7.4.1)
     :payload (:escaped :zeros 2 :byte 3))
  (forbidden-zero-bit (u 1) :equal 0)
  (nal-ref-idc (u 2))
  (nal-unit-type (u 5))
  (:when (member nal-unit-type 14 20 21)
    ;; nal_unit_header_svc_extension (G.7.3.1.1), _3davc_ (J.7.3.1.1), _mvc_ (H.7.3.1.1): their 23 bits
    (extension-flag (u 1))
    (extension-header (u 23) :doc "the extension's header, not described yet")))

(defmediasyntax h264-rbsp-trailing-bits (:spec "[H264] 7.3.2.11")
  (rbsp-stop-one-bit (u 1) :equal 1 :local t)
  (:while (/= (mod (:bit-pos) 8) 0)
    (rbsp-alignment-zero-bit (u 1) :equal 0 :local t)))

;; ScalingList4x4 and 8x8: delta-coded, read to the end or to a zero (7.3.2.1.1.1); kept by the decoder
(defmediasyntax h264-scaling-list (:spec "[H264] 7.3.2.1.1.1" :params (size))
  (:let last-scale 8)
  (:let next-scale 8)
  (:repeat (j size :max 64)
    (:when (/= next-scale 0)
      (delta-scale (se) :min -128 :max 127)
      (:set next-scale (mod (+ last-scale delta-scale 256) 256)))
    (:set last-scale (if (= next-scale 0) last-scale next-scale))))

(defmediasyntax h264-hrd (:spec "[H264] E.1.2")
  (cpb-cnt-minus1 (ue) :max 31)
  (bit-rate-scale (u 4))
  (cpb-size-scale (u 4))
  (:repeat (sched-sel-idx (+ cpb-cnt-minus1 1) :max 32)
    (bit-rate-value-minus1 (ue))
    (cpb-size-value-minus1 (ue))
    (cbr-flag (u 1)))
  (initial-cpb-removal-delay-length-minus1 (u 5))
  (cpb-removal-delay-length-minus1 (u 5))
  (dpb-output-delay-length-minus1 (u 5))
  (time-offset-length (u 5)))

(defmediasyntax h264-sps (:spec "[H264] 7.3.2.1.1, 7.3.2.1, E.1.1" :root t :layer :rbsp)
  (profile-idc (u 8))
  (constraint-set0-flag (u 1))
  (constraint-set1-flag (u 1))
  (constraint-set2-flag (u 1))
  (constraint-set3-flag (u 1))
  (constraint-set4-flag (u 1))
  (constraint-set5-flag (u 1))
  (reserved-zero-2bits (u 2) :equal 0)
  (level-idc (u 8))
  (seq-parameter-set-id (ue) :max 31)
  ;; the High profiles and those built on them (7.3.2.1.1)
  (:when (member profile-idc 100 110 122 244 44 83 86 118 128 138 139 134 135)
    (chroma-format-idc (ue) :max 3 :default 1)              ; 7.4.2.1.1: 1 (4:2:0) when not present
    (:when (= chroma-format-idc 3)
      (separate-colour-plane-flag (u 1)))
    (bit-depth-luma-minus8 (ue) :max 6)
    (bit-depth-chroma-minus8 (ue) :max 6)
    (qpprime-y-zero-transform-bypass-flag (u 1))
    (seq-scaling-matrix-present-flag (u 1))
    (:when seq-scaling-matrix-present-flag
      (:repeat (i (if (/= chroma-format-idc 3) 8 12) :max 12)
        (seq-scaling-list-present-flag (u 1))
        (:when seq-scaling-list-present-flag
          (:sub h264-scaling-list (if (< i 6) 16 64))))))
  (log2-max-frame-num-minus4 (ue) :max 12)
  (pic-order-cnt-type (ue) :max 2)
  (:when (= pic-order-cnt-type 0)
    (log2-max-pic-order-cnt-lsb-minus4 (ue) :max 12))
  (:when (= pic-order-cnt-type 1)
    (delta-pic-order-always-zero-flag (u 1))
    (offset-for-non-ref-pic (se))
    (offset-for-top-to-bottom-field (se))
    (num-ref-frames-in-pic-order-cnt-cycle (ue) :max 255)
    (:repeat (i num-ref-frames-in-pic-order-cnt-cycle :max 256)
      (offset-for-ref-frame (se))))
  (max-num-ref-frames (ue) :max 16)
  (gaps-in-frame-num-value-allowed-flag (u 1))
  (pic-width-in-mbs-minus1 (ue))
  (pic-height-in-map-units-minus1 (ue))
  (frame-mbs-only-flag (u 1))
  (:when (not frame-mbs-only-flag)
    (mb-adaptive-frame-field-flag (u 1)))
  (direct-8x8-inference-flag (u 1))
  (frame-cropping-flag (u 1))
  (:when frame-cropping-flag
    (frame-crop-left-offset (ue))
    (frame-crop-right-offset (ue))
    (frame-crop-top-offset (ue))
    (frame-crop-bottom-offset (ue)))
  (vui-parameters-present-flag (u 1))
  (:when vui-parameters-present-flag
    ;; vui_parameters() (E.1.1), in line: its elements are the SPS's
    (aspect-ratio-info-present-flag (u 1))
    (:when aspect-ratio-info-present-flag
      (aspect-ratio-idc (u 8))
      (:when (= aspect-ratio-idc 255)                       ; Extended_SAR (Table E-1)
        (sar-width (u 16))
        (sar-height (u 16))))
    (overscan-info-present-flag (u 1))
    (:when overscan-info-present-flag
      (overscan-appropriate-flag (u 1)))
    (video-signal-type-present-flag (u 1))
    (:when video-signal-type-present-flag
      (video-format (u 3) :default 5)                       ; E.2.1: 5, unspecified
      (video-full-range-flag (u 1))
      (colour-description-present-flag (u 1))
      (:when colour-description-present-flag
        (colour-primaries (u 8) :default 2)                 ; E.2.1: 2, unspecified ([H273])
        (transfer-characteristics (u 8) :default 2)
        (matrix-coefficients (u 8) :default 2)))
    (chroma-loc-info-present-flag (u 1))
    (:when chroma-loc-info-present-flag
      (chroma-sample-loc-type-top-field (ue) :max 5)
      (chroma-sample-loc-type-bottom-field (ue) :max 5))
    (timing-info-present-flag (u 1))
    (:when timing-info-present-flag
      (num-units-in-tick (u 32))
      (time-scale (u 32))
      (fixed-frame-rate-flag (u 1)))
    (nal-hrd-parameters-present-flag (u 1))
    (:when nal-hrd-parameters-present-flag (:sub h264-hrd))
    (vcl-hrd-parameters-present-flag (u 1))
    (:when vcl-hrd-parameters-present-flag (:sub h264-hrd))
    (:when (or nal-hrd-parameters-present-flag vcl-hrd-parameters-present-flag)
      (low-delay-hrd-flag (u 1)))
    (pic-struct-present-flag (u 1))
    (bitstream-restriction-flag (u 1))
    (:when bitstream-restriction-flag
      (motion-vectors-over-pic-boundaries-flag (u 1))
      (max-bytes-per-pic-denom (ue) :max 16)
      (max-bits-per-mb-denom (ue) :max 16)
      (log2-max-mv-length-horizontal (ue) :max 15)
      (log2-max-mv-length-vertical (ue) :max 15)
      (max-num-reorder-frames (ue) :max 16)
      (max-dec-frame-buffering (ue) :max 16)))
  (:sub h264-rbsp-trailing-bits)
  ;; derived (7.4.2.1.1, Table 6-1): the picture's size after cropping
  (:let chroma-array-type (if separate-colour-plane-flag 0 chroma-format-idc) :keep t)
  (:let sub-width-c (if (= chroma-format-idc 3) 1 2))
  (:let sub-height-c (if (= chroma-format-idc 1) 2 1))
  (:let crop-unit-x (if (= chroma-array-type 0) 1 sub-width-c))
  (:let crop-unit-y (* (if (= chroma-array-type 0) 1 sub-height-c) (- 2 frame-mbs-only-flag)))
  (:let width (- (* (+ pic-width-in-mbs-minus1 1) 16)
                 (* crop-unit-x (+ frame-crop-left-offset frame-crop-right-offset))) :keep t)
  (:let height (- (* (+ pic-height-in-map-units-minus1 1) 16 (- 2 frame-mbs-only-flag))
                  (* crop-unit-y (+ frame-crop-top-offset frame-crop-bottom-offset))) :keep t))

(defmediasyntax h264-pps (:spec "[H264] 7.3.2.2" :root t :layer :rbsp :params (chroma-format-idc))
  (pic-parameter-set-id (ue) :max 255)
  (seq-parameter-set-id (ue) :max 31)
  (entropy-coding-mode-flag (u 1))
  (bottom-field-pic-order-in-frame-present-flag (u 1))
  (num-slice-groups-minus1 (ue) :max 7)
  (:when (> num-slice-groups-minus1 0)
    (slice-group-map-type (ue) :max 6)
    (:when (= slice-group-map-type 0)
      (:repeat (i-group (+ num-slice-groups-minus1 1) :max 8)
        (run-length-minus1 (ue))))
    (:when (= slice-group-map-type 2)
      (:repeat (i-group num-slice-groups-minus1 :max 8)
        (top-left (ue))
        (bottom-right (ue))))
    (:when (member slice-group-map-type 3 4 5)
      (slice-group-change-direction-flag (u 1))
      (slice-group-change-rate-minus1 (ue)))
    (:when (= slice-group-map-type 6)
      (pic-size-in-map-units-minus1 (ue))
      (:repeat (i (+ pic-size-in-map-units-minus1 1) :max 139264)
        (slice-group-id (u (:ceil-log2 (+ num-slice-groups-minus1 1))) :local t))))
  (num-ref-idx-l0-default-active-minus1 (ue) :max 31)
  (num-ref-idx-l1-default-active-minus1 (ue) :max 31)
  (weighted-pred-flag (u 1))
  (weighted-bipred-idc (u 2) :max 2)
  (pic-init-qp-minus26 (se) :min -26 :max 25)            ; -(26 + QpBdOffsetY) with 8 bits
  (pic-init-qs-minus26 (se) :min -26 :max 25)
  (chroma-qp-index-offset (se) :min -12 :max 12)
  (deblocking-filter-control-present-flag (u 1))
  (constrained-intra-pred-flag (u 1))
  (redundant-pic-cnt-present-flag (u 1))
  (:when (:more-rbsp-data)
    (transform-8x8-mode-flag (u 1))
    (pic-scaling-matrix-present-flag (u 1))
    (:when pic-scaling-matrix-present-flag
      (:repeat (i (+ 6 (* (if (/= chroma-format-idc 3) 2 6) transform-8x8-mode-flag)) :max 12)
        (pic-scaling-list-present-flag (u 1))
        (:when pic-scaling-list-present-flag
          (:sub h264-scaling-list (if (< i 6) 16 64)))))
    (second-chroma-qp-index-offset (se) :min -12 :max 12))
  (:sub h264-rbsp-trailing-bits))
