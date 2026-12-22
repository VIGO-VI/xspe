;;;; private.lisp - the AIR builder's private variable, and a module's size: long ones, past a limit none (air_private).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.air)

(let* ((sh (make-air-shader))
       (n 0))
  (ais-begin-compute sh)
  (let* ((p (ais-alloca sh +aty-i32+ +aty-ptr-i32-priv+ 4))
         (v (ais-const-i32 sh 7)))
    (ais-store sh p v 4)
    (ais-load sh +aty-i32+ p 4)
    (ais-ret sh 0))
  (setf n (ais-finish sh))
  (format t "air private: module ~D bytes, failed ~D~%" n (ais-failed sh))
  (when (or (= n 0) (/= (ais-failed sh) 0))
    (error "air private: the module did not finish")))

;; a chain of N adds is one function: past a table's limit there is no module, never one cut short
(defun chain-bytes (n)
  (let ((sh (make-air-shader)))
    (ais-begin-compute sh)
    (let ((v (ais-const-i32 sh 7)))
      (dotimes (i n) (setq v (ais-binop sh +aty-i32+ +binop-add+ v v))))
    (ais-ret sh 0)
    (values (ais-finish sh) (ais-failed sh))))
(dolist (n '(100 3000 9000))
  (multiple-value-bind (bytes failed) (chain-bytes n)
    (format t "a chain of ~D adds: ~A, failed ~D~%" n (if (= bytes 0) "no module" "a module") failed)))
