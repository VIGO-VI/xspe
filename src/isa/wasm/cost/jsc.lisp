;;;; jsc.lisp - JavaScriptCore of macOS 27.2.1's wasm instruction classes, measured on this machine.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One machine's measurements, as every cost model is (docs/cost.md): ns
;;;; per wasm loop iteration for each class, the loop's own overhead
;;;; included, so the numbers are relative (macOS 27.2.1, arm64, 20000000
;;;; iterations, 2026-12-15; a microbenchmark is noisy, expect tens of per
;;;; cent between runs). Measured by tools/engcost/engcost.py, which also
;;;; takes f64div (v8 5.40, jsc 2.95) and mul64 (v8 2.45, jsc 0.95), folded
;;;; here into :f64 and :mul.
;;;;
;;;; JavaScriptCore of macOS 27.2.1

(in-package :isa.wasm)

(defcostmodel jsc :isa :wasm :role :cpu :unit :ns
  :doc "JavaScriptCore of macOS 27.2.1 on macOS 27.2.1 (arm64): ns per wasm loop iteration by class, loop overhead included (tools/engcost/engcost.py)"
  :props (:engine "JavaScriptCore of macOS 27.2.1" :machine "macOS 27.2.1 arm64" :tool "tools/engcost/engcost.py")
  :rows
  (
   (:alu (:x nil 2.15 nil nil :engcost))
   (:mul (:x nil 1.95 nil nil :engcost))
   (:div32 (:x nil 1.95 nil nil :engcost))
   (:div64 (:x nil 2.15 nil nil :engcost))
   (:shift (:x nil 2.10 nil nil :engcost))
   (:bitcnt (:x nil 2.25 nil nil :engcost))
   (:select (:x nil 2.65 nil nil :engcost))
   (:fadd (:x nil 3.90 nil nil :engcost))
   (:fdiv32 (:x nil 4.80 nil nil :engcost))
   (:fsqrt32 (:x nil 5.85 nil nil :engcost))
   (:fminmax (:x nil 4.20 nil nil :engcost))
   (:fcmp (:x nil 3.70 nil nil :engcost))
   (:f64 (:x nil 3.90 nil nil :engcost))
   (:load (:x nil 2.55 nil nil :engcost))
   (:store (:x nil 2.05 nil nil :engcost))
   (:branch (:x nil 2.65 nil nil :engcost))
   (:call (:x nil 2.50 nil nil :engcost))))
