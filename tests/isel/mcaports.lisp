;;;; mcaports.lisp - MCA-PRESSURE's load of each port: the least a spread of the uops gives, whatever
;;;; the order of the instructions, against the bound of each set of ports counted here by brute force.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)
(setq *print-pretty* nil)

(defvar *mp-seed* 20261211)
(defun mp-rnd (n)
  (setq *mp-seed* (mod (+ (* *mp-seed* 1103515245) 12345) 2147483648))
  (mod (ash *mp-seed* -8) n))

(defun mp-busiest (insns)
  (reduce #'max (mca-pressure (coerce (map 'list #'mca-unpack-insn insns) 'vector))))

(defun mp-brute (insns)
  "the most demand for each port of any set of ports, the demand of an instruction counted in a set that
   holds all its ports (a unit-bound one: its first port, then its set), as MCA-PRESSURE asks it"
  (let ((ins (map 'list #'mca-unpack-insn insns)) (best 0.0d0))
    (loop for s from 1 below (ash 1 6) do
      (let ((d 0.0d0))
        (dolist (c ins)
          (let* ((ports (svref c 3)) (np (logcount ports)))
            (if (mca-unit-bound-p c)
                (progn (when (logbitp (1- (integer-length (logand ports (- ports)))) s)
                         (incf d (float (svref c 1) 1.0d0)))
                       (when (= 0 (logandc2 ports s)) (incf d (float (1- (svref c 2)) 1.0d0))))
                (when (= 0 (logandc2 ports s))
                  (incf d (float (max (* (svref c 1) np) (svref c 2)) 1.0d0))))))
        (setq best (max best (/ d (logcount s))))))
    best))

(defun mp-random-block ()
  (loop for i below (1+ (mp-rnd 12))
        collect (let ((ports (1+ (mp-rnd 63))))
                  (list 1 (/ (1+ (mp-rnd 8)) 4.0) (1+ (mp-rnd 3)) ports -1 -1 -1))))

;; 1. two instructions on ports 0 and 1, two on ports 1 and 2: 4 uops on 3 ports, 4/3 on the busiest
;;    (a spread in steps, the instructions one after the other, gives 3/2)
(let ((b (list '(1 0.5 1 #b011 -1 -1 -1) '(1 0.5 1 #b011 -1 -1 -1)
               '(1 0.5 1 #b110 -1 -1 -1) '(1 0.5 1 #b110 -1 -1 -1))))
  (format t "two sets that share a port: ~,4F~%" (mp-busiest b)))

;; 2. random blocks: the busiest port's load is the bound of the densest set, and the same in each
;;    order of the block
(let ((same 0) (bound 0) (n 300))
  (dotimes (it n)
    (let* ((b (mp-random-block)) (p (mp-busiest b)))
      (when (< (abs (- p (mp-brute b))) 1.0d-6) (incf bound))
      (when (equalp (mca-pressure (coerce (map 'list #'mca-unpack-insn (reverse b)) 'vector))
                    (mca-pressure (coerce (map 'list #'mca-unpack-insn b) 'vector)))
        (incf same))))
  (format t "random blocks: the bound of the densest set ~D of ~D, the same reversed ~D of ~D~%"
          bound n same n))

;; 3. a unit-bound instruction (a divide) holds its first port, its other uops go to its set
(let ((b (list '(20 8.0 2 #b011 -1 -1 -1) '(1 0.5 1 #b011 -1 -1 -1))))
  (format t "a divide and an add on its ports: ~,4F~%" (mp-busiest b)))
