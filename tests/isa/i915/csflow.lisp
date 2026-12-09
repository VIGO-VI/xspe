;;;; csflow.lisp - a SIMD16 kernel of control flow: if and else, a loop with break, math INT DIV, a SIMD16 untyped write.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Lane l of one SIMD16 thread writes to byte 64 + 4l of the general state:
;;;;   y = l < 5 ? 3l : l + 100;  z = 0; do { z += 2; if (z >= l) break; } while (z < 40);
;;;;   v = 1000z + y;  out = v ^ ((v / 7) << 16)
;;;; Run on the EU guest (the test i915_euexec) and on the device (the target i915_csdev), each against
;;;; CSFLOW-WANT: the guest's model of if, else, while and break (euexec.lisp) checked against the hardware.
;;;; The loop is bounded (20 turns at most).

(in-package :isa.i915)

(defun csflow-r (n)
  "rN:ud as a SIMD16 source, <8;8,1>"
  (declare (type u32 n))
  (eu-opnd +eu-grf+ n 0 (eu-type "ud") (eu-stride 8) (eu-width 8) (eu-stride 1)))

(defun csflow-d (n)
  "rN:ud as a destination"
  (declare (type u32 n))
  (eu-opnd +eu-grf+ n 0 (eu-type "ud") 0 0 (eu-stride 1)))

(defun csflow-null ()
  "the null register as an ALU destination"
  (eu-opnd +eu-arf+ 0 0 (eu-type "ud") 0 0 (eu-stride 1)))

(defun csflow-kernel ()
  "the control-flow kernel into *EU-CODE* -> its instructions"
  (let ((no (eu-ctl 0 0 0 0 0 0 0)) (we (eu-ctl 0 0 1 0 0 0 0)) (pr (eu-ctl 1 0 0 0 0 0 0))
        (ud (eu-type "ud")) (uw (eu-type "uw")) (v8 (eu-stride 8)) (w8 (eu-width 8)) (h1 (eu-stride 1))
        (u (eu-type "ud" t)))
    ;; r10-r11 = the lane: r2:uw = 0..7, r2.8:uw = 8..15
    (eu-alu 0 (eu-op "mov") 3 we (eu-opnd +eu-grf+ 2 0 uw 0 0 h1) (eu-imm (eu-type "v" t) #x76543210) 0)
    (eu-alu 1 (eu-op "add") 3 we (eu-opnd +eu-grf+ 2 16 uw 0 0 h1) (eu-opnd +eu-grf+ 2 0 uw v8 w8 h1)
            (eu-imm (eu-type "uw" t) 8))
    (eu-alu 2 (eu-op "mov") 4 we (csflow-d 10) (eu-opnd +eu-grf+ 2 0 uw (eu-stride 16) (eu-width 16) h1) 0)
    ;; y in r12-r13 (a SIMD16 dword value takes two registers)
    (eu-alu 3 (eu-op "cmp") 4 (eu-ctl 0 0 0 5 0 0 0) (csflow-null) (csflow-r 10) (eu-imm u 5))
    (eu-branch 4 (eu-op "if") 4 pr (* 16 3) (* 16 4))
    (eu-alu 5 (eu-op "mul") 4 no (csflow-d 12) (csflow-r 10) (eu-imm u 3))
    (eu-branch 6 (eu-op "else") 4 no (* 16 2) (* 16 2))
    (eu-alu 7 (eu-op "add") 4 no (csflow-d 12) (csflow-r 10) (eu-imm u 100))
    (eu-branch 8 (eu-op "endif") 4 no 16 0)
    ;; z in r14-r15
    (eu-alu 9 (eu-op "mov") 4 no (csflow-d 14) (eu-imm u 0) 0)
    (eu-alu 10 (eu-op "add") 4 no (csflow-d 14) (csflow-r 14) (eu-imm u 2))
    (eu-alu 11 (eu-op "cmp") 4 (eu-ctl 0 0 0 4 0 0 0) (csflow-null) (csflow-r 14) (csflow-r 10))
    (eu-branch 12 (eu-op "break") 4 pr (* 16 2) (* 16 2))
    (eu-alu 13 (eu-op "cmp") 4 (eu-ctl 0 0 0 5 0 0 0) (csflow-null) (csflow-r 14) (eu-imm u 40))
    (eu-branch 14 (eu-op "while") 4 pr (* 16 -4) 0)
    ;; v in r16, v / 7 in r18 (7 in r20)
    (eu-alu 15 (eu-op "mul") 4 no (csflow-d 16) (csflow-r 14) (eu-imm u 1000))
    (eu-alu 16 (eu-op "add") 4 no (csflow-d 16) (csflow-r 16) (csflow-r 12))
    (eu-alu 17 (eu-op "mov") 4 no (csflow-d 20) (eu-imm u 7) 0)
    ;; integer division is SIMD8 only (eusem.lisp's :max-exec): two halves, the second of quarter 2
    (eu-alu 18 (eu-op "math") 3 (eu-ctl 0 0 0 12 0 0 0) (csflow-d 18) (csflow-r 16) (csflow-r 20))
    (eu-alu 19 (eu-op "math") 3 (logior (eu-ctl 0 0 0 12 0 0 0) (ash 1 14)) (csflow-d 19) (csflow-r 17) (csflow-r 21))
    (eu-alu 20 (eu-op "shl") 4 no (csflow-d 18) (csflow-r 18) (eu-imm u 16))
    ;; the payload: r22-r23 the addresses (64 + 4 lane), r24-r25 the words
    (eu-alu 21 (eu-op "xor") 4 no (csflow-d 24) (csflow-r 16) (csflow-r 18))
    (eu-alu 22 (eu-op "shl") 4 no (csflow-d 22) (csflow-r 10) (eu-imm u 2))
    (eu-alu 23 (eu-op "add") 4 no (csflow-d 22) (csflow-r 22) (eu-imm u 64))
    ;; a send's destination has horizontal stride code 0: bit 61 is also SEND_EX_DESC_IS_REG
    (eu-send 24 4 no +eu-sfid-dc1+ (eu-opnd +eu-arf+ 0 0 ud 0 0 0) (eu-opnd +eu-grf+ 22 0 ud 0 0 0) #x08025EFD)
    (eu-alu 25 (eu-op "mov") 3 we (csflow-d 127) (csflow-r 0) 0)
    (eu-send 26 3 (eu-ctl 0 0 1 0 0 0 1) +eu-sfid-ts+ (eu-opnd +eu-arf+ 0 0 ud 0 0 0)
             (eu-opnd +eu-grf+ 127 0 ud 0 0 0) #x02000010)
    27))

(defun csflow-want (l)
  "lane L's word, computed in Lisp"
  (declare (type u32 l))
  (let ((y (if (< l 5) (* 3 l) (+ l 100))) (z 0))
    (declare (type u32 y z))
    (loop (setq z (+ z 2)) (when (or (>= z l) (>= z 40)) (return)))
    (let ((v (+ (* 1000 z) y)))
      (declare (type u32 v))
      (wrap 32 (logxor v (ash (floor v 7) 16))))))
