;;;; g52.lisp - the Mali model g52: the Mali-G52 (Bifrost, architecture v7, job manager).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A Bifrost GPU: genxml's v7.xml (descriptors, job headers) and the job manager. Its shader ISA is
;;;; Bifrost's (clauses of instruction tuples, Mesa's src/panfrost/compiler/bifrost/bifrost/ISA.xml), which
;;;; this area does not describe yet: the Valhall decoder refuses the model (valhall.lisp). Mesa's model table
;;;; ([MESAPAN] pan_model.c): BIFROST_MODEL(PAN_PROD_ID(7, 2, 2), "G52") and the "G52 r1" at
;;;; PAN_PROD_ID(7, 4, 2), a tile buffer of 16384 bytes for colour and 8192 for depth (8192 and 8192 on the
;;;; r1), pixels 2, texels 2 and FMA 24 per core and cycle. kbase reports 7002h for both (TGOX,
;;;; [MALISX2] mali_physical_device.c).

(in-package :isa.mali)

(defmodel g52 :family mali :isa mali :role :gpu
  :doc "Mali-G52 (Bifrost, v7, job manager)"
  :arch 7 :frontend :jm :arch-minor 2 :product-major 2 :product-majors (2) :variant 0 :kbase-product #x7002
  :tile-color-bytes 16384 :tile-z-bytes 8192
  :rate-pixel 2 :rate-texel 2 :rate-fma 24)
