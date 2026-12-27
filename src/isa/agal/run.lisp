;;;; run.lisp - runs of a checked AGAL program: one vertex, or four pixels that stand together.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The four pixels of a quad (0 and 1 the upper two, 2 and 3 the lower two) take each token together,
;;;; since a derivative is the difference of its source between them.

(in-package :isa.agal)

(defmacro def-lanes (n)
  `(progn
     ,@(loop for i below n
             for v = (intern (format nil "*AGAL-SH~D*" i) :isa.agal)
             append `((declaim (type shade ,v)) (defparameter ,v (make-shade))))
     (defmacro agal-lane (i)
       "the machine of pixel I, a constant"
       (nth i ',(loop for i below n collect (intern (format nil "*AGAL-SH~D*" i) :isa.agal))))))
(def-lanes 4)

(declaim (type (simple-array (unsigned-byte 32) (16)) *agal-quad*) (type u32 *agal-at*))
(defparameter *agal-quad* (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0)) ; source 1 of each pixel
(defparameter *agal-at* 4)              ; the pixel whose token runs, or 4 for a run of one

(defun shade-derivative (sh v axis)
  (declare (type shade sh) (type vec4 v) (type u1 axis) (ignore sh v))
  (when (> *agal-at* 3) (return-from shade-derivative 0))
  (let* ((from (if (= axis 0) (logand *agal-at* 2) (logand *agal-at* 1))) (to (+ from (if (= axis 0) 1 2))))
    (declare (type u32 from to))
    (macrolet ((part (i) `(fsub :f32 :rne (aref *agal-quad* (+ (* 4 to) ,i)) (aref *agal-quad* (+ (* 4 from) ,i)))))
      (vec4-bits (part 0) (part 1) (part 2) (part 3)))))

(defun agal-insn (ea)
  "the 192 bits of the token at EA"
  (declare (type u32 ea))
  (logior (the (unsigned-byte 192) (ash (the (unsigned-byte 192) (agal-word ea 5)) 160))
          (the (unsigned-byte 192) (ash (the (unsigned-byte 192) (agal-word ea 4)) 128))
          (the (unsigned-byte 192) (ash (the (unsigned-byte 192) (agal-word ea 3)) 96))
          (the (unsigned-byte 192) (ash (the (unsigned-byte 192) (agal-word ea 2)) 64))
          (the (unsigned-byte 192) (ash (the (unsigned-byte 192) (agal-word ea 1)) 32))
          (the (unsigned-byte 192) (agal-word ea 0))))

(defun agal-step (sh insn)
  "one token on SH. In a block that does not run, only the tokens that open and close blocks count"
  (declare (type shade sh) (type (unsigned-byte 192) insn))
  (let ((op (ldb (byte 32 0) insn)))
    (declare (type u32 op))
    (cond ((= (sh-ifs sh) 0) (agal-execute sh insn))
          ((<= #x1C op #x1F) (setf (sh-ifs sh) (+ (sh-ifs sh) 1)))
          ((= op #x20) (when (= (sh-ifs sh) 1) (setf (sh-ifs sh) 0)))
          ((= op #x21) (setf (sh-ifs sh) (- (sh-ifs sh) 1)))))
  nil)

(defun agal-run (sh ea len)
  "run the program of LEN bytes at EA on SH, whose inputs and constants are set"
  (declare (type shade sh) (type u32 ea len))
  (setq *agal-at* 4)
  (dotimes (i (floor (- len +agal-head+) +agal-token+))
    (agal-step sh (agal-insn (+ ea +agal-head+ (* i +agal-token+))))
    (when (= (sh-killed sh) 1) (return)))
  nil)

(defun agal-quad-source (sh lane insn)
  (declare (type shade sh) (type u32 lane) (type (unsigned-byte 192) insn))
  (let ((v (agal-src sh (ldb (byte 64 64) insn) 0)))
    (declare (type vec4 v))
    (dotimes (i 4) (setf (aref *agal-quad* (+ (* 4 lane) i)) (vec4-ref v i))))
  nil)

(defmacro each-lane (form)
  "FORM for each of the four machines, bound to SH; LANE is its number"
  `(progn ,@(loop for i below 4 collect `(let ((sh (agal-lane ,i)))
                                           (declare (type shade sh))
                                           ,(subst i 'lane form)))))

(defun agal-run-quad (ea len)
  "run the program of LEN bytes at EA on the four machines"
  (declare (type u32 ea len))
  (dotimes (i (floor (- len +agal-head+) +agal-token+))
    (let* ((insn (agal-insn (+ ea +agal-head+ (* i +agal-token+)))) (op (ldb (byte 32 0) insn)))
      (declare (type (unsigned-byte 192) insn) (type u32 op))
      (when (or (= op #x1A) (= op #x1B) (= op #x28)) (each-lane (agal-quad-source sh lane insn)))
      (each-lane (progn (setq *agal-at* lane) (agal-step sh insn)))))
  (setq *agal-at* 4)
  nil)
