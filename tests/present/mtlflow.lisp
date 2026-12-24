;;;; mtlflow.lisp - live Apple GPU test: an RSX fragment IFE through the Metal pair.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One full-screen quad. The fragment's IFE compares the fragment's x
;;;; coordinate with 32, writes red when it is greater and green otherwise.
;;;; The left half must be green and the right half red, so both arms and the
;;;; merge at the join block run on the device.

(in-package :rsxmtl)

(defconstant +io+ #x10000000)
(defconstant +control+ #x0FFFF000)
(defconstant +labels+ #x0FF00000)

(defmacro define-words (name form)
  (let ((words (eval form)))
    `(progn
       (declaim (type (simple-array (unsigned-byte 32) (,(length words))) ,name))
       (defparameter ,name (make-array ,(length words) :element-type '(unsigned-byte 32)
                                                       :initial-contents ',words)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun vp-words ()
    (loop for i in (list (isa.rsx::vp-assemble :vec 'isa.rsx::vmov :vres t :dst 0 :isrc 0
                                               :src0 (isa.rsx::vp-src-bits :input 0))
                         (isa.rsx::vp-assemble :vec 'isa.rsx::vmov :vres t :dst 1 :isrc 3
                                               :src0 (isa.rsx::vp-src-bits :input 0) :end t))
          append (loop for k below 4 collect (ldb (byte 32 (* 32 (- 3 k))) i))))

  (defun fp-words ()
    "slots: add, const, ife, mov, const, mov, const, nop"
    (isa.rsx::fp-memory-words
     (list (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :src0 (isa.rsx::fp-src-bits :input 0)
                                 :src1 (isa.rsx::fp-src-bits :const 0 :neg t)
                                 :setcc t :ccm 0)
           (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
           (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "x" :else 5 :endo 7)
           (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 1))
           (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 2))
           (isa.rsx::fp-constant 0.0 1.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

  (defun fp-kil-words ()
    "slots: add, const, kil, mov, const, nop"
    (isa.rsx::fp-memory-words
     (list (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :src0 (isa.rsx::fp-src-bits :input 0)
                                 :src1 (isa.rsx::fp-src-bits :const 0 :neg t)
                                 :setcc t :ccm 0)
           (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
           (isa.rsx::fp-assemble 'isa.rsx::kil :cond "gt" :csw "x")
           (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 1))
           (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

  (defun fp-loop-words ()
    "slots: mov, const, loop, add, const, nop"
    (isa.rsx::fp-memory-words
     (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 0))
           (isa.rsx::fp-constant 0.0 0.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::loop :count 3 :start 0 :step 0 :endo 5
                                 :cond "lt eq gt")
           (isa.rsx::fp-assemble 'isa.rsx::add :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :temp 0)
                                 :src1 (isa.rsx::fp-src-bits :const 1))
           (isa.rsx::fp-constant 0.25 0.0 0.0 0.0)
           (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

  (defun fp-brk-words ()
    "slots: mov, const, mov, const, loop, add, const, add, const, brk, nop, nop"
    (isa.rsx::fp-memory-words
     (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 0))
           (isa.rsx::fp-constant 0.0 0.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 1))
           (isa.rsx::fp-constant -1.0 0.0 0.0 0.0)
           (isa.rsx::fp-assemble 'isa.rsx::loop :count 4 :start 0 :step 0 :endo 11
                                 :cond "lt eq gt")
           (isa.rsx::fp-assemble 'isa.rsx::add :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :temp 0)
                                 :src1 (isa.rsx::fp-src-bits :const 2))
           (isa.rsx::fp-constant 0.25 0.0 0.0 0.0)
           (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :attr 1 :setcc t :ccm 0
                                 :src0 (isa.rsx::fp-src-bits :temp 1)
                                 :src1 (isa.rsx::fp-src-bits :const 3))
           (isa.rsx::fp-constant 0.5 0.0 0.0 0.0)
           (isa.rsx::fp-assemble 'isa.rsx::brk :cond "gt" :csw "x")
           (isa.rsx::fp-assemble 'isa.rsx::nop)
           (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

  (defun fp-ret-words ()
    "slots: mov, const, add, const, ife, ret, mov, const, nop"
    (isa.rsx::fp-memory-words
     (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 0))
           (isa.rsx::fp-constant 0.0 1.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :setcc t :ccm 0
                                 :src0 (isa.rsx::fp-src-bits :input 0)
                                 :src1 (isa.rsx::fp-src-bits :const 1 :neg t))
           (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
           (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "x" :else 6 :endo 8)
           (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
           (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 2))
           (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

  (defun fp-cal-words ()
    "slots: mov, const, add, const, cal, ret, nop, nop, mov, const, ret, nop"
    (isa.rsx::fp-memory-words
     (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 0))
           (isa.rsx::fp-constant 0.0 1.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :setcc t :ccm 0
                                 :src0 (isa.rsx::fp-src-bits :input 0)
                                 :src1 (isa.rsx::fp-src-bits :const 1 :neg t))
           (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
           (isa.rsx::fp-assemble 'isa.rsx::cal :cond "gt" :csw "x" :else 8)
           (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
           (isa.rsx::fp-assemble 'isa.rsx::nop)
           (isa.rsx::fp-assemble 'isa.rsx::nop)
           (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                 :src0 (isa.rsx::fp-src-bits :const 2))
           (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
           (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
           (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

  (defun flow-frame-source (program)
    "a full-screen quad with the fragment program at PROGRAM"
    `((NV4097_SET_CONTEXT_DMA_COLOR_A #xFEED0000 #xFEED0000)
      (NV4097_SET_SURFACE_CLIP_HORIZONTAL ,(ash 64 16) ,(ash 32 16) #x148 256 0 #x10000)
      (NV4097_SET_SURFACE_PITCH_Z 256)
      (NV4097_SET_SURFACE_COLOR_TARGET 1)
      (NV4097_SET_VIEWPORT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_SET_VIEWPORT_OFFSET 32.0 16.0 0.5 0.0 32.0 16.0 0.5 0.0)
      (NV4097_SET_SCISSOR_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_SET_COLOR_CLEAR_VALUE #xFF204080)
      (NV4097_SET_ZSTENCIL_CLEAR_VALUE #xFFFFFF00)
      (NV4097_SET_CLEAR_RECT_HORIZONTAL ,(ash 64 16) ,(ash 32 16))
      (NV4097_CLEAR_SURFACE #xF3)
      (NV4097_SET_TRANSFORM_PROGRAM_LOAD 0)
      (NV4097_SET_TRANSFORM_PROGRAM ,@(vp-words))
      (NV4097_SET_TRANSFORM_PROGRAM_START 0)
      (NV4097_SET_VERTEX_ATTRIB_OUTPUT_MASK 3)
      (NV4097_SET_SHADER_CONTROL #x40)
      (NV4097_SET_SHADER_PROGRAM ,program)
      (NV4097_SET_VERTEX_DATA_ARRAY_OFFSET #x80100000 0 0 #x80100100)
      (NV4097_SET_VERTEX_DATA_ARRAY_FORMAT #x1042 0 0 #x0444)
      (NV4097_SET_BEGIN_END 8) (NV4097_DRAW_ARRAYS ,(ash 4 24)) (NV4097_SET_BEGIN_END 0)
      (GCM_FLIP_COMMAND 0)
      done
      (:jump done)))

  (defparameter *frame-source* (flow-frame-source #x20001))
  (defparameter *frame-kil-source* (flow-frame-source #x30001))
  (defparameter *frame-loop-source* (flow-frame-source #x40001))
  (defparameter *frame-brk-source* (flow-frame-source #x50001))
  (defparameter *frame-ret-source* (flow-frame-source #x60001))
  (defparameter *frame-cal-source* (flow-frame-source #x70001))

  (defun vertex-words ()
    (mapcar #'f32-bits
            '(-1.0 -1.0 0.5 1.0   1.0 -1.0 0.5 1.0   1.0 1.0 0.5 1.0   -1.0 1.0 0.5 1.0))))

(define-words *frame* (rsx-assemble #x1000 *frame-source*))
(define-words *frame-kil* (rsx-assemble #x2000 *frame-kil-source*))
(define-words *frame-loop* (rsx-assemble #x3000 *frame-loop-source*))
(define-words *frame-brk* (rsx-assemble #x4000 *frame-brk-source*))
(define-words *frame-ret* (rsx-assemble #x5000 *frame-ret-source*))
(define-words *frame-cal* (rsx-assemble #x6000 *frame-cal-source*))
(define-words *positions* (vertex-words))
(define-words *colours* (list #xFFFFFFFF #xFFFFFFFF #xFFFFFFFF #xFFFFFFFF))
(define-words *fragment-program* (fp-words))
(define-words *fragment-program-kil* (fp-kil-words))
(define-words *fragment-program-loop* (fp-loop-words))
(define-words *fragment-program-brk* (fp-brk-words))
(define-words *fragment-program-ret* (fp-ret-words))
(define-words *fragment-program-cal* (fp-cal-words))
(defmacro frame-end () (cdr (assoc 'done (rsx-assemble-labels #x1000 *frame-source*))))
(defmacro frame-kil-end () (cdr (assoc 'done (rsx-assemble-labels #x2000 *frame-kil-source*))))
(defmacro frame-loop-end () (cdr (assoc 'done (rsx-assemble-labels #x3000 *frame-loop-source*))))
(defmacro frame-brk-end () (cdr (assoc 'done (rsx-assemble-labels #x4000 *frame-brk-source*))))
(defmacro frame-ret-end () (cdr (assoc 'done (rsx-assemble-labels #x5000 *frame-ret-source*))))
(defmacro frame-cal-end () (cdr (assoc 'done (rsx-assemble-labels #x6000 *frame-cal-source*))))

(declaim (type rsx *rsx*))
(defvar *rsx* (make-rsx))

(defun rsx-event (rsx kind)
  "the RSX's events while the Metal presenter is open: the pair's draws and flips"
  (declare (type rsx rsx) (type u8 kind))
  (let ((p *present*))
    (when (= (pr-open p) 1)
      (cond ((= kind +rsx-event-clear+) (present-clear p (rsx-gfx rsx)))
            ((= kind +rsx-event-draw+) (rsxmtl-draw p rsx))
            ((= kind +rsx-event-flip+) (rsxmtl-flip p rsx))
            ((= kind +rsx-event-sync+) (rsxmtl-sync p rsx)))))
  nil)

(defun count-line (label x)
  (host-write-string label)
  (host-write-string " ")
  (host-write-udec x)
  (host-newline))

(defun show (label x)
  (declare (type (unsigned-byte 32) x))
  (host-write-string label)
  (host-write-string " ")
  (host-write-hex x 8)
  (host-newline))

(define-entry main "main" ()
  (let ((r *rsx*))
    (setf (rsx-io-base r) +io+ (rsx-io-size r) #x1000000 (rsx-control r) +control+ (rsx-label-base r) +labels+
          (aref (rsx-display-width r) 0) 64 (aref (rsx-display-height r) 0) 32 (rsx-display-count r) 1)
    (dotimes (i 16) (mem-write 32 (+ +io+ #x100000 (* 4 i)) (aref *positions* i)))
    (dotimes (i 4) (mem-write 32 (+ +io+ #x100100 (* 4 i)) (aref *colours* i)))
    (dotimes (i (length *fragment-program*))
      (mem-write 32 (+ #xC0020000 (* 4 i)) (aref *fragment-program* i)))
    (dotimes (i (length *fragment-program-kil*))
      (mem-write 32 (+ #xC0030000 (* 4 i)) (aref *fragment-program-kil* i)))
    (dotimes (i (length *fragment-program-loop*))
      (mem-write 32 (+ #xC0040000 (* 4 i)) (aref *fragment-program-loop* i)))
    (dotimes (i (length *fragment-program-brk*))
      (mem-write 32 (+ #xC0050000 (* 4 i)) (aref *fragment-program-brk* i)))
    (dotimes (i (length *fragment-program-ret*))
      (mem-write 32 (+ #xC0060000 (* 4 i)) (aref *fragment-program-ret* i)))
    (dotimes (i (length *fragment-program-cal*))
      (mem-write 32 (+ #xC0070000 (* 4 i)) (aref *fragment-program-cal* i)))
    (dotimes (i (length *frame*)) (mem-write 32 (+ +io+ #x1000 (* 4 i)) (aref *frame* i)))
    (dotimes (i (length *frame-kil*)) (mem-write 32 (+ +io+ #x2000 (* 4 i)) (aref *frame-kil* i)))
    (dotimes (i (length *frame-loop*)) (mem-write 32 (+ +io+ #x3000 (* 4 i)) (aref *frame-loop* i)))
    (dotimes (i (length *frame-brk*)) (mem-write 32 (+ +io+ #x4000 (* 4 i)) (aref *frame-brk* i)))
    (dotimes (i (length *frame-ret*)) (mem-write 32 (+ +io+ #x5000 (* 4 i)) (aref *frame-ret* i)))
    (dotimes (i (length *frame-cal*)) (mem-write 32 (+ +io+ #x6000 (* 4 i)) (aref *frame-cal* i)))
    (mem-write 32 (+ +control+ 4) #x1000)
    (mem-write 32 +control+ (frame-end))
    (if (/= (present-open 64 32 2) 0)
        (progn (host-write-string "SKIP: no Metal device") (host-newline))
        (let ((p *present*))
          (count-line "commands" (rsx-run r 1000))
          (show "left ife (8,16)" (host-mtlp-pixel 8 16))
          (show "right ife (56,16)" (host-mtlp-pixel 56 16))
          (mem-write 32 (+ +control+ 4) #x2000)
          (mem-write 32 +control+ (frame-kil-end))
          (count-line "commands 2" (rsx-run r 1000))
          (count-line "status 2" (rsx-status r))
          (count-line "frames" (pr-frames p))
          (count-line "draws" (pr-draws p))
          (count-line "skipped" (pr-skipped p))
          (count-line "program fail" *rsxmtl-prog-fail*)
          (count-line "fs failures" *rsxmtl-fs-failures*)
          (count-line "fail flow" isel::*rsx-air-fail-flow*)
          (show "left kil (8,16)" (host-mtlp-pixel 8 16))
          (show "right kil (56,16)" (host-mtlp-pixel 56 16))
          (mem-write 32 (+ +control+ 4) #x3000)
          (mem-write 32 +control+ (frame-loop-end))
          (count-line "commands 3" (rsx-run r 1000))
          (count-line "status 3" (rsx-status r))
          (count-line "frames" (pr-frames p))
          (count-line "draws" (pr-draws p))
          (count-line "skipped" (pr-skipped p))
          (count-line "program fail" *rsxmtl-prog-fail*)
          (count-line "fs failures" *rsxmtl-fs-failures*)
          (count-line "fail flow" isel::*rsx-air-fail-flow*)
          (show "left loop (8,16)" (host-mtlp-pixel 8 16))
          (show "right loop (56,16)" (host-mtlp-pixel 56 16))
          (mem-write 32 (+ +control+ 4) #x4000)
          (mem-write 32 +control+ (frame-brk-end))
          (count-line "commands 4" (rsx-run r 1000))
          (count-line "status 4" (rsx-status r))
          (count-line "frames after brk" (pr-frames p))
          (count-line "draws after brk" (pr-draws p))
          (count-line "skipped after brk" (pr-skipped p))
          (count-line "program fail after brk" *rsxmtl-prog-fail*)
          (count-line "fs failures after brk" *rsxmtl-fs-failures*)
          (count-line "fail flow after brk" isel::*rsx-air-fail-flow*)
          (show "left brk (8,16)" (host-mtlp-pixel 8 16))
          (show "right brk (56,16)" (host-mtlp-pixel 56 16))
          (mem-write 32 (+ +control+ 4) #x5000)
          (mem-write 32 +control+ (frame-ret-end))
          (count-line "commands 5" (rsx-run r 1000))
          (count-line "status 5" (rsx-status r))
          (count-line "frames after ret" (pr-frames p))
          (count-line "draws after ret" (pr-draws p))
          (count-line "skipped after ret" (pr-skipped p))
          (count-line "program fail after ret" *rsxmtl-prog-fail*)
          (count-line "fs failures after ret" *rsxmtl-fs-failures*)
          (count-line "fail flow after ret" isel::*rsx-air-fail-flow*)
          (show "left ret (8,16)" (host-mtlp-pixel 8 16))
          (show "right ret (56,16)" (host-mtlp-pixel 56 16))
          (mem-write 32 (+ +control+ 4) #x6000)
          (mem-write 32 +control+ (frame-cal-end))
          (count-line "commands 6" (rsx-run r 1000))
          (count-line "status 6" (rsx-status r))
          (count-line "frames after cal" (pr-frames p))
          (count-line "draws after cal" (pr-draws p))
          (count-line "skipped after cal" (pr-skipped p))
          (count-line "program fail after cal" *rsxmtl-prog-fail*)
          (count-line "fs failures after cal" *rsxmtl-fs-failures*)
          (count-line "fail flow after cal" isel::*rsx-air-fail-flow*)
          (show "left cal (8,16)" (host-mtlp-pixel 8 16))
          (show "right cal (56,16)" (host-mtlp-pixel 56 16))
          (present-close))))
  0)
