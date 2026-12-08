;;;; presentsw.lisp - the PS3's RSX events on the CPU (XSPE_GPU=sw), present.lisp's place in that build: the software rasterizer draws them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pair of the RSX with the software rasterizer (src/present/swraster.lisp): clears and draws
;;;; are the abstract state's (the RSX's methods set it, src/isa/rsx/nv4097.lisp), drawn by the
;;;; rasterizer; this pair gives it the programs, through swshade.lisp's hooks, run by the RSX's own
;;;; interpreters on each worker's shading machine:
;;;;   vertex     VP-RUN (src/isa/rsx/vp.lisp) from the program's start slot, the constants and the
;;;;              branch bits of the draw; an attribute that is not enabled reads its register
;;;;              (NV4097_SET_VERTEX_DATA4F_M, #x1C00); output o[0] the position, o[n] varying n - 1
;;;;   fragment   FP-RUN (src/isa/rsx/fp.lisp) at the program's address: inputs WPOS, COL0 (o1, or o3
;;;;              on a back face with two-sided colour), COL1 (o2, o4), FOGC (o5), TEX0..7 (o7..o14),
;;;;              TEX8 (o15), TEX9 (o6), SSA; colour targets from R0 R2 R3 R4 (H0 H4 H6 H8 without
;;;;              SET_SHADER_CONTROL #x40), depth from R1.z with #x0E: as src/isel/rsxspvt.lisp reads them
;;;; Flat shading (SET_SHADE_MODE) makes the colours flat; the other varyings are perspective-correct.
;;;; A flip shows the surface the rasterizer drew at the display buffer's address, or the buffer as the
;;;; guest memory holds it when nothing was drawn there (as presenti9.lisp shows it).

(defpackage :sys.ps3.present
  (:use :cl :core :lib :isa.rsx)
  (:export #:ps3-present-status #:ps3-present-forget-uploads #:ps3-trace-until))

(in-package :sys.ps3.present)

(declaim (type (simple-array u32 (2176)) *ps3sw-program*) (type (simple-array u32 (1872)) *ps3sw-constants*)
         (type (simple-array u32 (64)) *ps3sw-defaults*) (type u32 *ps3sw-branch-bits*)
         (type u32 *ps3sw-flips* *ps3sw-shown-guest* *ps3sw-gen* *ps3sw-fp* *ps3sw-control* *ps3sw-vp-start*)
         (type u1 *ps3sw-two-side*)
         (type (simple-array u32 (32)) *ps3sw-worker-gen*))
;; what the hooks read of the RSX, copied when a draw begins (the workers read these)
(defvar *ps3sw-program* (make-array 2176 :element-type 'u32 :initial-element 0))
(defvar *ps3sw-constants* (make-array 1872 :element-type 'u32 :initial-element 0))
(defvar *ps3sw-defaults* (make-array 64 :element-type 'u32 :initial-element 0))
(defparameter *ps3sw-branch-bits* 0)
(defvar *ps3sw-flips* 0 "flips seen while the presenter is open")
(defvar *ps3sw-shown-guest* 0 "flips shown from guest memory: nothing drawn at the display buffer")
(defvar *ps3sw-gen* 1 "the draw's number: a worker whose machine has another copies the constants")
(defvar *ps3sw-worker-gen* (make-array 32 :element-type 'u32 :initial-element 0))
(defvar *ps3sw-fp* 0)
(defvar *ps3sw-control* 0)
(defvar *ps3sw-vp-start* 0)
(defvar *ps3sw-two-side* 0)

(defun ps3sw-take-rsx (rsx)
  "the RSX's programs, constants and attribute registers for the draw's hooks"
  (declare (type rsx rsx))
  (dotimes (k 2176) (setf (aref *ps3sw-program* k) (aref (rsx-program rsx) k)))
  (dotimes (k 1872) (setf (aref *ps3sw-constants* k) (aref (rsx-constants rsx) k)))
  (dotimes (k 64) (setf (aref *ps3sw-defaults* k) (aref (rsx-regs rsx) (+ (ash #x1C00 -2) k))))
  (setq *ps3sw-branch-bits* (mreg NV4097_SET_TRANSFORM_BRANCH_BITS)
        *ps3sw-control* (mreg NV4097_SET_SHADER_CONTROL)
        *ps3sw-two-side* (if (= (mreg NV4097_SET_TWO_SIDE_LIGHT_EN) 0) 0 1))
  nil)

(defun present:present-sw-program-begin (gfx)
  "the draw's programs: the VP's start, the FP's address and control; which varyings and how"
  (declare (type gfx gfx))
  (progn
    (setq *ps3sw-gen* (wrap 32 (+ *ps3sw-gen* 1))
          *ps3sw-vp-start* (ldb (byte 16 0) (gs program (gfx-code shade-stage vertex) identity))
          *ps3sw-fp* (wrap 32 (gs program (gfx-code shade-stage fragment) identity)))
    (when (= *ps3sw-fp* 0) (return-from present:present-sw-program-begin 0))
    ;; o1..o15 as varyings 0..14; the colours (o1..o4) flat with flat shading
    (setq present:*sw-varying-mask* #x7FFF
          present:*sw-fs-kills* 1
          present:*sw-fs-writes-depth* (if (logtest *ps3sw-control* #x0E) 1 0))
    (let ((flat (= (gs raster shade-model) (gfx-code shade-model flat))))
      (dotimes (k 16)
        (setf (aref present:*sw-varying-interp* k)
              (if (and flat (< k 4)) (gfx-code shade-interp flat) (gfx-code shade-interp smooth))))))
  1)

(defun present:present-sw-vertex (gfx w v)
  "vertex V through the vertex program on worker W's machine"
  (declare (type gfx gfx) (type u32 w v))
  (let ((sh (present:sw-shade w)))
    (unless (= (aref *ps3sw-worker-gen* w) *ps3sw-gen*)
      (setf (aref *ps3sw-worker-gen* w) *ps3sw-gen*)
      (dotimes (k 1872) (setf (aref (sh-const sh) k) (aref *ps3sw-constants* k))))
    (shade-reset sh)
    (dotimes (i 16)
      (unless (= (gs vertex-attribute i enable) 1)
        (dotimes (k 4) (setf (aref (sh-in sh) (+ (* 4 i) k)) (aref *ps3sw-defaults* (+ (* 4 i) k))))))
    (present::sw-fetch-attrs gfx sh v)
    (setf (sh-branch-bits sh) *ps3sw-branch-bits*)
    (vp-run sh *ps3sw-program* *ps3sw-vp-start* 4096)
    (dotimes (slot 16)
      (dotimes (c 4)
        (setf (present:sw-vs-out w slot c) (bits-f32 (aref (sh-out sh) (+ (* 4 slot) c)))))))
  nil)

(defmacro ps3sw-in-from (w sh attr varying)
  `(dotimes (c 4)
     (setf (aref (sh-in ,sh) (+ (* 4 ,attr) c)) (f32-bits (present:sw-fs-in ,w ,varying c)))))

(defun ps3sw-half (sh word half)
  "half HALF (0 low) of temporary word WORD as a float"
  (declare (type shade sh) (type u32 word) (type u1 half))
  (bits-f32 (bits16-f32 (ldb (byte 16 (* 16 half)) (aref (sh-temp sh) word)))))

(defun present:present-sw-fragment (w)
  "the fragment program on worker W's machine -> 1, or 0 when it killed the fragment"
  (declare (type u32 w))
  (let ((sh (present:sw-shade w)) (back (if (= (present:sw-fs-facing w) 1) 0 1)))
    (declare (type u1 back))
    (shade-reset sh)
    (setf (aref (sh-in sh) 0) (f32-bits (present:sw-fs-x w)) (aref (sh-in sh) 1) (f32-bits (present:sw-fs-y w))
          (aref (sh-in sh) 2) (f32-bits (present:sw-fs-z w)) (aref (sh-in sh) 3) (f32-bits (present:sw-fs-w w)))
    (if (and (= *ps3sw-two-side* 1) (= back 1))
        (progn (ps3sw-in-from w sh 1 2) (ps3sw-in-from w sh 2 3))
        (progn (ps3sw-in-from w sh 1 0) (ps3sw-in-from w sh 2 1)))
    (ps3sw-in-from w sh 3 4)
    (dotimes (t8 8) (ps3sw-in-from w sh (+ 4 t8) (+ 6 t8)))
    (ps3sw-in-from w sh 12 14)
    (ps3sw-in-from w sh 13 5)
    (let ((f (if (= back 1) #xBF800000 #x3F800000)))
      (dotimes (c 4) (setf (aref (sh-in sh) (+ 56 c)) f)))
    (fp-run sh *ps3sw-fp* 65536)
    (when (= (sh-killed sh) 1)
      (return-from present:present-sw-fragment 0))
    (dotimes (tg 4)
      (let ((r (if (= tg 0) 0 (+ tg 1))))
        (declare (type u8 r))
        (if (logtest *ps3sw-control* #x40)
            (dotimes (c 4)
              (setf (present:sw-fs-out w tg c) (bits-f32 (aref (sh-temp sh) (+ (* 4 r) c)))))
            ;; H(2r): R r's x and y words, x the low half of R.x
            (dotimes (c 4)
              (setf (present:sw-fs-out w tg c) (ps3sw-half sh (+ (* 4 r) (ash c -1)) (logand c 1)))))))
    (when (logtest *ps3sw-control* #x0E)
      (present:sw-fs-set-depth w (bits-f32 (aref (sh-temp sh) 6)))))
  1)

(defun ps3sw-show-guest (rsx)
  "the display buffer of the last flip as the guest memory holds it (bytes A R G B)"
  (declare (type rsx rsx))
  (let* ((b (ldb (byte 3 0) (rsx-flip-buffer rsx)))
         (w (aref (rsx-display-width rsx) b)) (h (aref (rsx-display-height rsx) b))
         (pitch (aref (rsx-display-pitch rsx) b))
         (base (wrap 32 (+ (rsx-local-base rsx) (aref (rsx-display-offset rsx) b)))))
    (declare (type u32 b w h pitch base))
    (when (or (= w 0) (= h 0) (>= b (max 1 (rsx-display-count rsx))))
      (return-from ps3sw-show-guest nil))
    (when (= pitch 0) (setq pitch (* 4 w)))
    (when (= (present:present-picture w h) 1)
      (dotimes (y h)
        (let ((row (wrap 32 (+ base (* y pitch)))) (i (* y w)))
          (declare (type u32 row i))
          (dotimes (x w)
            (let ((v (mem-read 32 (wrap 32 (+ row (* x 4))))))
              (declare (type u32 v))
              (present:present-picture-put (+ i x)
                                           (logior #xFF000000 (ash (ldb (byte 8 0) v) 16)
                                                   (ash (ldb (byte 8 8) v) 8) (ldb (byte 8 16) v)))))))
      (present:present-show)
      (setq *ps3sw-shown-guest* (wrap 32 (+ *ps3sw-shown-guest* 1)))))
  nil)

(defun rsx-event (rsx kind)
  "the RSX's events while the presenter is open: clears and draws to the rasterizer, a flip shown"
  (declare (type rsx rsx) (type u8 kind))
  (when (= (present:pr-open present:*present*) 1)
    (let ((gfx (rsx-gfx rsx)))
      (cond ((= kind +rsx-event-clear+) (present:present-sw-clear gfx))
            ((= kind +rsx-event-draw+) (ps3sw-take-rsx rsx) (present:present-sw-draw gfx))
            ((= kind +rsx-event-flip+)
             (setq *ps3sw-flips* (wrap 32 (+ *ps3sw-flips* 1)))
             (when (= (present:present-sw-flip (gs flip address) (gs flip width) (gs flip height)) 0)
               (ps3sw-show-guest rsx))))))
  nil)

(defun ps3-present-status ()
  "the presenter's part of the control mode's status line"
  (say-on 0 " sw flips " (udec *ps3sw-flips*) " from guest memory " (udec *ps3sw-shown-guest*)))

(defun present:present-pair-summary ()
  "the pair's counts, when the presenter closes"
  (host-write-string "present: RSX on the CPU: flips ") (host-write-udec *ps3sw-flips*)
  (host-write-string ", shown from guest memory ") (host-write-udec *ps3sw-shown-guest*)
  (host-newline))

(defun ps3-present-forget-uploads ()
  "a state was loaded: the rasterizer keeps no copy of guest memory"
  nil)

(defun ps3-trace-until (frames)
  "the control mode's trace N: no draws are traced on the CPU yet"
  (declare (type u64 frames) (ignore frames))
  nil)
