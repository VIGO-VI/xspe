;;;; instance_test.lisp - the instance state swap round-trips and keeps two
;;;; instances separate.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.wasm)

(defun check (name got want)
  (if (equal got want)
      (format t "ok ~A~%" name)
      (error "~A: ~S WRONG, wanted ~S" name got want)))

(let ((a (make-wasm)) (b (make-wasm)))
  (setf (wasm-pc a) 11 (wasm-pages a) 3 (wasm-mem-base a) #x80000000
        (aref (wasm-globals a) 1) 42 (aref (wasm-ftype a) 7) 5)
  (setf (wasm-pc b) 22 (wasm-pages b) 4 (wasm-mem-base b) #x80100000
        (aref (wasm-globals b) 1) 43 (aref (wasm-ftype b) 7) 6)
  (let ((sa (spec-instance-swap a)))
    ;; b's state into a, then a's back
    (spec-instance-swap a (spec-instance-swap b))
    (check "b's pc in a" (wasm-pc a) 22)
    (check "b's global in a" (aref (wasm-globals a) 1) 43)
    (spec-instance-swap a sa)
    (check "a's pc back" (wasm-pc a) 11)
    (check "a's window back" (wasm-mem-base a) #x80000000)
    (check "a's global back" (aref (wasm-globals a) 1) 42)
    (check "a's type back" (aref (wasm-ftype a) 7) 5)
    (check "round trip" (equal sa (spec-instance-swap a)) t)
    ;; b kept its own state throughout
    (check "b's pc" (wasm-pc b) 22)
    (check "b's global" (aref (wasm-globals b) 1) 43)))
(format t "instance swap: all checks hold~%")
