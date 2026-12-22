;;;; grvspv.lisp - grvspvk.lisp's graphs through the SPIR-V back end (src/isel/grvspv.lisp), with grvrun.lisp's reference for gpurun.c.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each graph's reference is grvref.lisp's (loaded first); then the graph is made again and compiled. A line
;;;; a graph: the module's words and their FNV-1a hash, whether it has float forms and how many nodes an
;;;; approximate form wrote (the unsafe float model's), or why it was refused. When *GRVSPV-DIR* is bound
;;;; (tests/isel/grvspv.cmake) each module and its case are written there for spirv-val and gpurun.c:
;;;; NAME.spv, .in, .want, .u0 (the parameter words), .u1, .sub (*GST-SUBW*: compared
;;;; only on a device that keeps subnormals) and a line of cases.

(in-package :isel)

(defun gst-hash (n)
  (let ((h #x811C9DC5))
    (dotimes (i n h)
      (setq h (wrap 32 (* (logxor h (aref *gs-words* i)) #x01000193))))))

(defun gst-write-words (path arr n)
  (with-open-file (s path :direction :output :element-type '(unsigned-byte 8) :if-exists :supersede)
    (dotimes (i n)
      (let ((w (aref arr i)))
        (write-byte (ldb (byte 8 0) w) s) (write-byte (ldb (byte 8 8) w) s)
        (write-byte (ldb (byte 8 16) w) s) (write-byte (ldb (byte 8 24) w) s)))))

(defun gst-write-case (name n)
  "the case's files in *GRVSPV-DIR* and its line in *GST-CASES*"
  (let ((dir (symbol-value '*grvspv-dir*)) (u1 (make-array 4 :element-type 'u32 :initial-element 0)))
    (gst-write-words (format nil "~A/~A.spv" dir name) *gs-words* n)
    (gst-write-words (format nil "~A/~A.in" dir name) *gst-in* +gst-words+)
    (gst-write-words (format nil "~A/~A.want" dir name) *gst-want* +gst-words+)
    (gst-write-words (format nil "~A/~A.u0" dir name) *gst-params* 16)
    (gst-write-words (format nil "~A/~A.u1" dir name) u1 4)
    (when (> (gst-subs) 0) (gst-write-words (format nil "~A/~A.sub" dir name) *gst-subw* (* +gst-n+ 64)))
    ;; COMPARE-MASK in hexadecimal (gpurun.c's %x), ABS -1: bit for bit
    (setq *gst-cases* (concatenate 'string *gst-cases* (format nil "~A ~D ~X -1 0~%" name +gst-n+ *gst-mask*)))
    nil))

(defun gst-case (name k floats)
  (gst-fill floats)
  (multiple-value-bind (why apart) (gst-reference k floats *grvspv-expanded* +grvspv-expand-slot+)
    (when (/= why 0) (format t "~A: grvrun refused it, why ~D~%" name why) (return-from gst-case nil))
    (when (/= apart 0) (format t "~A: its expansions and grvrun's meanings are ~D words apart~%" name apart)))
  (gst-graph k)
  (let ((n (grvspv-compile)))
    (if (= n 0)
        (format t "~A: refused, why ~D (kind ~A)~%" name *grvspv-why*
                (if (< 0 *grvspv-why-kind* (+ (length (grv-kind-list)) 1))
                    (first (nth (- *grvspv-why-kind* 1) (grv-kind-list)))
                    *grvspv-why-kind*))
        (progn
          (format t "~A: ~D words, hash ~8,'0X, float ~D, approximate nodes ~D, result words ~D, ~D of them reached by an f32 subnormal~%"
                  name n (gst-hash n) *gs-float* *gs-approx* (* 4 (logcount *gst-mask*)) (gst-subs))
          (when (boundp '*grvspv-dir*) (gst-write-case name n))))))

(defparameter *gst-cases* "" "gpurun.c's lines of cases")

(gst-case "int" 0 0)
(gst-case "gamma" 1 0)
(gst-case "theta" 2 0)
(gst-case "mem" 3 0)
(gst-case "atomic" 4 0)
(gst-case "float" 5 1)
(when (boundp '*grvspv-dir*)
  (with-open-file (s (format nil "~A/cases" (symbol-value '*grvspv-dir*)) :direction :output :if-exists :supersede)
    (write-string *gst-cases* s)))
