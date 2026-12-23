;;;; wasmx86.lisp - wasm -> x86-64: the width view's cover, printed.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

;; the wasm ISA's cost model (V8) loads after the x86 one and sets *COST-CPU*;
;; the plans printed here are x86's, so price them with the test's x86v4 model
(let ((*cost-cpu* 'isa.x86::x86v4))
  (print-wasm-host 'isa.wasm::wasm :x86))
