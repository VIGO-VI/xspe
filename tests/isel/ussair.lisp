;;;; ussair.lisp - USSE programs as AIR libraries, evaluated (isel_ussair) and lowered to C (lower_ussair): the same bytes.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; usseprog.lisp's programs (loaded first) through src/isel/ussegrv.lisp and grvair.lisp: the harness's, a vertex
;;;; stage and one that writes the point size, and fragment stages: plain, one that blends with the colour in place
;;;; (GXP flag 7: Metal's [[color(0)]]), one that samples a texture and one that discards. Prints each library's
;;;; bytes, why it failed (0: it did not), its bounded functions, what the stage asks for, and an FNV-1a hash.
;;;; ussairval.lisp gives the libraries to tests/isa/air/val.cmake.

(in-package :isel)

(defparameter *air-vpoint* (low-array (low-gxp 0 :vo1 #x900)))
(defparameter *air-fblend*
  (low-array (low-gxp 1 :flags #x80
                        :code (list (low-nmad 'v32nmad-mul :dest-bank 2 :dest-n 0 :src2-bank 1 :src2-n 0)))))
(defparameter *air-ftex* (low-array (low-gxp 1 :input '(#x00C0F000 0 #xF0 #x30))))
(defparameter *air-fkill*
  (low-array (low-gxp 1 :flags 8
                        :code (list (low-asm 'vtst :alu-sel 0 :alu-op 14 :prec 1 :src1-bank 2 :src1-n 0 :src2-ext 1
                                             :src2-bank 1 :src2-n 0 :chan 0 :sign-test 1 :pdst-n 0)
                                    (low-asm 'kill :pred 3)
                                    (low-nmad 'v32nmad-mul :dest-bank 2 :dest-n 0 :src2-n 0)))))
(declaim (type (simple-array (unsigned-byte 32) (224)) *air-vpoint* *air-fblend* *air-ftex* *air-fkill*))

(defvar *air-iface* (make-shade-iface))
(declaim (type shade-iface *air-iface*))

(declaim (notinline air-save))
(defun air-save (name n) (declare (ignore name n)) nil)

(defun air-report (name n)
  (declare (type u32 n))
  (let ((h #xCBF29CE484222325) (bytes (isa.air:air-shader-mtlb-bytes *ga-sh*)) (f *air-iface*))
    (declare (type (unsigned-byte 64) h) (type shade-iface f))
    (dotimes (i n) (setq h (wrap 64 (* (logxor h (aref bytes i)) #x100000001B3))))
    (host-write-string name)
    (host-write-string " bytes ") (host-write-dec n)
    (host-write-string " why ") (host-write-dec *ug-why*)
    (host-write-string "/") (host-write-dec *grvair-why*)
    (host-write-string " bounded ") (host-write-dec *ga-approx*)
    (host-write-string " in ") (host-write-hex (sif-in-used f) 8)
    (host-write-string " out ") (host-write-hex (sif-out-used f) 8)
    (host-write-string " samplers ") (host-write-hex (sif-sampler-used f) 8)
    (host-write-string " kills ") (host-write-dec (sif-kills f))
    (host-write-string " colour ") (host-write-dec (sif-reads-color f))
    (host-write-string " hash ") (host-write-hex h 16)
    (host-newline)
    (air-save name n))
  nil)

(defun air-stage (name stage local-read)
  "the GXP program at #x20000 as STAGE, the colour in place readable (LOCAL-READ 1) or not"
  (declare (type u32 stage local-read))
  ;; texture 0 is SCE_GXM_TEXTURE_FORMAT_U8U8U8U8, four components
  (setf (usk-local-read *low-key*) local-read (aref (usk-tex-format *low-key*) 0) #x0C000000)
  (setq *grvair-why* 0 *ga-approx* 0)
  (air-report name (if (= (ussegrv-translate-graph *air-iface* #x20000 stage *low-key*) 1)
                       (grvair-compile-iface *air-iface*)
                       0)))

(defmacro air-load (words)
  `(dotimes (i 224) (mem-write 32 (+ #x20000 (* 4 i)) (aref ,words i) :le)))

(define-entry main "main" ()
  (dotimes (i 26) (mem-write 32 (+ #x10000 (* 4 i)) (aref *low-harness* i) :le))
  (air-report "harness" (if (= (ussegrv-code-graph *air-iface* #x10000 13 0) 1) (grvair-compile-harness) 0))
  (let ((vs (gfx-code shade-stage vertex)) (fs (gfx-code shade-stage fragment)))
    (declare (type u32 vs fs))
    (air-load *low-vgxp*) (air-stage "vertex" vs 1)
    (air-load *air-vpoint*) (air-stage "point" vs 1)
    (air-load *low-fgxp*) (air-stage "fragment" fs 1)
    (air-load *air-fblend*) (air-stage "blend" fs 1)
    (air-stage "blend-refused" fs 0)
    (air-load *air-ftex*) (air-stage "texture" fs 1)
    (air-load *air-fkill*) (air-stage "kill" fs 1)))

#-ctil (main)
