;;;; mfx.lisp - the MFX engine's H.264 commands as mappings from the H.264 description's fields (the media back end's).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/media.md, "The i915 MFX back end". The video engine's commands are genxml's (gen/cmds.lisp); the H.264
;;;; bitstream's fields are the description's (src/lib/mediafmt/h264.lisp: the SPS, the PPS and the slice header,
;;;; parsed by what tools/mediagen/c.lisp derives). What is between the two is a mapping: which field of the
;;;; description, or of the decoding process's state, each field of a command takes. It is data here;
;;;; tools/mediagen/mfx.lisp makes a C function a mapping (mfxm_<name>) that writes the command with every other
;;;; field at its genxml default. Not loaded in the kit: only the generator loads it.
;;;;
;;;;   (defmfx-map NAME "COMMAND" ((ARG "C type") ...) (FIELD EXPR) (FIELD SUBFIELD EXPR) ...)
;;;;
;;;; A FIELD is genxml's name of a top-level field; with SUBFIELD, a field of the struct it holds. EXPR: an
;;;; integer; a string, a value the field names (genxml's <value>); ARG.FIELD, a member of an argument (dashes
;;;; for C's underscores: sps.pic-width-in-mbs-minus1); (+ - * floor mod logand logior ash = /= < <= > >= and or
;;;; not if). The arguments: SPS, PPS and SH are the derived parser's structures (struct mfmt_h264_sps,
;;;; mfmt_h264_pps, mfmt_h264_slice_header); PIC and SL the decoding process's values that are no single field of
;;;; the stream (struct mfxd_pic, mfxd_slice in tools/ctil/resolute/media/medmfx.c): sizes in macroblocks, the
;;;; surface's layout, where a slice's data is and where its next slice starts. The facts of which field means
;;;; what are genxml's names ([MESAINTEL] gen90.xml) and the Kaby Lake PRM's MFX chapter ([INTELPRM]); the
;;;; long-format field choices follow Intel's VA-API driver ([IVAAPI] gen8_mfd.c, gen9_mfd.c) and Mesa's anv
;;;; ([MESAINTEL] genX_cmd_video.c, the gen 12 form of the same commands).

(in-package :isa.i915)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *mfx-maps* nil "((name command args sets) ...), in the order defined"))

(defmacro defmfx-map (name command args &rest sets)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (setq *mfx-maps* (append (remove ',name *mfx-maps* :key #'first) (list (list ',name ,command ',args ',sets))))
     ',name))

;; the pipe for an H.264 decode: VLD in the long format (the slice header's fields given here, not parsed by the
;; engine), the loop filter's output or the picture before it (PIC.ILDB: a slice of the picture filters)
(defmfx-map avc-pipe "MFX_PIPE_MODE_SELECT" ((pic "const struct mfxd_pic *"))
  ("Standard Select" "AVC")
  ("Codec Select" "Decode")
  ("Pre Deblocking Output Enable" (not pic.ildb))
  ("Post Deblocking Output Enable" pic.ildb)
  ("Decoder Mode Select" "VLD Mode")
  ("Decoder Short Format Mode" "Long Format Driver Interface"))

;; the decoded picture: NV12 (4:2:0, Cb and Cr interleaved), tiled Y-major, the chroma's rows after the luma's
(defmfx-map avc-surface "MFX_SURFACE_STATE" ((pic "const struct mfxd_pic *"))
  ("Surface ID" "Reference Picture")
  ("Width" (- (* pic.width-mbs 16) 1))
  ("Height" (- (* pic.height-mbs 16) 1))
  ("Tile Walk" "YMAJOR")
  ("Tiled Surface" 1)
  ("Surface Pitch" (- pic.pitch 1))
  ("Interleave Chroma" 1)
  ("Surface Format" "PLANAR_420_8")
  ("Y Offset for U(Cb)" pic.cb-rows)
  ("Y Offset for V(Cr)" pic.cb-rows))

;; the picture's state from the SPS and PPS ([H264] 7.4.2.1.1, 7.4.2.2); frames only (frame_mbs_only_flag: the
;; back end refuses field pictures and MBAFF)
(defmfx-map avc-img "MFX_AVC_IMG_STATE"
    ((sps "const struct mfmt_h264_sps *") (pps "const struct mfmt_h264_pps *") (sh "const struct mfmt_h264_slice_header *")
     (pic "const struct mfxd_pic *"))
  ("Frame Size" (* pic.width-mbs pic.height-mbs))
  ("Frame Width" (- pic.width-mbs 1))
  ("Frame Height" (- pic.height-mbs 1))
  ("Image Structure" "Frame Picture")
  ("Weighted BiPrediction IDC" pps.weighted-bipred-idc)
  ("Weighted Prediction Enable" pps.weighted-pred-flag)
  ("First Chroma QP Offset" pps.chroma-qp-index-offset)
  ("Second Chroma QP Offset" (if pps.extension-present pps.second-chroma-qp-index-offset pps.chroma-qp-index-offset))
  ("Field Picture" 0)
  ("MBAFF Mode" 0)
  ("Frame MB Only" sps.frame-mbs-only-flag)
  ("8x8 IDCT Transform Mode" pps.transform-8x8-mode-flag)
  ("Direct 8x8 Inference" sps.direct-8x8-inference-flag)
  ("Constrained Intra Prediction" pps.constrained-intra-pred-flag)
  ("Non-Reference Picture" (= pic.nal-ref-idc 0))
  ("Entropy Coding Sync Enable" pps.entropy-coding-mode-flag)       ; genxml's name for entropy_coding_mode_flag
  ("Chroma Format IDC" sps.chroma-format-idc)
  ("Number of Active Reference Pictures from L0" (+ pps.num-ref-idx-l0-default-active-minus1 1))
  ("Number of Active Reference Pictures from L1" (+ pps.num-ref-idx-l1-default-active-minus1 1))
  ("Number of Reference Frames" pic.refs)
  ("Initial QP Value" pps.pic-init-qp-minus26)
  ("Pic Order Present" pps.bottom-field-pic-order-in-frame-present-flag)
  ("Delta Pic Order Always Zero" sps.delta-pic-order-always-zero-flag)
  ("Pic Order Count Type" sps.pic-order-cnt-type)
  ("Deblocking Filter Control Present" pps.deblocking-filter-control-present-flag)
  ("Redundant Pic Count Present" pps.redundant-pic-cnt-present-flag)
  ("Log2 Max Frame Number" sps.log2-max-frame-num-minus4)
  ("Log2 Max Pic Order Count LSB" sps.log2-max-pic-order-cnt-lsb-minus4)
  ("Current Picture Frame Number" sh.frame-num))

;; a slice's state from its header ([H264] 7.4.3); SL gives the active list sizes (0 where the slice type has
;; no list) and where the next slice starts (the picture's end after the last)
(defmfx-map avc-slice "MFX_AVC_SLICE_STATE"
    ((pps "const struct mfmt_h264_pps *") (sh "const struct mfmt_h264_slice_header *") (pic "const struct mfxd_pic *")
     (sl "const struct mfxd_slice *"))
  ("Slice Type" sh.kind)                                            ; 0 P, 1 B, 2 I: genxml's values are [H264]'s
  ("Log2 Weight Denominator Luma" sh.pwt-luma-log2-weight-denom)
  ("Log2 Weight Denominator Chroma" sh.pwt-chroma-log2-weight-denom)
  ("Number of Reference Pictures in Inter-prediction List 0" sl.l0)
  ("Number of Reference Pictures in Inter-prediction List 1" sl.l1)
  ("Slice Alpha C0 Offset Div2" sh.slice-alpha-c0-offset-div2)
  ("Slice Beta Offset Div2" sh.slice-beta-offset-div2)
  ("Slice Quantization Parameter" (+ 26 pps.pic-init-qp-minus26 sh.slice-qp-delta))
  ("CABAC Init IDC" sh.cabac-init-idc)
  ("Disable Deblocking Filter Indicator" sh.disable-deblocking-filter-idc)
  ("Direct Prediction Type" sh.direct-spatial-mv-pred-flag)
  ("Slice Start MB Number" sh.first-mb-in-slice)
  ("Slice Horizontal Position" (mod sh.first-mb-in-slice pic.width-mbs))
  ("Slice Vertical Position" (floor sh.first-mb-in-slice pic.width-mbs))
  ("Next Slice Horizontal Position" (mod sl.next-mb pic.width-mbs))
  ("Next Slice Vertical Position" (floor sl.next-mb pic.width-mbs))
  ("Last Slice Group" sl.last))

;; a slice's data: its NAL unit from its header byte, where the first macroblock's bits start (after the
;; header, the emulation prevention bytes in it counted, CABAC's alignment; SL.FIRST-BIT)
(defmfx-map avc-bsd "MFD_AVC_BSD_OBJECT" ((sl "const struct mfxd_slice *"))
  ("Indirect BSD Data Length" sl.bytes)
  ("Indirect BSD Data Start Address" sl.offset)
  ("Inline Data" "First MB Bit Offset" (logand sl.first-bit 7))
  ("Inline Data" "Last Slice" sl.last)
  ("Inline Data" "Fix Prev MB Skipped" 1)
  ;; a damaged macroblock concealed as Mesa's anv does it ([MESAINTEL] genX_cmd_video.c): no effect on a whole
  ;; stream
  ("Inline Data" "Intra Prediction Error Control" 1)
  ("Inline Data" "Intra 8x8/4x4 Prediction Error Concealment Control" 1)
  ("Inline Data" "I Slice Concealment Mode" "Intra Concealment")
  ("Inline Data" "First MB Byte Offset of Slice Data or Slice Header" (ash sl.first-bit -3)))
