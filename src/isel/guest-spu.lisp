;;;; guest-spu.lisp - the SPU's semantics read as lane maps: what both roles (guest and host) match.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An SPU instruction whose semantics is a 32-bit lane map (VMAP) is read
;;;; here as lane variables and a lane body over its operands. The SPU -> SPIR-V
;;;; pair (spuspv.lisp) and the SPU -> AIR pair (spuair.lisp) both cover this
;;;; one reading; files.cmake loads this file before either pair, and before
;;;; the SPU host layer, so the reading is written once.
;;;;
;;;; The FPSCR's writes (the float instructions' status flags) are not part
;;;; of the lane map: a GPU does not model the SPU's float status, so they are
;;;; dropped and counted as a declared gap, never as a silent wrong value.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(fpscr-write-p spu-lane-map-body spu-lane-map leaves-back))

  (defun fpscr-write-p (form)
    "a write of the SPU's FPSCR (the float instructions' status flags): the
     register (:rf fpscr) as CANON reads it"
    (and (consp form) (eq (car form) 'setf) (consp (second form))
         (eq (car (second form)) :rf) (string= (symbol-name (second (second form))) "FPSCR")))

  (defun spu-lane-map-body (insn)
    "INSN's body canonical, progns flattened, without its FPSCR flag writes:
     a covering here gives the lane values, the status flags of the
     extended-range float instructions (fa, csflt, frest ...) are not
     modelled on the GPU"
    (labels ((flat (f) (if (and (consp f) (eq (car f) 'progn)) (mapcan #'flat (cdr f)) (list f))))
      (remove-if #'fpscr-write-p (mapcan #'flat (insn-canon insn)))))

  (defun spu-lane-map (insn)
    "-> lane variables, lane body and operands of INSN's 32-bit lane map
     (LANE-MAP of its one write, the FPSCR's apart), or nil"
    (let ((v (lane-write (spu-lane-map-body insn))))
      (and v (lane-map v (mapcar (lambda (f) (cons (first f) (third f))) (insn-fields insn))))))

  (defun leaves-back (plan alist)
    "PLAN with each leaf found in ALIST ((operand . param) ...) as its lane param"
    (if (eq (car plan) :leaf)
        (let ((hit (assoc (second plan) alist :test #'equal)))
          (if hit (list :leaf (cdr hit)) plan))
        (list* (first plan) (second plan) (third plan) (fourth plan)
               (mapcar (lambda (p) (leaves-back p alist)) (cddddr plan))))))
