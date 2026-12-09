;;;; presentswgrv.lisp - the RSX's fragment programs as AVX2 code on the software rasterizer's quads (XSPE_GPU=sw on x86-64): rsxgrv.lisp's graphs through grvx64.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; presentsw.lisp's pair runs each fragment through FP-RUN. Here, where the build has the CPU back end
;;;; (src/isel/files.cmake: XSPE_GRVX64), a draw's fragment program is a grv graph (RSXGRV-FP-GRAPH), compiled
;;;; once per program (a hash of its slots and SET_SHADER_CONTROL: RSXGRV-FP-HASH) and run on eight lanes, two
;;;; 2x2 quads (swraster.lisp's SW-QUADS: helper lanes run, so the quads' derivatives and implicit levels of
;;;; detail are the hardware's). Its constants are the draw's (bank 1, RSXGRV-FP-CONSTANTS); a sample is
;;;; swshade.lisp's PRESENT-SW-SAMPLE on each lane, its implicit level of detail the quad's gradients
;;;; ([VKSPEC] "Scale Factor Operation", as SW-GRADIENT-LOD). A program the translator refuses, or the back end,
;;;; runs on FP-RUN as before: the interpreter stays the reference (*PS3SW-COMPILED* 0: always).

(in-package :sys.ps3.present)

(defstruct (psg-lanes (:conc-name psg-))
  (frame (make-array 8192 :element-type 'u32 :initial-element 0) :type (simple-array u32 (8192)))
  (st (make-array 16 :element-type 'single-float :initial-element 0.0) :type (simple-array single-float (16))))

(declaim (type (simple-array psg-lanes (32)) *psg-lanes*) (type (simple-array u32 (4096)) *psg-banks*)
         (type (simple-array u64 (1024)) *psg-hash*) (type (simple-array u32 (1024)) *psg-entry-of*)
         (type u32 *psg-n* *psg-entry* *ps3sw-compiled* *psg-compiled* *psg-refused* *psg-epoch*))
(defparameter *psg-lanes* (let ((v (make-array 32))) (dotimes (i 32 v) (setf (aref v i) (make-psg-lanes)))))
(defvar *psg-banks* (make-array 4096 :element-type 'u32 :initial-element 0))
(defvar *psg-hash* (make-array 1024 :element-type 'u64 :initial-element 0) "the programs met: their hashes")
(defvar *psg-entry-of* (make-array 1024 :element-type 'u32 :initial-element 0) "and their code, or +GRV-NONE+")
(defparameter *psg-n* 0)
(defparameter *psg-entry* #xFFFFFFFF "the draw's code, or +GRV-NONE+: FP-RUN")
(defparameter *ps3sw-compiled* 1 "1: a fragment program runs as AVX2 code where it can; 0: always on FP-RUN")
(defparameter *psg-compiled* 0 "programs compiled")
(defparameter *psg-refused* 0 "programs refused (the translator's or the back end's reason): FP-RUN")
(defparameter *psg-epoch* 0 "the code region's resets when the table was last good (HOST-CODE-EPOCH-GRV)")

(defun ps3sw-program-ready ()
  "the draw's fragment program as code: found by its hash or made; the draw's constants in bank 1"
  (setq *psg-entry* isel::+grv-none+)
  (when (or (= *ps3sw-compiled* 0) (= *ps3sw-fp* 0)) (return-from ps3sw-program-ready nil))
  ;; the recompiler's reset of the code region took every program's code with it: the table starts again
  (let ((e (isel::host-code-epoch-grv)))
    (declare (type u32 e))
    (unless (= e *psg-epoch*) (setq *psg-n* 0 *psg-epoch* e)))
  (let ((h (isel::rsxgrv-fp-hash *ps3sw-fp* *ps3sw-control*)) (i 0) (found isel::+grv-none+))
    (declare (type u64 h) (type u32 i found))
    (loop
      (when (>= i *psg-n*) (return))
      (when (= (aref *psg-hash* i) h) (setq found (aref *psg-entry-of* i)) (return))
      (setq i (+ i 1)))
    (when (>= i *psg-n*)
      (setq found (if (= (isel::rsxgrv-fp-graph *ps3sw-fp* *ps3sw-control*) 1) (isel::grvx64-compile) isel::+grv-none+))
      (if (= found isel::+grv-none+) (setq *psg-refused* (+ *psg-refused* 1)) (setq *psg-compiled* (+ *psg-compiled* 1)))
      ;; a full table starts again (the code region keeps the old code until the recompiler's next reset,
      ;; which drops the table too: above)
      (when (>= *psg-n* 1024) (setq *psg-n* 0))
      (setf (aref *psg-hash* *psg-n*) h (aref *psg-entry-of* *psg-n*) found)
      (setq *psg-n* (+ *psg-n* 1)))
    (setq *psg-entry* found)
    (unless (= found isel::+grv-none+)
      (isel::rsxgrv-fp-constants *ps3sw-fp* *psg-banks*)))
  nil)

(defun present::present-sw-quads-p ()
  (if (= *psg-entry* isel::+grv-none+) 0 1))

(defmacro psg-in (f attr l v) `(setf (aref ,f (+ (* 8 ,attr) ,l)) ,v))

(defun psg-attr (f l attr w lane varying)
  "lane L's input ATTR (four components) from worker W's quad lane LANE's varying VARYING"
  (declare (type (simple-array u32 (8192)) f) (type u32 l attr w lane varying))
  (dotimes (c 4)
    (setf (aref f (+ (* 8 (+ (* 4 attr) c)) l)) (f32-bits (present::sw-q-in w lane varying c))))
  nil)

(defun present::present-sw-quads (w run covered)
  "worker W's eight lanes through the draw's code: its inputs as PRESENT-SW-FRAGMENT gives FP-RUN's"
  (declare (type u32 w run covered))
  (let ((f (psg-frame (aref *psg-lanes* w))))
    (declare (type (simple-array u32 (8192)) f))
    (dotimes (i 512) (setf (aref f i) 0))
    (dotimes (l 8)
      (let ((back (if (= (present::sw-q-facing w l) 1) 0 1)))
        (declare (type u1 back))
        (dotimes (c 4) (psg-in f c l (f32-bits (present::sw-q-pos w l c))))
        (if (and (= *ps3sw-two-side* 1) (= back 1))
            (progn (psg-attr f l 1 w l 2) (psg-attr f l 2 w l 3))
            (progn (psg-attr f l 1 w l 0) (psg-attr f l 2 w l 1)))
        (psg-attr f l 3 w l 4)
        (dotimes (t8 8) (psg-attr f l (+ 4 t8) w l (+ 6 t8)))
        (psg-attr f l 12 w l 14)
        (psg-attr f l 13 w l 5)
        (dotimes (c 4) (psg-in f (+ 56 c) l (if (= back 1) #xBF800000 #x3F800000)))))
    (setf (aref f isel::+gf-ctl+) run (aref f (+ isel::+gf-ctl+ 1)) covered)
    (isel::grvx64-run *psg-entry* f *psg-banks*)
    (dotimes (l 8)
      (when (logbitp l covered)
        (dotimes (k 16)
          (setf (present::sw-q-out w l (ash k -2) (logand k 3)) (bits-f32 (aref f (+ isel::+gf-out+ (* 8 k) l)))))
        (setf (present::sw-q-depth w l) (bits-f32 (aref f (+ isel::+gf-out+ (* 8 16) l))))))
    (logior (aref f (+ isel::+gf-ctl+ 2)) (if (logtest *ps3sw-control* #x0E) 256 0))))

;; the sampler of the code's call outs: each lane of MASK through PRESENT-SW-SAMPLE; the implicit level of detail
;; from the lane's quad (the fine differences of the projected coordinates, as the code's DDX and DDY)

(defun isel::grvrun-sample (frame imm n mask)
  (declare (type (simple-array u32 (8192)) frame) (type u32 imm n mask))
  (let ((u (logand imm 255)) (kind (logand (ash imm -12) 15)) (flags (ash imm -16)) (sa isel::+gf-sarg+)
        (st (psg-st (aref *psg-lanes* (par-worker)))))
    (declare (type u32 u kind flags sa) (type (simple-array single-float (16)) st) (ignorable n))
    (dotimes (l 8)
      (let ((s (bits-f32 (aref frame (+ sa l)))) (tt (bits-f32 (aref frame (+ sa 8 l)))))
        (declare (type single-float s tt))
        (when (logtest flags +shade-sample-project+)
          (let ((q (bits-f32 (aref frame (+ sa 24 l)))))
            (declare (type single-float q))
            (unless (= q 0.0) (setq s (/ s q) tt (/ tt q)))))
        (setf (aref st (* 2 l)) s (aref st (+ (* 2 l) 1)) tt)))
    (dotimes (l 8)
      (when (logbitp l mask)
        (let* ((s (aref st (* 2 l))) (tt (aref st (+ (* 2 l) 1)))
               (x0 (logand l 6)) (x1 (logior l 1)) (y0 (logand l 5)) (y1 (logior l 2))
               (dx (vec4-bits (f32-bits (- (aref st (* 2 x1)) (aref st (* 2 x0))))
                              (f32-bits (- (aref st (+ (* 2 x1) 1)) (aref st (+ (* 2 x0) 1)))) 0 0))
               (dy (vec4-bits (f32-bits (- (aref st (* 2 y1)) (aref st (* 2 y0))))
                              (f32-bits (- (aref st (+ (* 2 y1) 1)) (aref st (+ (* 2 y0) 1)))) 0 0))
               (v (cond ((= kind (gfx-code shade-lod implicit))
                         (present::present-sw-sample u s tt (gfx-code shade-lod gradient) 0 dx dy))
                        ((= kind (gfx-code shade-lod bias))
                         (present::present-sw-sample u s tt (gfx-code shade-lod explicit)
                                                    (f32-bits (+ (present::sw-gradient-lod u dx dy) (bits-f32 (aref frame (+ sa 32 l)))))
                                                    dx dy))
                        ((= kind (gfx-code shade-lod explicit))
                         (present::present-sw-sample u s tt kind (aref frame (+ sa 32 l)) dx dy))
                        (t (present::present-sw-sample
                            u s tt kind 0
                            (vec4-bits (aref frame (+ sa 32 l)) (aref frame (+ sa 40 l)) (aref frame (+ sa 48 l)) 0)
                            (vec4-bits (aref frame (+ sa 56 l)) (aref frame (+ sa 64 l)) (aref frame (+ sa 72 l)) 0))))))
          (declare (type single-float s tt) (type u32 x0 x1 y0 y1) (type vec4 dx dy v))
          (dotimes (c 4) (setf (aref frame (+ isel::+gf-sres+ (* 8 c) l)) (vec4-ref v c)))))))
  nil)
