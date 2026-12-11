;;;; mcanative.lisp - MCA's analytic price as ctil runs it, against its Lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. MCAcore as ctil runs it, the C it lowered from src/isel/mcacore.lisp (docs/ctil.md, "Engines"),
;;;;    against the same engine evaluated as Lisp (%NATIVES off): the same random blocks both ways
;;;;    (unit-bound and pipelined instructions, shared and carried operands, NOPs, the three register
;;;;    classes, spills past a few registers), each price compared by its bits. Then a loop's critical
;;;;    path both ways, and MCA-PRESSURE, MCA-LATENCY-BOUND and MCA-LIVE-OF, which mca-run and the
;;;;    tests call.
;;;; 2. What the price must answer, worked by hand: two independent adds on two ports (1 cycle); a
;;;;    chain of three latencies (12 cycles of path, over the overlap 32 / 3 less than the port's 3); a
;;;;    divider that holds its port (6); a sum of four leaves of class 1, which needs 3 registers in
;;;;    Sethi-Ullman's order (1 spill past 2: 2 uops more and 1 cycle).
;;;; 3. A block past the engine's instructions: refused (MCAG-BEGIN 0, MCAG-FAILED +MCAK-FULL-INSNS+);
;;;;    MCA-DAG-COST then signals an error that names the capacity.

(in-package :isel)
(setq *print-pretty* nil)
#-ctil (defun %natives (on) (declare (ignore on)) t)

(defvar *mn-seed* 7)
(defun mn-rnd (n) (setq *mn-seed* (mod (+ (* *mn-seed* 1103515245) 12345) 2147483648)) (mod (ash *mn-seed* -8) n))

(defun mn-block (n)
  "N random descriptors (mca.lisp's header): latency and throughput of quarters, 1 to 3 uops, 1 to 3
   ports of 12, operands before each instruction (some carried), now and then a NOP, a class 0 to 3"
  (loop for i below n
        collect (let ((dep (lambda () (if (and (> i 0) (< (mn-rnd 4) 3)) (mn-rnd i) -1)))
                      (ports 0))
                  (dotimes (k (+ 1 (mn-rnd 3))) (setq ports (logior ports (ash 1 (mn-rnd 12)))))
                  (list (* 0.25 (+ 1 (mn-rnd 20))) (* 0.25 (+ 1 (mn-rnd 16))) (+ 1 (mn-rnd 3)) ports
                        (funcall dep) (funcall dep) (funcall dep)
                        (if (= (mn-rnd 5) 0) 1 0) 0 0
                        (if (= (mn-rnd 9) 0) 1 0) (mn-rnd 4)))))

(defun mn-canon (r)
  "a price with each float as its bits, for EQUAL"
  (list (mapcar #'f64-bits (subseq r 0 5)) (sixth r) (seventh r) (eighth r)))

(defun mn-all ()
  "the prices of 20 random blocks of 1 to 100 instructions, with and without registers; a loop's
   critical path; and the wrappers' answers"
  (setq *mn-seed* 7)
  (append
   (loop for b below 20
         collect (let ((insns (mn-block (+ 1 (mn-rnd 100)))))
                   (list (mn-canon (mca-dag-cost 6 320 96 12 insns))
                         (mn-canon (mca-dag-cost 6 320 96 12 insns (list 1.0 (+ 1 (mn-rnd 6)) (+ 1 (mn-rnd 6)) 2)))
                         (mn-canon (mca-dag-cost 4 64 32 12 insns (list 2.5 2 2 0))))))
   (let* ((insns (mn-block 50)) (ins (coerce (map 'list #'mca-unpack-insn insns) 'vector)))
     (list (f64-bits (mca-latency-bound ins t)) (f64-bits (mca-latency-bound ins nil))
           (map 'list #'f64-bits (mca-pressure ins)) (mca-live-of ins)))))

(let* ((c (progn (%natives t) (mn-all)))
       (l (progn (%natives nil) (prog1 (mn-all) (%natives t)))))
  (format t "the C and the Lisp of mcacore: ~:[differ~;the same~], ~D blocks~%" (equal c l) (- (length c) 4)))

;;; 2. by hand

(defun mn-show (what r)
  (format t "~A: cost ~,3F latency ~,3F port ~,3F front end ~,3F uops ~,1F busiest ~D live ~A spills ~D~%"
          what (first r) (second r) (third r) (fourth r) (fifth r) (sixth r) (seventh r) (eighth r)))

;; two independent adds of 1 cycle, each on ports 0 and 1: one cycle of ports for both
(mn-show "two adds" (mca-dag-cost 4 64 32 12 '((1 0.5 1 3 -1 -1 -1) (1 0.5 1 3 -1 -1 -1))))
;; a chain of latencies 3, 4, 5: a critical path of 12 over an overlap of 32 / 3
(mn-show "a chain" (mca-dag-cost 4 64 32 12 '((3 1 1 1 -1 -1 -1) (4 1 1 1 0 -1 -1) (5 1 1 1 1 -1 -1))))
;; a divider: reciprocal throughput 6 on port 0, unit-bound, holds port 0 for 6 cycles
(mn-show "a divider" (mca-dag-cost 4 64 32 12 '((12 6 1 1 -1 -1 -1))))
;; four leaves of class 1 summed by a tree: 3 registers at once; past 2, 1 spill at 1.0
(let ((leaves '((1 1 1 1 -1 -1 -1 0 0 0 0 1) (1 1 1 1 -1 -1 -1 0 0 0 0 1)
                (1 1 1 1 -1 -1 -1 0 0 0 0 1) (1 1 1 1 -1 -1 -1 0 0 0 0 1)))
      (adds '((1 1 1 1 0 1 -1 0 0 0 0 1) (1 1 1 1 2 3 -1 0 0 0 0 1) (1 1 1 1 4 5 -1 0 0 0 0 1))))
  (mn-show "four leaves, 2 registers" (mca-dag-cost 4 64 32 12 (append leaves adds) '(1.0 2 0 0)))
  (mn-show "four leaves, no limit" (mca-dag-cost 4 64 32 12 (append leaves adds))))

;;; 3. past the capacity

(format t "a block of ~D: begin ~D, failed ~D; of ~D: begin ~D~%" (+ +mcak-insns+ 1)
        (mcag-begin (+ +mcak-insns+ 1)) (mcag-failed) +mcak-insns+ (mcag-begin +mcak-insns+))
