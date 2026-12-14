;;;; usseair_prog.lisp - a USSE program's copies into an AIR module, and its clip position exported.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The four words are the vertex program of tests/sys/vita/gxm.s, which the ISA's interpreter
;;;; writes to out words 0..3 as (0, 0, 0, 1): O0 = x, O1 = y, O2 = z, O3 = w, one word each. This
;;;; checks the translator's own bookkeeping (four instructions, no refusal, the module finished,
;;;; the position exported). The position's value is proved where it is drawn, by a pixel.

(in-package :isel)

(defun usseair-put (at w)
  (declare (type u32 at) (type (unsigned-byte 64) w))
  (mem-write 64 at w :le)
  nil)

(let* ((sh (isa.air:make-air-shader))
       (iface (make-shade-iface))
       (at #x100)
       (len 0))
  (declare (type u32 at len))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at #x3800052183000000)          ; vmov.f32 o0.xy, pa0.xy
  (usseair-put (+ at 8) #x3802052181040000)    ; vmov.f32 o2.x, #0
  (usseair-put (+ at 16) #x3802052182040040)   ; vmov.f32 o3.x, #1
  (usseair-put (+ at 24) #x3800052183080080)   ; vmov.f32 o4.xy, pa4.xy
  (setq len (usseair-program sh at 4))
  (format t "usseairt: steps ~d refused ~d why ~d module ~d~%"
          *usseair-steps* *usseair-refused* *usseair-why* len)
  ;; the ids themselves shift with any emission change, so the golden records that four words and
  ;; the exported position were set, not their numbers
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (c 4)
      (when (/= (aref *usseair-bank* (+ (* 2 256) c)) 0) (setq n (+ n 1))))
    (format t "out words set ~d exported ~d~%" n (if (= *usseair-out* 0) 0 1))
    (unless (and (= n 4) (/= *usseair-out* 0))
      (error "usseairt: the position's words were not all written")))
  (when (or (/= *usseair-steps* 4) (/= *usseair-refused* 0) (/= *usseair-why* 0)
            (= len 0) (= *usseair-out* 0))
    (error "usseairt: the program did not translate")))
