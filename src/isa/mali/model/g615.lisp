;;;; g615.lisp - the Mali model g615: the Mali-G615 (Valhall, architecture v11, command-stream frontend).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; :arch is the architecture (Mesa's PAN_ARCH; genxml's v11.xml, gen/genxml.lisp's :archs; the Valhall
;;;; ISA's since/until, gen/valhall.lisp), :frontend how work reaches it: :csf, the command-stream frontend
;;;; (v10 on: a firmware runs command streams from ring buffers; kmd.lisp, cs.lisp). Mesa's model table
;;;; ([MESAPAN] pan_model.c) names it VALHALL_MODEL(PAN_PROD_ID(11, 8, 3), 4, "G615", "G715"): arch major 11,
;;;; arch minor 8, product major 3, variant 4, a tile buffer of 32768 bytes for colour and 16384 for depth,
;;;; anisotropic filtering on all revisions, and its rates per core and cycle (pixels 4, texels 8,
;;;; varyings 32, conversions 64, FMA 128, SFU 16). :kbase-product is the product id Arm's kbase reports
;;;; (GET_GPUPROPS PRODUCT_ID, the GPU_ID register's bits 31:16) with its arch minor and arch revision
;;;; masked out, as the reference driver compares it: B003h, "LTUX" ([MALISX2] mali_physical_device.c).
;;;; The reference's target is this GPU in the Anbernic RG 477V ([MALISX2] README.md).

(in-package :isa.mali)

(defmodel g615 :family mali :isa mali :role :gpu
  :doc "Mali-G615 (Valhall, v11, command-stream frontend)"
  :arch 11 :frontend :csf :arch-minor 8 :product-major 3 :product-majors (3) :variant 4 :kbase-product #xB003
  :tile-color-bytes 32768 :tile-z-bytes 16384
  :rate-pixel 4 :rate-texel 8 :rate-varying 32 :rate-cvt 64 :rate-fma 128 :rate-sfu 16)
