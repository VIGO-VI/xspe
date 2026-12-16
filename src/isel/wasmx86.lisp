;;;; wasmx86.lisp - wasm -> x86-64: client of the generic front (front.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest side of src/isa/wasm on the x86-64 host: wasm's stack slots are
;;;; named as registers of the guest (wasm.lisp: S1, S2, P0, Ln) and the
;;;; generic front searches the x86-64 tiles for a plan of each instruction
;;;; that writes one result (front.lisp, GUEST-SEARCH).

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(wasm-x86-search wasm-x86-tilings verify-wasm-x86 print-wasm-x86))

  (defvar *wasm-x86-tilings* nil
    "precomputed wasm -> x86-64 plans when generated at build time")

  (defun wasm-x86-search (&optional names (strategy :cover) &key drop-flags)
    "wasm -> x86-64 variants via the generic DEFINSN front (GUEST-SEARCH)"
    (guest-search 'isa.wasm::wasm (isel-host :x86)
                  :names names :strategy strategy :drop-flags drop-flags))

  (defun wasm-x86-tilings ()
    (or *wasm-x86-tilings* (wasm-x86-search)))

  (defun verify-wasm-x86 (name variant samples)
    (verify-guest-variant 'isa.wasm::wasm (isel-host :x86) name variant samples))

  (defun print-wasm-x86 (&optional (samples 0) names)
    (print-guest-tilings 'isa.wasm::wasm (isel-host :x86)
                         (if names (wasm-x86-search names) (wasm-x86-tilings))
                         :samples samples)))
