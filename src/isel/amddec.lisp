;;;; amddec.lisp - the AMD instruction reading that no host owns: the ISA switch and the families.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Both back ends read these: the SPIR-V emitter (amdspv.lisp, amdspvt.lisp) and an AIR emitter.
;;;; The pair files set *AMDSPV-ISAS* as they load (:gcn in gcnspv.lisp, :rdna in rdnaspv.lisp), and
;;;; a machine with one of the family's ISAs has only that ISA's form expanded. The file loads before
;;;; any pair, so a build whose GPU host has no SPIR-V pair still has it.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; the ISAs of the pair the build loads (gcnspv.lisp :gcn, rdnaspv.lisp :rdna)
  (defvar *amdspv-isas* nil))

;; the ISA selector the reading and both back ends share
(defconstant +amd-gfx7+ 0)          ; GCN 2 (Sea Islands): src/isa/gcn
(defconstant +amd-gfx10+ 1)         ; RDNA: src/isa/rdna

(defmacro amd-isa-case (isa gcn rdna)
  "GCN when ISA is +AMD-GFX7+, RDNA when it is +AMD-GFX10+; a build that loads one ISA's part has only its form"
  (let ((g (member :gcn *amdspv-isas*)) (r (member :rdna *amdspv-isas*)))
    (cond ((and g r) `(if (= ,isa +amd-gfx10+) ,rdna ,gcn))
          (r rdna)
          (t gcn))))

;; the families as the translator names them, the same in both ISAs (each ISA's file maps its own onto
;; these: GCN-AFMT, RDNA-AFMT); 255 none of them
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *amd-families*
    '(sop2 sopk sop1 sopc sopp smem vop2 vop1 vopc vop3a vop3b vintrp exp mubuf mtbuf mimg ds)))
(defun gfmt-of (name)
  "the family NAME's number, read at run time from an instruction's format symbol (GFMT is the macro
   form, for a literal name in a source file)"
  (declare (type symbol name))
  (or (position (if (string= (symbol-name name) "SMRD") "SMEM" (symbol-name name)) *amd-families*
                :key #'symbol-name :test #'string=)
      255))

(defmacro gfmt (name)
  "the family NAME's number (SMRD, GCN's name of its scalar memory family, is SMEM)"
  (or (position (if (string= (symbol-name name) "SMRD") "SMEM" (symbol-name name)) *amd-families*
                :key #'symbol-name :test #'string=)
      (error "no AMD family ~A" name)))

