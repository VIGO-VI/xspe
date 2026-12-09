;;;; dxilrdna.lisp - DXIL -> RDNA 2 (src/isel/dxilrdna.lisp): each DXIL guest operation's cover, its proof, and a kernel decoded back.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each operation of dxil.lisp's guest lists: its plan on RDNA's lane tiles, its price, and what PROVE-SAME
;;;; says of it; then the operations not proved, by name (the gaps of the RDNA tiles or of the declared
;;;; identities). Then the kernels of three sequences, as the decoder reads their dwords (rdna-decode): an
;;;; integer one with a constant, a float one, a compare whose boolean is stored as 0 or 1.

(in-package :isel)

(print-dxilrdna-tilings)

(defun say-kernel (title ops)
  (multiple-value-bind (code vgprs result) (dxil->rdna-kernel ops)
    (format t "~A: ~D dwords, ~D VGPRs, the result at io word ~D~%" title (length code) vgprs result)
    (let ((w (coerce code 'vector)) (i 0))
      (loop while (< i (length w))
            do (let* ((lo (aref w i)) (hi (if (< (+ i 1) (length w)) (aref w (+ i 1)) 0))
                      (n (isa.rdna:rdna-insn-dwords lo hi)))
                 (format t "~3D:" i)
                 (dotimes (k n) (format t " ~8,'0X" (aref w (+ i k))))
                 (format t "  ")
                 (isa.rdna:rdna-say-op (isa.rdna:rdna-decode lo hi))
                 (terpri)
                 (setq i (+ i n)))))))

(say-kernel "add, then xor 1000" '((t0 "add" :u32 (:u32 :u32) (a b)) (t1 "xor" :u32 (:u32 :u32) (t0 1000))))
(say-kernel "fmad" '((t0 "fmad" :f32 (:f32 :f32 :f32) (a b c))))
(say-kernel "icmp.ult" '((t0 "icmp.ult" :bool (:u32 :u32) (a b))))
