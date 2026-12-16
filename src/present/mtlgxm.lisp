;;;; mtlgxm.lisp - the pair GXM -> Metal: the Vita's draws through the presenter, from AIR.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The command side of #184 for the Vita, as pm4mtl.lisp is for the PS4. The SceGxm command
;;;; stream (src/isa/gxm) derives the abstract state at each draw; each stage's GXP program is read
;;;; by the ISA (GXP-PARSE), translated to an AIR module by USSEAIR-PROGRAM, made into a function by
;;;; the presenter, and the draw is the presenter's own.
;;;;
;;;; This slice keeps the whole of the GXP header's state out of the translation except the things
;;;; a stage needs: the code's address and count, a fragment's output register and, when its flags
;;;; say it reads its pixel's colour (bit 7), the colour target 0 input. Uniforms (the constant
;;;; bank), textures, the depth and blend state and a GXP's literal table are refused or not read,
;;;; so a draw that needs them is not this slice's.

(defpackage :gxmmtl
  (:use :cl :core :isa.gxm :isa.usse :present)
  ;; the half of the pair that no host owns (gxmpair.lisp): the counts, the skip and the entries
  (:import-from :gxmpair #:vita-skip #:*vita-draws* #:*vita-skips* #:*vita-why* #:*vita-made*)
  (:export #:gxmmtl-draw))

(in-package :gxmmtl)

(defparameter *gxmmtl-vsh* (isa.air:make-air-shader) "the vertex stage's module under construction")
(defparameter *gxmmtl-fsh* (isa.air:make-air-shader) "the fragment stage's module under construction")
(defvar *gxmmtl-reads-color* 0 "1 when the bound fragment stage reads its pixel's colour")
(defvar *gxmmtl-data* 0 "1 when a bound stage reads the VLDST data buffer")

(defun gxmmtl-module (p addr vertex)
  "the module of the stage (1 vertex, 0 fragment) whose GXP header is at ADDR -> its handle, or 0
   when the header is not a GXP program, the translator refused it, or the module did not build"
  (declare (type present p) (type u32 addr vertex))
  ;; the header's fields, read here rather than through GXP-PARSE: that fills a struct the emitted
  ;; kit does not construct, and a pair runs in the kit (the offsets are gxp.lisp's)
  (let ((code 0) (count 0) (out 0) (fn 0) (len 0) (vary 0) (flags 0) (otype 0) (color 0))
    (declare (type u32 addr code count out len vary flags) (type u64 fn) (type u8 otype color))
    (when (= addr 0) (return-from gxmmtl-module 0))
    (when (/= (mem-read 32 addr :le) #x00505847) (return-from gxmmtl-module 0))
    (setq code (wrap 32 (+ addr 64 (mem-read 32 (wrap 32 (+ addr 64)) :le)))
          count (mem-read 32 (wrap 32 (+ addr 60)) :le)
          flags (mem-read 32 (wrap 32 (+ addr 20)) :le))
    (when (= vertex 0)
      (setq vary (wrap 32 (+ addr 44 (mem-read 32 (wrap 32 (+ addr 44)) :le)))
            out (mem-read 8 (wrap 32 (+ vary 8)) :le)
            otype (mem-read 8 (wrap 32 (+ vary 10)) :le)
            color (ldb (byte 1 7) flags)
            *gxmmtl-reads-color* 0)
      ;; a fragment that reads its pixel's colour needs the host's programmable blending and the
      ;; F32 output type this slice's words are (the SPIR-V pair's fragment colour input)
      (when (and (= color 1)
                 (or (= (if (isa.mtl:mtl-programmable-blending-p) 1 0) 0)
                     (/= (gxp-param-store-type otype) +t-f32+)))
        (return-from gxmmtl-module 0)))
    (let* ((sh (if (= vertex 1) *gxmmtl-vsh* *gxmmtl-fsh*))
           (iface (isa.air::ash-iface sh))
           (stage (if (= vertex 1) (gfx-code shade-stage vertex) (gfx-code shade-stage fragment)))
           (slot (if (= vertex 1) (gfx-code shade-slot position) (gfx-code shade-slot color))))
      (declare (type isa.air:air-shader sh) (type shade-iface iface) (type u32 stage slot))
      (shade-iface-reset iface stage)
      (setf (sif-reads-color iface) color)
      (shade-iface-output iface 0 slot 0)
      (setf (sif-out-used iface) 1)
      (if (= vertex 1)
          (isa.air::ais-begin-vertex sh iface)
          (isa.air::ais-begin-fragment sh iface))
      (setq len (isel:usseair-program sh code count (if (= vertex 1) 0 1) out))
      (when (= len 0) (return-from gxmmtl-module 0))
      (dotimes (i (isa.air::ash-param-n sh))
        (when (and (= (aref (isa.air::ash-param-kind sh) i) isa.air::+ap-buf-dev-rw+)
                   (= (aref (isa.air::ash-param-slot sh) i) isa.air::+air-data-buffer-slot+))
          (setq *gxmmtl-data* 1)))
      (setq fn (present-mtl-program *present-arena* (pr-device p) stage sh))
      (unless (= fn 0)
        (setq *vita-made* (+ *vita-made* 1))
        (when (= vertex 0) (setq *gxmmtl-reads-color* color)))
      fn)))

(defun gxmmtl-draw (p gfx vaddr faddr count)
  "one draw of the derived state GFX: COUNT vertices, the stages' GXP headers at VADDR and FADDR,
   through the presenter's Metal path -> 1, or 0 when it is counted and skipped"
  (declare (type present p) (type gfx gfx) (type u32 vaddr faddr count))
  (let ((topology 0) (databuf 0))
    (declare (type u8 topology) (type u64 databuf))
    (setq topology (gfx-ref gfx primitive topology) *gxmmtl-data* 0)
    (when (or (= count 0) (= topology #xFF))
      (return-from gxmmtl-draw (vita-skip p 2)))
    (let ((vs (gxmmtl-module p vaddr 1)) (fs (gxmmtl-module p faddr 0)))
      (declare (type u64 vs fs))
      (when (or (= vs 0) (= fs 0))
        (return-from gxmmtl-draw (vita-skip p 1)))
      (when (= *gxmmtl-data* 1)
        (setq databuf (present-guest-window-address))
        (when (= databuf 0)
          (return-from gxmmtl-draw (vita-skip p 2))))
      (let ((pg *present-gfx*))
        (present-copy-gfx pg gfx)
        (setf (gfx-ref pg program (gfx-code shade-stage vertex) identity) vs
              (gfx-ref pg program (gfx-code shade-stage fragment) identity) fs
              (gfx-ref pg primitive topology) topology
              (gfx-ref pg primitive restart) 0
              (gfx-ref pg multisample samples) 1
              (gfx-ref pg viewport count) 1
              (gfx-ref pg scissor count) 1
              (gfx-ref pg viewport 0 x) 0.0 (gfx-ref pg viewport 0 y) 0.0
              (gfx-ref pg viewport 0 width) (gfx-ref gfx viewport 0 width)
              (gfx-ref pg viewport 0 height) (gfx-ref gfx viewport 0 height)
              (gfx-ref pg viewport 0 min-depth) 0.0 (gfx-ref pg viewport 0 max-depth) 1.0
              (gfx-ref pg scissor 0 x) 0 (gfx-ref pg scissor 0 y) 0
              (gfx-ref pg scissor 0 width) (gfx-ref gfx scissor 0 width)
              (gfx-ref pg scissor 0 height) (gfx-ref gfx scissor 0 height))
        (setf (pr-want-read p) *gxmmtl-reads-color*
              (pr-data-buffer p) databuf)
        (let ((drawn (present-draw p pg count 1 0 0 0 0 0 0 (gfx-code index-type uint32) 0)))
          (setf (pr-want-read p) 0
                (pr-data-buffer p) 0)
          (when (= drawn 0)
            (return-from gxmmtl-draw (vita-skip p 4))))
        (setq *vita-draws* (+ *vita-draws* 1))
        1))))

;;; ---- the hooks GXMPAIR leaves to a host ------------------------------------------------------

(defun gxmpair:present-vita-draw (g)
  "the draw of G's derived state, through the presenter's Metal path"
  (declare (type sgx g))
  (let ((p *present*))
    (when (= (pr-open p) 0) (return-from gxmpair:present-vita-draw nil))
    (present-frame p)
    (gxmmtl-draw p (sgx-gfx g) (sgx-vertex-gxp g) (sgx-fragment-gxp g)
                 (gfx-ref (sgx-gfx g) draw count)))
  nil)

(defun gxmpair:present-vita-target-image (address)
  "the presenter's image of the colour surface at ADDRESS (one the GPU drew), 0 for none"
  (declare (type u64 address))
  (let ((p *present*))
    (when (= (pr-open p) 0) (return-from gxmpair:present-vita-target-image 0))
    (dotimes (i (pr-target-count p))
      (when (= (aref (pr-target-address p) i) address)
        (return-from gxmpair:present-vita-target-image (aref (pr-target-image p) i))))
    0))

(defun gxmpair:present-vita-pixel (x y)
  "the RGBA of the shown frame's pixel X, Y, as the display's hash reads it"
  (declare (type u32 x y))
  (host-mtlp-pixel x y))
