;;;; xclipse950.lisp - the RDNA model xclipse950: Samsung's Xclipse 950, the Exynos 2500's GPU (gfx11 shader core).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; No kernel source of the s5e9955 (Exynos 2500, the Galaxy Z Flip7's) was
;;;; found, so this model has only what radv-xclipse's chip table gives
;;;; [RADVXCLIPSE]: chip_rev #x03600200 (gen 3, mod #x60), AMDGPU_FAMILY_MGFX
;;;; 147, the TITAN register map, the codename GALILEO, ray tracing on.
;;;; :gfx 11 and :cp-gfx 103 as on the 920 and 940 (radv-xclipse takes every
;;;; Xclipse as a gfx10.3 command processor with a gfx11 shader core).
;;;; *(unverified)*: the device id #x73A0 (every Xclipse kernel read sets it;
;;;; this one was not read), the external_rev (MGFX2's rule, the raw chip_rev),
;;;; and the shader engine, CU, WGP and clock figures, which no source read
;;;; gives; they are nil here and a device's DEV_INFO answers them.

(in-package :isa.rdna)

(defmodel xclipse950 :family rdna :isa rdna
  :doc "Samsung Xclipse 950 (Exynos 2500, s5e9955): gfx10.3 CP, gfx11 shader core (from radv-xclipse only)"
  :gfx 11
  :features (:bvh :dot :vopd)
  :opcodes :rdna3
  :soc "Exynos 2500" :soc-id "s5e9955" :codename "GALILEO" :regmap :titan
  :device-id #x73A0 :kmd-family 147 :chip-rev #x03600200 :external-rev #x03600200
  :cp-gfx 103 :se nil :sh-per-se nil :cu-per-sh nil :cus nil :wgps nil :rbs nil :tccs nil
  :wave-size 32 :lds-kib 64
  :max-mhz nil)
