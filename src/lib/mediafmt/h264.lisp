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

;; ScalingList4x4 and 8x8: delta-coded, read to the end or to a zero (7.3.2.1.1.1). Read in its parameter set
;; (:inline): the list's values kept as sl-scaling-list[i][j] in zig-zag order (7.4.2.1.1.1: the scan is
;; 8.5.6's), sl-use-default[i] when the first delta gives 0 (useDefaultScalingMatrixFlag: Table 7-3's or 7-4's
;; Default list). A list not present (its flag 0) follows Table 7-2's fall-back rules, the decoder's.
(defmediasyntax h264-scaling-list (:spec "[H264] 7.3.2.1.1.1" :params (size) :inline sl)
  (:let last-scale 8)
  (:let next-scale 8)
  (:let use-default 0 :keep t)
  (:repeat (j size :max 64)
    (:when (/= next-scale 0)
      (delta-scale (se) :min -128 :max 127 :local t)
      (:set next-scale (mod (+ last-scale delta-scale 256) 256))
      (:set use-default (and (= j 0) (= next-scale 0))))
    (:let scaling-list (if (= next-scale 0) last-scale next-scale) :keep t)
    (:set last-scale scaling-list)))

;; Table 7-3 and 7-4: the Default scaling lists, in zig-zag order as the lists are coded (idx 0 to 15, 0 to 63)
(defmediatable h264-default-4x4
  :spec "[H264] Table 7-3" :dims (2 16)
  :values (6 13 13 20 20 20 28 28 28 28 32 32 32 37 37 42      ; Default_4x4_Intra
           10 14 14 20 20 20 24 24 24 24 27 27 27 30 30 34))  ; Default_4x4_Inter

(defmediatable h264-default-8x8
  :spec "[H264] Table 7-4" :dims (2 64)
  :values (6 10 10 13 11 13 16 16 16 16 18 18 18 18 18 23 23 23 23 23 23 25 25 25 25 25 25 25 27 27 27 27
           27 27 27 27 29 29 29 29 29 29 29 31 31 31 31 31 31 33 33 33 33 33 36 36 36 36 38 38 38 40 40 42 ; Intra
           9 13 13 15 13 15 17 17 17 17 19 19 19 19 19 21 21 21 21 21 21 22 22 22 22 22 22 22 24 24 24 24
           24 24 24 24 25 25 25 25 25 25 25 27 27 27 27 27 27 28 28 28 28 28 30 30 30 30 32 32 32 33 33 35)) ; Inter

;; the zig-zag scans (8.5.6, Table 8-12 and 8-13, frame macroblocks): coded index idx -> raster position
;; (4 * row + column, 8 * row + column)
(defmediatable h264-zigzag-4x4
  :spec "[H264] 8.5.6, Table 8-13" :dims (16)
  :values (0 1 4 8 5 2 3 6 9 12 13 10 7 11 14 15))

(defmediatable h264-zigzag-8x8
  :spec "[H264] 8.5.7, Table 8-14" :dims (64)
  :values (0 1 8 16 9 2 3 10 17 24 32 25 18 11 4 5 12 19 26 33 40 48 41 34 27 20 13 6 7 14 21 28
           35 42 49 56 57 50 43 36 29 22 15 23 30 37 44 51 58 59 52 45 38 31 39 46 53 60 61 54 47 55 62 63))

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
  ;; the range extension's elements present (7.3.2.2): second_chroma_qp_index_offset is chroma_qp_index_offset
  ;; when they are not (7.4.2.2)
  (:let extension-present (:more-rbsp-data) :keep t)
  (:when extension-present
    (transform-8x8-mode-flag (u 1))
    (pic-scaling-matrix-present-flag (u 1))
    (:when pic-scaling-matrix-present-flag
      (:repeat (i (+ 6 (* (if (/= chroma-format-idc 3) 2 6) transform-8x8-mode-flag)) :max 12)
        (pic-scaling-list-present-flag (u 1))
        (:when pic-scaling-list-present-flag
          (:sub h264-scaling-list (if (< i 6) 16 64)))))
    (second-chroma-qp-index-offset (se) :min -12 :max 12))
  (:sub h264-rbsp-trailing-bits))

;; The slice header (7.3.3) and what it holds: what a decoder needs before the slice data, and what a video
;; engine's slice state is made of (docs/media.md, "Raw video engines": MFX_AVC_SLICE_STATE, MFD_AVC_BSD_OBJECT's
;; first macroblock bit). The SPS's and PPS's fields it reads are its parameters. Slice groups whose map changes
;; (types 3 to 5: slice_group_change_cycle) and MVC's list modification (NAL types 20, 21) are refused.
;; Read in the slice header (:inline): rplm-modification-of-pic-nums-idc[l][k] and its operand, rplm-count[l] the
;; operations of list L (its end, idc 3, not counted)
(defmediasyntax h264-ref-pic-list-modification (:spec "[H264] 7.3.3.1" :params (slice-type) :inline rplm)
  (:repeat (l (if (= (mod slice-type 5) 1) 2 (if (or (= (mod slice-type 5) 2) (= (mod slice-type 5) 4)) 0 1)) :max 2)
    (ref-pic-list-modification-flag (u 1))
    (:let idc (if ref-pic-list-modification-flag 0 3))
    (:while (/= idc 3) :index k :max 33 :count count
      (modification-of-pic-nums-idc (ue) :max 5)
      (:set idc modification-of-pic-nums-idc)
      (:when (or (= idc 0) (= idc 1)) (abs-diff-pic-num-minus1 (ue)))
      (:when (= idc 2) (long-term-pic-num (ue))))))

;; Read in the slice header (:inline): pwt-luma-weight[l][i], pwt-luma-offset[l][i], pwt-chroma-weight[l][i][j],
;; pwt-chroma-offset[l][i][j], each with the value 7.4.3.2 infers when its flag is 0 (a weight of
;; 2^denom, an offset of 0)
(defmediasyntax h264-pred-weight-table (:spec "[H264] 7.3.3.2, 7.4.3.2" :params (slice-type chroma-array-type l0 l1)
                                       :inline pwt)
  (luma-log2-weight-denom (ue) :max 7)
  (:when (/= chroma-array-type 0) (chroma-log2-weight-denom (ue) :max 7))
  (:repeat (l (if (= (mod slice-type 5) 1) 2 1) :max 2)
    (:repeat (i (+ (if (= l 0) l0 l1) 1) :max 32)
      (luma-weight-flag (u 1))
      (:let luma-weight (ash 1 luma-log2-weight-denom) :keep t)
      (:let luma-offset 0 :keep t)
      (:when luma-weight-flag
        (luma-weight-value (se) :min -128 :max 127 :local t)
        (:set luma-weight luma-weight-value)
        (luma-offset-value (se) :min -128 :max 127 :local t)
        (:set luma-offset luma-offset-value))
      (:repeat (j 2 :max 2)
        (:let chroma-weight (ash 1 chroma-log2-weight-denom) :keep t)
        (:let chroma-offset 0 :keep t))
      (:when (/= chroma-array-type 0)
        (chroma-weight-flag (u 1))
        (:when chroma-weight-flag
          (:repeat (j 2 :max 2)
            (chroma-weight-value (se) :min -128 :max 127 :local t)
            (:set chroma-weight chroma-weight-value)
            (chroma-offset-value (se) :min -128 :max 127 :local t)
            (:set chroma-offset chroma-offset-value)))))))

;; Read in the slice header (:inline): drpm-memory-management-control-operation[k] with its operands,
;; drpm-count the operations (the end, 0, not counted)
(defmediasyntax h264-dec-ref-pic-marking (:spec "[H264] 7.3.3.3" :params (idr) :inline drpm)
  (:when idr
    (no-output-of-prior-pics-flag (u 1))
    (long-term-reference-flag (u 1)))
  (:when (not idr)
    (adaptive-ref-pic-marking-mode-flag (u 1))
    (:let op (if adaptive-ref-pic-marking-mode-flag 1 0))
    (:while (/= op 0) :index k :max 66 :count count
      (memory-management-control-operation (ue) :max 6)
      (:set op memory-management-control-operation)
      (:when (or (= op 1) (= op 3)) (difference-of-pic-nums-minus1 (ue)))
      (:when (= op 2) (long-term-pic-num (ue)))
      (:when (or (= op 3) (= op 6)) (long-term-frame-idx (ue)))
      (:when (= op 4) (max-long-term-frame-idx-plus1 (ue))))))

(defmediasyntax h264-slice-header
    (:spec "[H264] 7.3.3, 7.4.3" :root t :layer :rbsp
     :params (nal-unit-type nal-ref-idc chroma-format-idc separate-colour-plane-flag log2-max-frame-num-minus4
              frame-mbs-only-flag pic-order-cnt-type log2-max-pic-order-cnt-lsb-minus4
              delta-pic-order-always-zero-flag bottom-field-pic-order-in-frame-present-flag
              redundant-pic-cnt-present-flag weighted-pred-flag weighted-bipred-idc entropy-coding-mode-flag
              deblocking-filter-control-present-flag num-ref-idx-l0-default-active-minus1
              num-ref-idx-l1-default-active-minus1 num-slice-groups-minus1 slice-group-map-type))
  (:check (not (member nal-unit-type 20 21)) "MVC's ref_pic_list_mvc_modification (H.7.3.3.1.1)")
  (:check (not (and (> num-slice-groups-minus1 0) (>= slice-group-map-type 3) (<= slice-group-map-type 5)))
          "slice_group_change_cycle (slice group map types 3 to 5)")
  (first-mb-in-slice (ue))
  (slice-type (ue) :max 9 :doc "% 5: 0 P, 1 B, 2 I, 3 SP, 4 SI")
  (pic-parameter-set-id (ue) :max 255)
  (:when separate-colour-plane-flag (colour-plane-id (u 2)))
  (frame-num (u (+ log2-max-frame-num-minus4 4)))
  (:when (not frame-mbs-only-flag)
    (field-pic-flag (u 1) :default 0)
    (:when field-pic-flag (bottom-field-flag (u 1) :default 0)))
  (:let idr (= nal-unit-type 5) :keep t)
  (:when idr (idr-pic-id (ue) :max 65535))
  (:when (= pic-order-cnt-type 0)
    (pic-order-cnt-lsb (u (+ log2-max-pic-order-cnt-lsb-minus4 4)))
    (:when (and bottom-field-pic-order-in-frame-present-flag (not field-pic-flag))
      (delta-pic-order-cnt-bottom (se))))
  (:when (and (= pic-order-cnt-type 1) (not delta-pic-order-always-zero-flag))
    (delta-pic-order-cnt-0 (se))
    (:when (and bottom-field-pic-order-in-frame-present-flag (not field-pic-flag))
      (delta-pic-order-cnt-1 (se))))
  (:when redundant-pic-cnt-present-flag (redundant-pic-cnt (ue) :max 127))
  (:let kind (mod slice-type 5) :keep t)
  (:when (= kind 1) (direct-spatial-mv-pred-flag (u 1)))
  (:let l0 num-ref-idx-l0-default-active-minus1 :keep t)
  (:let l1 num-ref-idx-l1-default-active-minus1 :keep t)
  (:when (or (= kind 0) (= kind 1) (= kind 3))
    (num-ref-idx-active-override-flag (u 1))
    (:when num-ref-idx-active-override-flag
      (num-ref-idx-l0-active-minus1 (ue) :max 31)
      (:set l0 num-ref-idx-l0-active-minus1)
      (:when (= kind 1)
        (num-ref-idx-l1-active-minus1 (ue) :max 31)
        (:set l1 num-ref-idx-l1-active-minus1))))
  (:sub h264-ref-pic-list-modification slice-type)
  (:when (or (and weighted-pred-flag (or (= kind 0) (= kind 3))) (and (= weighted-bipred-idc 1) (= kind 1)))
    (:sub h264-pred-weight-table slice-type (if separate-colour-plane-flag 0 chroma-format-idc) l0 l1))
  (:when (/= nal-ref-idc 0) (:sub h264-dec-ref-pic-marking idr))
  (:when (and entropy-coding-mode-flag (/= kind 2) (/= kind 4)) (cabac-init-idc (ue) :max 2))
  (slice-qp-delta (se))
  (:when (or (= kind 3) (= kind 4))
    (:when (= kind 3) (sp-for-switch-flag (u 1)))
    (slice-qs-delta (se)))
  (:when deblocking-filter-control-present-flag
    (disable-deblocking-filter-idc (ue) :max 2)
    (:when (/= disable-deblocking-filter-idc 1)
      (slice-alpha-c0-offset-div2 (se))
      (slice-beta-offset-div2 (se))))
  ;; where slice_data() starts (7.3.4): CABAC's data from the next byte, its cabac_alignment_one_bits first
  (:let header-bits (:bit-pos) :keep t)
  (:when entropy-coding-mode-flag
    (:while (/= (mod (:bit-pos) 8) 0)
      (cabac-alignment-one-bit (u 1) :equal 1 :local t))))
