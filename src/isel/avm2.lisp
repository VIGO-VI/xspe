;;;; avm2.lisp - AVM2 as an isel host: 64-bit stack tiles from DEFAVM2 semantics.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The host layer of src/isa/avm2 (docs/isa.md, "As a host"). Delegates
;;;; stack-machine normalization, tile extraction, and host table construction
;;;; to the shared stack host module (src/isel/host-stack.lisp).

(in-package :isel)

(define-stack-host avm2
  :package :isa.avm2
  :sp "SP"
  :tag "TAG"
  :coercions (("AVM2-TO-F64" . core::dyn-to-f64)
              ("AVM2-TO-I32" . core::dyn-to-i32)
              ("AVM2-TO-U32" . core::dyn-to-u32)
              ("AVM2-TO-BOOL" . core::dyn-to-bool)
              ("AVM2-OBJ-TAG" . core::dyn-obj-tag)
              ("AVM2-ANY-OBJ" . core::dyn-any-obj))
  :bases (("LP" . "L"))
  :default-width 64)
