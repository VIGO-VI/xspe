;; hidkeys.lisp - the keyboard as slot 0's pad, solved from the keys' places (src/lib/hidkeys.lisp), against the
;; table the back ends have by hand (tools/ctil/resolute/hid/hid.h ctil_hid_keypad): every key that differs is shown.
(in-package :lib)

(defparameter *hand-keypad*
  ;; that table: arrows the d-pad, X C Z V cross circle square triangle, Q E 1 3 L1 R1 L2 R2, F H L3 R3,
  ;; Enter start, Backspace select, W A S D the left stick, I J K L the right
  '((#x52 . up) (#x51 . down) (#x50 . left) (#x4F . right) (#x1B . south) (#x06 . east) (#x1D . west)
    (#x19 . north) (#x14 . l1) (#x08 . r1) (#x1E . l2) (#x20 . r2) (#x09 . l3) (#x0B . r3) (#x28 . start)
    (#x2A . select) (#x1A . ly-) (#x04 . lx-) (#x16 . ly+) (#x07 . lx+) (#x0C . ry-) (#x0D . rx-) (#x0E . ry+)
    (#x0F . rx+)))

(format t "~d blocks of four keys~%" (length (hid-key-blocks)))
(dolist (c (hid-solve-key-clusters))
  (format t "cluster ~(~a~): keys ~{~2,'0x~^ ~}~%" (first (first c)) (first (second c))))
(let ((solved (hid-solve-keypad)) (same 0))
  (dolist (p solved)
    (let ((h (car (rassoc (cdr p) *hand-keypad*))))
      (if (eql h (car p))
          (incf same)
          (format t "  ~(~6a~) solved ~2,'0x, by hand ~2,'0x~%" (cdr p) (car p) h))))
  (format t "~d of ~d controls on the same key as by hand~%" same (length solved)))
