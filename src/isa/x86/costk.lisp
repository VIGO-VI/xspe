;;;; costk.lisp - the x86 cost classes of core's kinds: one lane of work on the vector units.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An item of work in core's kinds (*COST-SEM-KINDS*), as a GPU slot's item, runs on the CPU as one lane of a vector
;;;; instruction: its price is the class's reciprocal throughput over its lanes, at the cheapest width the model's
;;;; :features allow (:x 128 bits, :y 256 with AVX, :z 512 with AVX-512F). The divisions, branches and libm calls have
;;;; no vector form in the classes (xclass.lisp): one item each. docs/multigpu.md, "Prices".

(in-package :isa.x86)

(defcostkinds :x86
  :widths ((:x 128 nil) (:y 256 "avx") (:z 512 "avx512f"))
  :rows ((:alu :valu 32) (:setcc :valu 32) (:shift :vshift 32) (:mul :vmulld 32) (:mulh :vmul 32)
         (:div32 :div32 nil) (:div64 :div64 nil) (:bitcnt :vpopcnt 32)
         (:load :vload 32) (:store :vstore 32) (:branch :br nil)
         (:fadd :vfadd 32) (:fmul :vfmul 32) (:fma :vfma 32)
         (:fdiv32 :vfdivs 32) (:fdiv64 :vfdivd 64) (:fsqrt32 :vfsqrts 32) (:fsqrt64 :vfsqrtd 64)
         (:fminmax :vfminmax 32) (:fcmp :vfcmp 32) (:fcvt :vcvt 32) (:cvt-f2i :vcvt 32) (:cvt-i2f :vcvt 32)
         (:fround :vround 32) (:libm :libm nil)))
