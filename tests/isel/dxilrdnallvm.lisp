;;;; dxilrdnallvm.lisp - DXIL -> RDNA 2 kernels (src/isel/dxilrdna.lisp) as bytes, for llvm-mc's disassembler (dxilrdnallvm.cmake).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One line a kernel: its title, a tab, its little-endian bytes in llvm-mc's form (0x.. 0x..). The kernels
;;;; are the ones tests/isel/dxilrdna.lisp prints with our own decoder.

(in-package :isel)

(defun say-bytes (title ops)
  (format t "~A~C~{0x~2,'0x~^ ~}~%" title #\Tab
          (loop for w in (dxil->rdna-kernel ops) append (loop for k below 4 collect (ldb (byte 8 (* 8 k)) w)))))

(say-bytes "add-xor" '((t0 "add" :u32 (:u32 :u32) (a b)) (t1 "xor" :u32 (:u32 :u32) (t0 1000))))
(say-bytes "fmad" '((t0 "fmad" :f32 (:f32 :f32 :f32) (a b c))))
(say-bytes "icmp-ult" '((t0 "icmp.ult" :bool (:u32 :u32) (a b))))
(say-bytes "fmul-2" '((t0 "fmul" :f32 (:f32 :f32) (a #x40000000))))
(say-bytes "select-bool" '((t0 "select" :u32 (:bool :u32 :u32) (p a 7))))
