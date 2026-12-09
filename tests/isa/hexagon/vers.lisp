;;;; vers.lisp - Hexagon versions: which model has which instruction, and USR's FPSAT bit, on v5, v66 and v79.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tag_rev_info.c.inc ([QEMUHEX]) gives J2_jumptpt from V60,
;;;; S2_pstorerit_pi_nt from V79, V2_vallocframe_imm from V83: a model has
;;;; an instruction or decodes its word as an illegal packet. USR's FPSAT
;;;; (bit 24) is writable from V79 (QEMU's reg_immut_masks).

(in-package :isa.hexagon)

(defun vers-has (m name)
  (if (find name (isa-insn-list (hexagon-model-isa m)) :key #'insn-name) 1 0))

(defun vers-check (m)
  (want m "has J2_jumptpt" (vers-has m 'j2_jumptpt) (if (>= (model-prop m :version) 60) 1 0))
  (want m "has S2_pstorerit_pi_nt" (vers-has m 's2_pstorerit_pi_nt) (if (>= (model-prop m :version) 79) 1 0))
  (want m "has V2_vallocframe_imm" (vers-has m 'v2_vallocframe_imm) 0)
  ;; p0 = cmp.eq(r0,r0), then J2_jumptpt (if (p0) jump:t .+8), llvm-mc's words: illegal before V60
  (poke-words #x1000 (list #xF200C000 #x5C00D004 #x7800C021 #x7800C042))
  (let ((cpu (make-hexagon)))
    (funcall (mfn m "START") cpu #x1000 0)
    (funcall (mfn m "STEP") cpu)
    (funcall (mfn m "STEP") cpu)
    (want m "J2_jumptpt packet: exception" (hex-exc cpu) (if (>= (model-prop m :version) 60) 0 +exc-illegal+)))
  ;; usr = r2 with every bit set: FPSAT kept from V79
  (let ((cpu (setup m '(((a2_tfrrcr :d 8 :s 2))))))
    (set-rr cpu 2 #xFFFFFFFF)
    (packets m cpu)
    (want m "USR after usr = #xFFFFFFFF: FPSAT" (ldb (byte 1 24) (cc cpu +c-usr+))
          (if (>= (model-prop m :version) 79) 1 0))))

(dolist (m (hexagon-models)) (vers-check m))
(summary)
