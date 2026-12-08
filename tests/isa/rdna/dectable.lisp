;;;; dectable.lisp - the RDNA decoder (src/isa/rdna/decode.lisp) on the build's table, and the helper for llvm-mc's words.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Every instruction of the model's table, encoded from its encoding string
;;;; with its fields zero, decodes to itself, with its family's dwords (and the
;;;; literal of the ones that always take one); every VOP3 form of a VOP1,
;;;; VOP2, VOPC or VINTRP instruction decodes to the instruction. LLVM (bytes)
;;;; prints an instruction llvm-mc assembled: its name and length in dwords
;;;; (decode.lisp: gfx10's words, decode11.lisp: gfx11's).

(in-package :isa.rdna)

(defun enc-dwords (name)
  "instruction NAME with its fields zero: (lo hi)"
  (let* ((f (rdna-format (second (assoc name (rdna-encodings) :test #'string=))))
         (match (nth-value 1 (parse-encoding (rdna-encoding name) (second f)))))
    (list (ldb (byte 32 0) match) (ldb (byte 32 32) match))))

(let ((n 0) (bad 0) (forms 0))
  (loop for e in (rdna-encodings) for i from 0
        do (destructuring-bind (lo hi) (enc-dwords (first e))
             (let* ((f (rdna-format (second e)))
                    (want (+ (floor (second f) 32)
                             (if (member (first e) (rdna-tail (second e) :literal-ops) :test #'string=) 1 0))))
               (incf n)
               (unless (and (= (rdna-decode lo hi) i) (= (rdna-insn-dwords lo hi) want))
                 (incf bad)
                 (format t "BAD ~(~A~): ~8,'0X ~8,'0X decodes to ~D, ~D dwords~%" (first e) lo hi
                         (rdna-decode lo hi) (rdna-insn-dwords lo hi))))))
  ;; the VOP3 forms: VOP3A's encoding with opcode N + offset
  (destructuring-bind (lo0 hi0) (enc-dwords 'v_fma_f32)
    (declare (ignore hi0))
    (let ((op (rdna-field-spec 'vop3a 'op)))
      (loop for (fmt off) in (rdna-vop3-forms)
            do (loop for e in (rdna-encodings) for i from 0
                     when (string= (second e) fmt)
                       do (let ((lo (dpb (+ off (third e)) (byte (third op) (second op)) lo0)))
                            (incf forms)
                            (unless (and (= (rdna-decode lo 0) i) (= (rdna-insn-dwords lo 0) 2))
                              (incf bad)
                              (format t "BAD VOP3 form of ~(~A~): ~8,'0X decodes to ~D~%" (first e) lo
                                      (rdna-decode lo 0))))))))
  (format t "~D instructions and ~D VOP3 forms decoded, ~D wrong~%" n forms bad))

;; llvm-mc's words: the bytes as it prints them, little-endian
(defun llvm (text &rest bytes)
  (let* ((w (loop for k from 0 below (length bytes) by 4
                  collect (logior (nth k bytes) (ash (nth (+ k 1) bytes) 8)
                                  (ash (nth (+ k 2) bytes) 16) (ash (nth (+ k 3) bytes) 24))))
         (lo (first w)) (hi (or (second w) 0)) (i (rdna-decode lo hi)))
    (format t "~A: ~(~A~), ~D dwords (llvm-mc: ~D)~%" text (if (< i 0) "?" (first (nth i (rdna-encodings))))
            (rdna-insn-dwords lo hi) (length w))))

