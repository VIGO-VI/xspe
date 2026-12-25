;;;; v8.lisp - V8 14.6.202.34-node.58's wasm instruction classes, measured on this machine.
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
;;;; V8 14.6.202.34-node.58

(in-package :isa.wasm)

(defcostmodel v8 :isa :wasm :role :cpu :unit :ns
  :doc "V8 14.6.202.34-node.58 on macOS 27.2.1 (arm64): ns per wasm loop iteration by class, loop overhead included (tools/engcost/engcost.py)"
  :props (:engine "V8 14.6.202.34-node.58" :machine "macOS 27.2.1 arm64" :tool "tools/engcost/engcost.py")
  :rows
  (
   (:alu (:x nil alu nil nil :engcost))
   (:mul (:x nil mul nil nil :engcost))
   (:div32 (:x nil div32 nil nil :engcost))
   (:div64 (:x nil div64 nil nil :engcost))
   (:shift (:x nil shift nil nil :engcost))
   (:bitcnt (:x nil bitcnt nil nil :engcost))
   (:select (:x nil select nil nil :engcost))
   (:fadd (:x nil fadd nil nil :engcost))
   (:fdiv32 (:x nil fdiv32 nil nil :engcost))
   (:fsqrt32 (:x nil fsqrt32 nil nil :engcost))
   (:fminmax (:x nil fminmax nil nil :engcost))
   (:fcmp (:x nil fcmp nil nil :engcost))
   (:f64 (:x nil f64 nil nil :engcost))
   (:load (:x nil load nil nil :engcost))
   (:store (:x nil store nil nil :engcost))
   (:branch (:x nil branch nil nil :engcost))
   (:call (:x nil call nil nil :engcost))))
