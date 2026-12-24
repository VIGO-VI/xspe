;;;; grvair.lisp - grvspvk.lisp's graphs through the AIR back end (src/isel/grvair.lisp), with grvref.lisp's reference.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A line a graph: the library's bytes and their FNV-1a hash, whether it has float forms, how many nodes AIR's
;;;; bounded functions wrote, and the result words. Under airgpu.cmake (fileout.lisp is loaded) each library and its
;;;; case are printed for airgpurun.m, compared bit for bit: .skip is the words an f32 subnormal reached, which
;;;; Metal flushes. The float graph also runs on every ordered pair of IEEE's 24 special operands (pairs0 to pairs4).

(in-package :isel)

(defvar *gat-cases* "" "airgpurun.m's lines of cases")

(defun gat-hash (bytes n)
  (let ((h #x811C9DC5))
    (dotimes (i n h) (setq h (wrap 32 (* (logxor h (aref bytes i)) #x01000193))))))

(defun gat-fill-pairs (part)
  "the PARTth 128 of the 576 ordered pairs of *GST-SPECIALS* as operands a and b, the first as c"
  (gst-fill 1)
  (dotimes (w +gst-n+)
    (let ((pair (mod (+ (* part +gst-n+) w) 576)))
      (flet ((in (i v) (setf (aref *gst-mem* (+ (* w 256) i)) v (aref *gst-in* (+ (* w 256) i)) v)))
        (in 0 (aref *gst-specials* (floor pair 24)))
        (in 1 (aref *gst-specials* (mod pair 24)))
        (in 2 (aref *gst-specials* (mod (+ pair part) 24)))))))

(defun gat-case (name k floats &optional part)
  "graph K on random words, or on the PARTth pairs of special operands"
  (if part (gat-fill-pairs part) (gst-fill floats))
  (multiple-value-bind (why apart) (gst-reference k floats *grvair-expanded* +grvair-expand-slot+)
    (when (/= why 0) (error "~A: grvrun refused it, why ~D" name why))
    (when (/= apart 0) (format t "~A: its expansions and grvrun's meanings are ~D words apart~%" name apart)))
  (gst-graph k)
  (let ((n (grvair-compile)) (bytes (isa.air:air-shader-mtlb-bytes *ga-sh*)))
    (if (= n 0)
        (format t "~A: refused, why ~D (~A)~%" name *grvair-why*
                (if (and (> *grvair-why-kind* 0) (<= *grvair-why-kind* (length (grv-kind-list))))
                    (first (nth (- *grvair-why-kind* 1) (grv-kind-list)))
                    *grvair-why-kind*))
        (format t "~A: ~D bytes, hash ~8,'0X, float ~D, approximate nodes ~D, result words ~D, ~D of them reached by an f32 subnormal~%"
                name n (gat-hash bytes n) *ga-float* *ga-approx* (* 4 (logcount *gst-mask*)) (gst-subs)))
    (when (and (> n 0) (fboundp 'file-out-bytes))
      (flet ((out (ext words end) (file-out-words (format nil "~A.~A" name ext) words end)))
        (file-out-bytes (format nil "~A.metallib" name) bytes n)
        (out "in" *gst-in* +gst-words+)
        (out "want" *gst-want* +gst-words+)
        (out "u0" *gst-params* 16)
        (when (> (gst-subs) 0) (out "skip" *gst-subw* (* +gst-n+ 64))))
      (setq *gat-cases* (format nil "~A~A ~D ~X -1 0~%" *gat-cases* name +gst-n+ *gst-mask*)))))

(gat-case "int" 0 0)
(gat-case "gamma" 1 0)
(gat-case "theta" 2 0)
(gat-case "mem" 3 0)
(gat-case "atomic" 4 0)
(gat-case "float" 5 1)
(dotimes (part 5) (gat-case (format nil "pairs~D" part) 5 1 part))
(when (fboundp 'file-out-text) (file-out-text "cases" *gat-cases*))
