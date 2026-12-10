;;;; framerun.lisp - framet.lisp's private leaves run in the interpreter: what they leave is not of their frame.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Evaluated after framet.lisp (x86_framerun), which loaded the module. Each function X86-FRAME-SCAN calls a
;;;; private leaf runs twice through X86-STEP from the same registers, its stack's 512 bytes below the return
;;;; address filled with 00 and then with A5 first. What the caller can see after RET (every register, RSP =
;;;; the entry's + 8, the 64 bytes from the return address up) must be the same both times, and the registers
;;;; the SysV ABI has the callee keep (RBX, RBP, R12-R15) as they were: no value left depends on the frame's old
;;;; bytes, and no store of the frame is seen. leaf_escape (not private: it stores a local's address through
;;;; RDX) is run too: the address it gives the caller is in its frame, which is why it keeps its frame.

(in-package :isa.x86)

(defconstant +fr-run-sp+ #x300000)
(defconstant +fr-run-ret+ #x400000)

(defun fr-run (pc fill)
  "run the function at PC from fixed registers, the stack below the return address filled with FILL -> (the
   GPRs after, the 64 bytes from the return address up, steps)"
  (let ((cpu (make-x86)) (steps 0))
    (dotimes (i 16) (setf (aref (x86-gprs cpu) i) (+ #x1000 (* i #x111))))
    (setf (aref (x86-gprs cpu) 7) 7 (aref (x86-gprs cpu) 6) 5 (aref (x86-gprs cpu) 2) #x310000
          (aref (x86-gprs cpu) 4) +fr-run-sp+)
    (dotimes (i 512) (mem-write 8 (+ (- +fr-run-sp+ 512) i) fill :le))
    (dotimes (i 64) (mem-write 8 (+ +fr-run-sp+ i) (logand (* i 7) 255) :le))
    (mem-write 64 +fr-run-sp+ +fr-run-ret+ :le)
    (setf (x86-rip cpu) pc)
    (loop while (and (/= (x86-rip cpu) +fr-run-ret+) (< steps 1000))
          do (x86-step cpu) (incf steps))
    (list (coerce (x86-gprs cpu) 'list)
          (loop for i below 64 collect (mem-read 8 (+ +fr-run-sp+ i) :le))
          steps)))

(dolist (fn '(("leaf_push" #x2012B0) ("leaf_spill" #x2012D0) ("leaf_fp" #x2012F0) ("leaf_red" #x201310)))
  (let* ((a (fr-run (second fn) 0)) (b (fr-run (second fn) #xA5)) (g (first a)))
    (format t "~A: rax ~X after ~D steps; same with the frame 00 or A5: ~A; rsp entry+8: ~A; rbx rbp r12-r15 kept: ~A~%"
            (first fn) (nth 0 g) (third a) (if (equal a b) "yes" "NO")
            (if (= (nth 4 g) (+ +fr-run-sp+ 8)) "yes" "NO")
            (if (every (lambda (r) (= (nth r g) (+ #x1000 (* r #x111)))) '(3 5 12 13 14 15)) "yes" "NO"))))

(let ((a (fr-run #x201330 0)))
  (let ((p (mem-read 64 #x310000 :le)))
    (format t "leaf_escape: the address it stored at [rdx] is ~X, in its frame (below ~X): ~A~%"
            p +fr-run-sp+ (if (and (< p +fr-run-sp+) (>= p (- +fr-run-sp+ 512))) "yes" "NO"))
    (format t "leaf_escape: rax ~X after ~D steps~%" (nth 0 (first a)) (third a))))
