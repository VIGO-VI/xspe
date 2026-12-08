;;;; qemu.lisp - a body of qemu.cmake in xspe's IA-64 interpreter: the record wrap.s writes, as hex.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The body's words (the .text of its object, *QEMU-BODY*) at 0x10000, the
;;;; state wrap.s gives it (all clear, the stack at 0x40000, the backing
;;;; store at 0x80000), called with b0 = 0 from an empty frame; run until it
;;;; returns to 0. Then the record of wrap.s, as qemu.cmake prints
;;;; qemu's: 16 bytes a line in hex.

(in-package :isa.ia64)

(defvar *cpu* (make-ia64))
(lib:ref-host-file-slurp *qemu-body*)
(let ((data (gethash *qemu-body* lib:*ref-host-files*)))
  (dotimes (i (length data)) (mem-write 8 (+ #x10000 i) (aref data i) :le)))
(setf (aref (ia64-gr *cpu*) 12) #x40000
      (aref (ia64-ar *cpu*) +ar-bspstore+) #x80000
      (aref (ia64-br *cpu*) 0) 0)
(ia64-start *cpu* #x10000)
(loop for n below 100000
      until (or (= (ia64-ip *cpu*) 0) (/= (ia64-exc *cpu*) 0) (/= (ia64-stop *cpu*) 0))
      do (ia64-step *cpu*))
(unless (and (= (ia64-exc *cpu*) 0) (= (ia64-ip *cpu*) 0))
  (format t "stopped at ~X slot ~D with exception ~D, refused ~D~%" (ia64-ip *cpu*) (ia64-ri *cpu*)
          (ia64-exc *cpu*) (ia64-refused *cpu*)))
(let ((rec (make-array 768 :initial-element 0)))
  (flet ((put (at n v) (dotimes (k n) (setf (aref rec (+ at k)) (ldb (byte 8 (* 8 k)) v)))))
    (let ((unat 0))
      (dotimes (r 32)
        (unless (member r '(0 1 12 13))
          (put (* 8 r) 8 (if (= (aref (ia64-nat *cpu*) r) 1) 0 (aref (ia64-gr *cpu*) r)))
          (setq unat (logior unat (ash (aref (ia64-nat *cpu*) r) r)))))
      (put 256 8 unat))
    (put 264 8 (ia64-pr *cpu*))
    (put 272 8 (aref (ia64-ar *cpu*) +ar-lc+))
    (put 280 8 (aref (ia64-ar *cpu*) +ar-ec+))
    (dotimes (f 30) (put (+ 288 (* 16 f)) 16 (aref (ia64-fr *cpu*) (+ f 2)))))
  (dotimes (l 48)
    (dotimes (k 16) (format t "~(~2,'0X~)" (aref rec (+ (* 16 l) k))))
    (terpri)))
