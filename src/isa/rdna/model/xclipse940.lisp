;;;; xclipse940.lisp - the RDNA model xclipse940: Samsung's Xclipse 940, the Exynos 2400's GPU (gfx11 shader core).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The properties as xclipse920.lisp explains them, for the s5e9945 (the
;;;; Galaxy S24's Exynos 2400), from Samsung's Linux 6.1 sgpu [SGPU-S24]:
;;;; AMDGPU_FAMILY_MGFX 147 (MGFX1 and later); chip_rev #x02600200 (gen 2, mod
;;;; #x60; the EVT0 part reads #x02600100) [SGPU-S24] [RADVXCLIPSE]; the
;;;; external_rev of MGFX2 is the raw chip_rev; the M2 gpu_info table (1 SE, 2
;;;; SHs of 6 CUs: 12 CUs in 6 WGPs, 4 RBs, 4 TCCs); the devicetree's
;;;; freq_table up to 1095000 kHz. The register map is the TITAN one
;;;; (gc_10_4_0_offset_m2; radv-xclipse's codename "MAGELLAN CARL"), the
;;;; command processor still gfx10.3's and the shader core gfx11's (the same
;;;; CWSR handler, cwsr_trap_m0_hex, in both kernels) [RADVXCLIPSE].
;;;;
;;;; Against the 920: twice the CUs in two shader arrays, the TITAN register
;;;; map, the MGFX family number, Samsung's own uapi header sgpu_drm.h
;;;; (sgpu.lisp). The lowest clock is not taken from a source here. Samsung's
;;;; Exynos 2500 page gives the 940 as 6 WGPs and 4 RBs too [EXY2500]. No WMMA in
;;;; :features: no source read says an Xclipse has it *(unverified)*.

(in-package :isa.rdna)

(defmodel xclipse940 :family rdna :isa rdna
  :doc "Samsung Xclipse 940 (Exynos 2400, s5e9945): gfx10.3 CP, gfx11 shader core"
  :gfx 11
  :features (:bvh :dot :vopd)
  :opcodes :rdna3
  :soc "Exynos 2400" :soc-id "s5e9945" :codename "MAGELLAN CARL" :regmap :titan
  :device-id #x73A0 :kmd-family 147 :chip-rev #x02600200 :external-rev #x02600200
  :cp-gfx 103 :se 1 :sh-per-se 2 :cu-per-sh 6 :cus 12 :wgps 6 :rbs 4 :tccs 4
  :wave-size 32 :lds-kib 64
  :max-mhz 1095)
