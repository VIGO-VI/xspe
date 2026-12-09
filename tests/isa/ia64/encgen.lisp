;;;; encgen.lisp - the samples of enc.cmake: one word per encoding of gen/opcodes.lisp, its fields random, in a bundle.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; IA64-SAMPLES: per encoding, (name bundle slot): the 128-bit bundle
;;;; holding it (MII for I and A, MII slot 0 for M, MFI for F, MIB for B,
;;;; MLX for X with a random L slot), the others nops; SLOT the line
;;;; objdump prints it on. The fields come from a fixed generator, so
;;;; encchk.lisp makes the same samples. Run alone, the samples as gas's
;;;; data8 lines.

(in-package :isa.ia64)

(defvar *seed* 12345)
(defun rnd (bits)
  "the next BITS random bits (a 64-bit LCG)"
  (let ((r 0))
    (dotimes (k (ceiling bits 32))
      (setq *seed* (ldb (byte 64 0) (+ (* *seed* 6364136223846793005) 1442695040888963407)))
      (setq r (logior (ash r 32) (ldb (byte 32 32) *seed*))))
    (ldb (byte bits 0) r)))

(defun slot-of (name)
  "the 41-bit slot of encoding NAME with random fields"
  (let ((i (find-insn 'ia64 name)) (fields nil))
    (loop for (f pos width) in (insn-fields i)
          do (setq fields (list* (intern (symbol-name f) :keyword) (rnd width) fields)))
    (ldb (byte 41 0) (apply #'isa-encode 'ia64 name fields))))

(defun ia64-samples ()
  (setq *seed* 12345)
  (let ((nm (ldb (byte 41 0) (isa-encode 'ia64 'nop.m)))
        (ni (ldb (byte 41 0) (isa-encode 'ia64 'nop.i)))
        (nf (ldb (byte 41 0) (isa-encode 'ia64 'nop.f)))
        (out nil))
    (dolist (e (ia64-encodings))
      (let* ((name (first e)) (s (slot-of name)))
        (push (case (third e)
                (:m (list name (ia64-bundle-word 0 s ni ni) 0))
                ((:i :a) (list name (ia64-bundle-word 0 nm s ni) 1))
                (:f (list name (ia64-bundle-word 12 nm s ni) 1))
                (:b (list name (ia64-bundle-word 16 nm ni s) 2))
                (t (list name (ia64-bundle-word 4 nm (rnd 41) s) 1)))
              out)))
    (nreverse out)))
