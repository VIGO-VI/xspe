;;;; grvref.lisp - grvrun.lisp's reference run of grvspvk.lisp's graphs, for each back end's differential test.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The inputs of each invocation are random words (a float graph's: IEEE's special operands half the time), the
;;;; parameters fixed. The reference is grvrun.lisp's run of the graph on the runners' buffer (gpurun.c,
;;;; airgpurun.m: eight lanes a wave, eight waves a group). A float graph is run twice: its kinds' meanings (the
;;;; reference), then with the back end's expansions (GRV-EXPAND-GRAPH), which must give the same words.
;;;; *GST-SUBW* marks the result words an f32 subnormal reached, read or made by a float node of the graph as the
;;;; back end makes it: a device that flushes subnormals does not compare them.

(in-package :isel)

(defconstant +gst-words+ 32768 "the buffer: 256 words an invocation")

(declaim (type (simple-array u32 (32768)) *gst-mem* *gst-in*)
         (type (simple-array u32 (8192)) *gst-frame*)
         (type (simple-array u32 (4096)) *gst-banks*)
         (type (simple-array u32 (16)) *gst-params*)
         (type u32 *gst-rng*))
(defvar *gst-mem* (make-array 32768 :element-type 'u32 :initial-element 0))
(defvar *gst-in* (make-array 32768 :element-type 'u32 :initial-element 0))
(defvar *gst-frame* (make-array 8192 :element-type 'u32 :initial-element 0))
(defvar *gst-banks* (make-array 4096 :element-type 'u32 :initial-element 0))
(defvar *gst-params* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *gst-rng* #x2545F491)

(defun grvrun-load (binding addr)
  (declare (type u32 binding addr) (ignorable binding))
  (aref *gst-mem* (logand (ash addr -2) (- +gst-words+ 1))))

(defun grvrun-store (binding addr val)
  (declare (type u32 binding addr val) (ignorable binding))
  (setf (aref *gst-mem* (logand (ash addr -2) (- +gst-words+ 1))) val)
  nil)

(defun grvrun-atomic (op binding addr val)
  (declare (type u32 op binding addr val) (ignorable binding))
  (let* ((i (logand (ash addr -2) (- +gst-words+ 1))) (old (aref *gst-mem* i)))
    (declare (type u32 i old))
    (setf (aref *gst-mem* i) (cond ((= op 0) (wrap 32 (+ old val))) ((= op 1) (logand old val)) (t (logior old val))))
    old))

(defun gst-rand ()
  (let ((x *gst-rng*))
    (declare (type u32 x))
    (setq x (logxor x (wrap 32 (ash x 13))))
    (setq x (logxor x (ash x -17)))
    (setq x (logxor x (wrap 32 (ash x 5))))
    (setq *gst-rng* x)))

(defparameter *gst-specials*
  (make-array 24 :element-type 'u32
                 :initial-contents '(#x00000000 #x80000000 #x3F800000 #xBF800000 #x3FC00000 #x40400000 #x501502F9
                                     #xC0200000 #x7F800000 #xFF800000 #x7FC00000 #x7FC12345 #x7F800001 #xFFC00000
                                     #x00800000 #x00000001 #x007FFFFF #x80400000 #x7F7FFFFF #x3DCCCCCD #x0DA24260
                                     #x3F000000 #x4B000001 #xCF000000))
  "f32 operands IEEE singles out: zeros, ones, halves, large and small, infinities, NaNs (quiet, with a payload,
   signaling, negative), the smallest normal, subnormals, the largest finite, 0.1, 1e-30, 2^23 + 1, -2^31")

(defun gst-float-word ()
  "a special operand half the time, else random bits"
  (let ((r (gst-rand)))
    (declare (type u32 r))
    (if (= (logand r 1) 0) (aref *gst-specials* (mod (ash r -1) 24)) (gst-rand))))

(defun gst-fill (floats)
  "inputs: words 0 .. 7 of each invocation random (FLOATS 1: f32 operands), the rest 0; parameters"
  (setq *gst-rng* #x2545F491)
  (dotimes (i +gst-words+) (setf (aref *gst-mem* i) 0))
  (dotimes (w +gst-n+)
    (dotimes (i 8)
      (setf (aref *gst-mem* (+ (* w 256) i)) (if (= floats 1) (gst-float-word) (gst-rand)))))
  (dotimes (k 16) (setf (aref *gst-params* k) (+ (* k #x01010101) 7)))
  (dotimes (i +gst-words+) (setf (aref *gst-in* i) (aref *gst-mem* i)))
  nil)

;;; ---- the reference, the module, the case

(defvar *gst-want* (make-array 32768 :element-type 'u32 :initial-element 0) "grvrun.lisp's buffer")
(defvar *gst-subw* (make-array 8192 :element-type 'u32 :initial-element 0)
  "gpurun.c's .sub: bit c of word 64 w + 32 + k, result component c of slot 32 + k of invocation w, which an f32
   subnormal reached")
(defvar *gst-taint* (make-array 524288 :element-type '(unsigned-byte 8) :initial-element 0)
  "1: node x's value in lane l (x * 8 + l) depends on an f32 subnormal read or made by a float node")
(declaim (type (simple-array u32 (32768)) *gst-want*) (type (simple-array u32 (8192)) *gst-subw*)
         (type (simple-array (unsigned-byte 8) (524288)) *gst-taint*))

(defun gst-subnormal-p (bits)
  (declare (type u32 bits))
  (and (= (logand bits #x7F800000) 0) (/= (logand bits #x7FFFFF) 0)))

(defun gst-f32-operands-p (k)
  "kind K reads its operands as f32s (not an integer's conversion, not a binary16's)"
  (let ((body (grv-kind-prop (first (nth (- k 1) (grv-kind-list))) :body)))
    (not (and (consp body) (or (eq (car body) 'int-to-f) (and (eq (car body) 'fcvt) (eq (third body) :f16)))))))

(defun gst-taint-wave ()
  "the wave's lanes' taints, node by node (the graph has no regions: its nodes in order), and the result words a
   store of a tainted value writes (*GST-SUBW*)"
  (dotimes (x *grv-n*)
    (when (grv-live-p x)
      (let* ((k (aref *grv-kind* x)) (fl (= (aref *grv-kind-float* k) 1)) (f32ops (and fl (gst-f32-operands-p k))))
        (dotimes (l 8)
          (let ((tt 0))
            (dotimes (j (aref *grv-nargs* x))
              (let ((o (grv-arg-of x j)))
                (when (= (aref *gst-taint* (+ (* o 8) l)) 1) (setq tt 1))
                (when (and f32ops (= (aref *grv-type* o) +grv-u32+) (gst-subnormal-p (wrap 32 (aref *gr-val* (+ (* o 8) l)))))
                  (setq tt 1))))
            (when (and fl (= (aref *grv-type* x) +grv-u32+) (gst-subnormal-p (wrap 32 (aref *gr-val* (+ (* x 8) l)))))
              (setq tt 1))
            (when (= k (grv-kind "load")) (setq tt 0))
            (setf (aref *gst-taint* (+ (* x 8) l)) tt)
            (when (and (= k (grv-kind "store")) (= tt 1)
                       (= (aref *gst-taint* (+ (* (grv-arg-of x 2) 8) l)) 1))
              (let* ((wi (logand (ash (wrap 32 (aref *gr-val* (+ (* (grv-arg-of x 1) 8) l))) -2) (- +gst-words+ 1)))
                     (w (ash wi -8)) (in (logand wi 255)))
                (when (>= in 128)
                  (setf (aref *gst-subw* (+ (* w 64) (ash in -2)))
                        (logior (aref *gst-subw* (+ (* w 64) (ash in -2))) (ash 1 (logand in 3))))))))))))
  nil)

(defun gst-run (mark)
  "the current graph run by grvrun.lisp on *GST-MEM*, MARK 1: each wave's taints -> 0, or its why"
  (grvrun-prepare)
  (dotimes (k 16) (setf (aref *gst-frame* (+ +gf-param+ k)) (aref *gst-params* k)))
  (let ((why 0))
    (dotimes (gx (/ +gst-n+ 64))
      (dotimes (wave 8)
        (setf (aref *gst-frame* +gf-ctl+) 255)
        (let ((r (grvrun-wave *gst-frame* *gst-banks* gx 0 0 (* wave 8))))
          (when (/= r 0) (setq why r)))
        (when (= mark 1) (gst-taint-wave))))
    why))

(defun gst-reference (k floats expanded slot)
  "graph K, run by grvrun.lisp on the buffer (*GST-WANT*); with FLOATS 1 it is run again as a back end makes it
   (GRV-EXPAND-GRAPH by the back end's table EXPANDED and its SLOT), each result word that met an f32 subnormal marked, and
   the two buffers compared -> (values why words-apart)"
  (dotimes (i 8192) (setf (aref *gst-subw* i) 0))
  (gst-graph k)
  (let ((why (gst-run 0)) (apart 0))
    (dotimes (i +gst-words+) (setf (aref *gst-want* i) (aref *gst-mem* i)))
    (when (and (= why 0) (= floats 1))
      (dotimes (i +gst-words+) (setf (aref *gst-mem* i) (aref *gst-in* i)))
      (gst-graph k)
      (grv-expand-graph expanded slot)
      (setq why (gst-run 1))
      (dotimes (i +gst-words+) (when (/= (aref *gst-mem* i) (aref *gst-want* i)) (setq apart (+ apart 1))))
      (dotimes (i +gst-words+) (setf (aref *gst-mem* i) (aref *gst-want* i))))
    (values why apart)))

(defun gst-subs ()
  "the result words *GST-SUBW* marks, of the slots the graph writes"
  (let ((n 0))
    (dotimes (i 8192 n)
      (when (logbitp (- (logand i 63) 32) *gst-mask*)
        (setq n (+ n (logcount (aref *gst-subw* i))))))))
