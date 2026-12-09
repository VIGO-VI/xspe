;;;; detilegrv.lisp - the detile shader as grv: DEFINE-DETILE where SX's sink is grv (sxgrv.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The same body as on the Vulkan host (detilebody.lisp, from the lane itself), built as grv nodes. The
;;;; block is detile.lisp's (its header): its words are the parameter block, binding 1 (sxgrv.lisp), word 0
;;;; of the dispatch's constants its byte offset. Source and output are words of the same block, so a load
;;;; and the store share binding 1's states.
;;;;
;;;;   (define-detile name lane n)   NAME-BODY, the shader's graph (SXG-BEGIN before it, SXG-END after); the
;;;;                                 dispatch is the GPU host's (the i915 back end: grvi915-compile, then
;;;;                                 i915-cs-run over the output's words, 16 a thread group)

(in-package :present)

(defun detile-div (a b)
  "A / B (nodes of values that are not negative)"
  (declare (type u32 a b))
  (sxg-node "sdiv" a b))

(defun detile-rem (a b)
  (declare (type u32 a b))
  (sxg-node "srem" a b))

(defun detile-store (index value)
  "word INDEX (a node) of the block := VALUE"
  (declare (type u32 index value))
  (sxg-store 1 (sxg-node "add" (sxg-node "param" :imm 0) (sxg-node "shl" index (sxg-const 2))) value))

(defmacro define-detile (name lane n)
  (let ((body (intern (format nil "~A-BODY" (symbol-name name)) (symbol-package name)))
        (es (loop for k below n collect (intern (format nil "E~D" k) :present))))
    (detile-body-defun body lane es)))
