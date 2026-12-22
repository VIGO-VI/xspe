;;;; wasmx86.lisp - wasm -> x86-64: the width view's cover, printed.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(print-wasm-host 'isa.wasm::wasm :x86)
