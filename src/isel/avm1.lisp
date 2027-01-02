;;;; avm1.lisp - AVM1 as an isel host: 64-bit stack tiles from DEFAVM1 semantics.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The host layer of src/isa/avm1 (docs/isa.md, "As a host"). Delegates
;;;; stack-machine normalization, tile extraction, and host table construction
;;;; to the shared stack host module (src/isel/host-stack.lisp).

(in-package :isel)

(define-stack-host avm1
  :package :isa.avm1
  :sp "SP"
  :tag "TAG"
  :coercions (("AVM1-TO-F64" . core::dyn-to-f64)
              ("AVM1-TO-I32" . core::dyn-to-i32)
              ("AVM1-TO-U32" . core::dyn-to-u32)
              ("AVM1-TO-BOOL" . core::dyn-to-bool)
              ("AVM1-OBJ-TAG" . core::dyn-obj-tag)
              ("AVM1-ANY-OBJ" . core::dyn-any-obj))
  :default-width 64)
