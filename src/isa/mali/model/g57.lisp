;;;; g57.lisp - the Mali model g57: the Mali-G57 (Valhall, architecture v9, job manager).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The first Valhall: the Valhall shader ISA (gen/valhall.lisp, v9) with the job manager in front (job
;;;; chains in memory, submitted as atoms to the kernel; kmd.lisp, cs.lisp). Mesa's model table ([MESAPAN]
;;;; pan_model.c) has two product ids for it, PAN_PROD_ID(9, 0, 1) and PAN_PROD_ID(9, 0, 3), named "G57"
;;;; ("G77" counters), a tile buffer of 16384 bytes for colour and 8192 for depth, and the rates pixels 2,
;;;; texels 4, varyings 8, conversions 32, FMA 32, SFU 8. Arm's kbase reports 9001h or 9003h (arch minor and
;;;; revision masked out, [MALISX2] mali_physical_device.c: "each Arm driver build names only one"): the
;;;; chip check takes either (:product-majors).

(in-package :isa.mali)

(defmodel g57 :family mali :isa mali :role :gpu
  :doc "Mali-G57 (Valhall, v9, job manager)"
  :arch 9 :frontend :jm :arch-minor 0 :product-majors (1 3) :product-major 1 :variant 0 :kbase-product #x9001
  :tile-color-bytes 16384 :tile-z-bytes 8192
  :rate-pixel 2 :rate-texel 4 :rate-varying 8 :rate-cvt 32 :rate-fma 32 :rate-sfu 8)
