;;;; grvfmodel.lisp - grv's float model (src/isel/fmodel*.lisp): FP contraction's rules, in the unsafe build only.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Run twice (tests/isel/tests.cmake): with fmodelexact.lisp and with fmodelunsafe.lisp. a * b + c, c + a * b,
;;;; a * b - c and c - a * b on parameters: an exact build keeps each as its fadd or fsub of an fmul; an unsafe
;;;; one makes each one fmad (a difference's operand its sign flipped, an xor). The kinds marked :approx-ok
;;;; and :contract are listed too.

(in-package :isel)

(defun grvfm-show (name x)
  (declare (type u32 x))
  (host-write-string name)
  (host-write-string ": ")
  (grv-write-kind (aref *grv-kind* x))
  (let ((at (aref *grv-arg0* x)))
    (declare (type u32 at))
    (dotimes (k (aref *grv-nargs* x))
      (host-write-string " ")
      (grv-write-kind (aref *grv-kind* (aref *grv-args* (+ at k))))))
  (host-newline))

(defmacro grvfm-props ()
  "the kinds of :approx-ok and of :contract, written"
  `(progn
     (host-write-string ,(format nil "approx-ok:~{ ~A~}" (loop for k in (grv-kind-list)
                                                              when (getf (rest k) :approx-ok) collect (first k))))
     (host-newline)
     (host-write-string ,(format nil "contract:~{ ~A~}" (loop for k in (grv-kind-list)
                                                             when (getf (rest k) :contract)
                                                               collect (format nil "~A>~A" (first k) (getf (rest k) :contract)))))
     (host-newline)))

(defun grvfm-test ()
  (grv-reset)
  (let* ((a (grv "param" :imm 0)) (b (grv "param" :imm 1)) (c (grv "param" :imm 2)))
    (declare (type u32 a b c))
    (grvfm-show "a * b + c" (grv "fadd" (grv "fmul" a b) c))
    (grvfm-show "c + a * b" (grv "fadd" c (grv "fmul" a b)))
    (grvfm-show "a * b - c" (grv "fsub" (grv "fmul" a b) c))
    (grvfm-show "c - a * b" (grv "fsub" c (grv "fmul" a b)))
    ;; the operands of an fmad of a difference: the xor's
    (let ((d (grv "fsub" (grv "fmul" a b) c)))
      (declare (type u32 d))
      (when (= (aref *grv-kind* d) (grv-kind "fmad"))
        (grvfm-show "  its third operand" (grv-arg-of d 2)))))
  (grvfm-props)
  nil)

(grvfm-test)
