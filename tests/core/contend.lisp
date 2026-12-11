;;;; contend.lisp - the contention models and the scheduler of jobs that share resources (src/core/contend.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The models here are the mechanism's cases, not a machine's figures: a single bus that one master owns (as a
;;;; 2600's), a shared memory with an efficiency under contention (as a PC's DRAM or a PS3's XDR), and a resource
;;;; whose capacity is not known. Times in femtoseconds, capacities in MB/s; worked by hand in the comments.

(in-package :core)

(defun sched (title model jobs)
  (multiple-value-bind (phases total) (contend-schedule model jobs)
    (format t "~A: ~D fs~%" title total)
    (dolist (p phases) (format t "  ~D fs:~{ ~(~A~)~}~%" (car p) (cdr p)))))

;; one bus: the jobs on it never overlap; one that does not use it (the audio's mixer, in its own RAM) does
(defcontend bus1 :algorithm :exclusive :resources ((:bus)))
(sched "a single bus" 'bus1
       '((cpu :time-fs 76 :uses ((:bus . 1))) (video :time-fs 68 :uses ((:bus . 1)))
         (mixer :time-fs 50 :uses ())))
;; cpu 76 and video 68 one after the other (144); the mixer beside the cpu

;; a shared memory: 1000 MB/s alone, 700 per thousand of it when shared. A and B stream 4000 bytes each (4 us alone
;; = 4e9 fs); shared, 8000 bytes at 700 MB/s take 11.43 us, more than 4 + 4: one after the other. C computes 5 us
;; with 100 bytes, the longest, first: A joins it (4100 bytes at 700 MB/s, 5.86 us, under 5 + 4), B does not
;; (8100 bytes, 11.57 us, over 5.86 + 4), D (3 us, no bytes) joins the first phase: 5.86 + 4 = 9.86 us
(defcontend mem1 :algorithm :share :resources ((:dram :mbps 1000 :efficiency-permille 700)))
(sched "a shared memory, 700 per thousand under contention" 'mem1
       '((a :time-fs 4000000000 :uses ((:dram . 4000))) (b :time-fs 4000000000 :uses ((:dram . 4000)))
         (c :time-fs 5000000000 :uses ((:dram . 100))) (d :time-fs 3000000000 :uses ())))

;; the same with an efficiency of 1000: A and B together take 8000 bytes at 1000 MB/s, 8 us, the same as one
;; after the other, and the scheduler puts them together (no later)
(defcontend mem2 :algorithm :share :resources ((:dram :mbps 1000 :efficiency-permille 1000)))
(sched "a shared memory with no loss" 'mem2
       '((a :time-fs 4000000000 :uses ((:dram . 4000))) (b :time-fs 4000000000 :uses ((:dram . 4000)))))

;; a capacity not known: pessimistic, one at a time
(defcontend mem0 :algorithm :share :resources ((:dram :mbps nil)))
(sched "a memory of no known bandwidth" 'mem0
       '((a :time-fs 4000000000 :uses ((:dram . 4000))) (b :time-fs 4000000000 :uses ((:dram . 4000)))
         (c :time-fs 1000000000 :uses ())))

;; the run's test of a pair, as the lowered C has it (tests/lower/gsplit.lisp): A and B on mem1, then on mem2
(let ((cap (make-array 8 :element-type 'u64 :initial-element 0))
      (eff (make-array 8 :element-type 'u32 :initial-element 1000))
      (excl (make-array 8 :element-type 'u8 :initial-element 0))
      (da (make-array 8 :element-type 'u64 :initial-element 0))
      (db (make-array 8 :element-type 'u64 :initial-element 0)))
  (setf (aref cap 0) 1000 (aref eff 0) 700 (aref da 0) 4000 (aref db 0) 4000)
  (format t "together on mem1: ~D~%" (contend-together-p 4000000000 4000000000 1 cap eff excl da db))
  (setf (aref eff 0) 1000)
  (format t "together on mem2: ~D~%" (contend-together-p 4000000000 4000000000 1 cap eff excl da db))
  (setf (aref cap 0) 0)
  (format t "together, no capacity: ~D~%" (contend-together-p 4000000000 4000000000 1 cap eff excl da db)))
