;;;; llvm.lisp - every instruction of a model's RDNA table as words for llvm-mc's disassembler (tests/isa/rdna/llvm.cmake).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One line for each try: the instruction's name, then its words as bytes
;;;; for `llvm-mc --disassemble`, the fields zero but those that make an
;;;; instruction LLVM takes: VGPR sources (256 up), a literal dword after
;;;; it, and the second try where LLVM refuses the first (a VOP3 with two
;;;; sources and a third; DS's GWS forms with GDS; an image with one
;;;; channel; BVH with R128 and UNRM; VOPD's X half the same, where it can
;;;; be, or V_DUAL_FMAC_F32). An instruction passes when one of its tries
;;;; disassembles to its name (llvm.cmake).

(in-package :isa.rdna)

(defun put (fmt field value word)
  (let ((s (rdna-field-spec fmt field)))
    (dpb value (byte (third s) (second s)) word)))

(defun try (name w)
  (format t "~(~A~)" name)
  (dolist (d (list (ldb (byte 32 0) w) (ldb (byte 32 32) w) #x3F800000))
    (dotimes (k 4) (format t " 0x~2,'0X" (ldb (byte 8 (* 8 k)) d))))
  (terpri))

(dolist (e (rdna-encodings))
  (destructuring-bind (name fmt op) e
    (let* ((f (rdna-format fmt))
           (w (nth-value 1 (parse-encoding (rdna-encoding name) (second f)))))
      (cond ((member fmt '(vop1 vop2 vopc) :test #'string=)
             (try name (put fmt 'src0 256 w)))
            ((member fmt '(vop3a vop3b vop3p) :test #'string=)
             (let ((w (put fmt 'src1 257 (put fmt 'src0 256 w))))
               (when (string= fmt 'vop3b) (setq w (put fmt 'sdst +src-vcc-lo+ w)))
               (when (string= fmt 'vop3p) (setq w (put fmt 'opsel-hi 3 (put fmt 'opsel-hi2 1 w))))
               (try name (put fmt 'src2 258 w))
               (try name w)))
            ((string= fmt 'ds) (try name w) (try name (put fmt 'gds 1 w)))
            ((string= fmt 'mimg)
             (try name (put fmt 'dmask 15 w))
             (try name (put fmt 'dmask 1 w))
             (try name (put fmt 'unrm 1 (put fmt 'r128 1 (put fmt 'dmask 15 w)))))
            ;; SADDR off: NULL (gfx10's 125, gfx11's 124)
            ((member fmt '(flat global scratch) :test #'string=) (try name (put fmt 'saddr +src-null+ w)))
            ;; gfx11's VOPD: both halves this instruction where OPX has it, VGPR sources in four banks
            ((string= fmt 'vopd)
             (let ((w (put fmt 'srcy0 257 (put fmt 'srcx0 256 (put fmt 'vsrcx1 2 (put fmt 'vsrcy1 3 w))))))
               (when (< op 14) (setq w (put fmt 'opx op w)))
               (try name w)))
            ((string= fmt 'mtbuf) (try name (put fmt 'format 1 w)))
            ((string= fmt 'exp) (try name (put fmt 'en 15 w)))
            (t (try name w))))))
