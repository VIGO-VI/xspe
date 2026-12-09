;;;; qemu.lisp - small Hexagon programs on the interpreter against qemu-system-hexagon's final registers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; qemuref.lisp (qemuref.py: the qprog/*.s programs built by LLVM and
;;;; run by qemu-system-hexagon [QEMUHEX-RUN]) gives each program's words,
;;;; their address and QEMU's registers at the program's jump to itself.
;;;; Each program is run here from its first word (everything 0, as in
;;;; QEMU) until the interpreter stops on that jump; then each register
;;;; QEMU logged that we model (R0-R31 and the user control registers)
;;;; must be the same. Printed: per program the count, then each
;;;; difference. BADVA (system mode) is not compared. A sys* program
;;;; starts in system mode as QEMU's reset (reset-sys: Monitor, SSR.EX)
;;;; and copies the S registers it checks into GPRs.

(in-package :isa.hexagon)

(defparameter *qemu-ctrl*
  '(("sa0" . 0) ("lc0" . 1) ("sa1" . 2) ("lc1" . 3) ("m0" . 6) ("m1" . 7) ("usr" . 8)
    ("ugp" . 10) ("gp" . 11) ("cs0" . 12) ("cs1" . 13)))

(defun qemu-ours (cpu name)
  "our value of QEMU's register NAME, or nil when not compared"
  (let ((ctl (assoc name *qemu-ctrl* :test #'string=)))
    (cond ((and (> (length name) 1) (char= (char name 0) #\r) (every #'digit-char-p (subseq name 1)))
           (rr cpu (parse-integer name :start 1)))
          (ctl (cc cpu (cdr ctl)))
          ((string= name "p3_0") (loop for i below 4 sum (ash (pp cpu i) (* 8 i))))
          ((string= name "pc") (hex-pc cpu))
          (t nil))))

(defun qemu-check (m)
  (let ((total 0) (all-same 0))
    (dolist (p *qemu-ref*)
      (destructuring-bind (name addr words regs) p
        (poke-words addr words)
        (let ((cpu (make-hexagon)) (n 0) (same 0) (diffs nil))
          (funcall (mfn m "START") cpu addr 0)
          ;; a sys* program starts as QEMU's reset: system mode, Monitor with SSR.EX
          (when (and (>= (length name) 3) (string= (subseq name 0 3) "sys"))
            (funcall (mfn m "RESET-SYS") cpu 0 addr))
          (let ((k (funcall (mfn m "RUN") cpu 100000)))
            (unless (= (hex-stop cpu) 1)
              (push (format nil "no stop after ~D packets, exc ~D" k (hex-exc cpu)) diffs)))
          (dolist (r regs)
            (let ((ours (qemu-ours cpu (string-downcase (symbol-name (car r))))))
              (when ours
                (incf n)
                (if (= ours (cdr r))
                    (incf same)
                    (push (format nil "~(~A~) ours ~8,'0X, QEMU ~8,'0X" (car r) ours (cdr r)) diffs)))))
          (incf total)
          (when (and (= n same) (null diffs)) (incf all-same))
          (format t "~(~A~) ~A: ~D registers, ~D the same~%" m name n same)
          (dolist (d (reverse diffs)) (format t "  ~A~%" d)))))
    (format t "~D programs, ~D with all registers as QEMU's~%" total all-same)))

(qemu-check (first (hexagon-models)))
