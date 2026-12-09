;;;; xclipse920.lisp - the RDNA model xclipse920: Samsung's Xclipse 920, the Exynos 2200's GPU (gfx11 shader core).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Samsung's Xclipse GPUs are AMD RDNA licensed into an Exynos and driven by
;;;; Samsung's kernel driver sgpu (src/isa/rdna/sgpu.lisp, README.md "Samsung
;;;; Xclipse"). The properties below are what sgpu reports or holds for the
;;;; s5e9925, with the source of each:
;;;;
;;;;   :device-id #x73A0     every CHIP_VANGOGH_LITE ("TODO: assign PCI device
;;;;                         ID", sgpu_drv.c [SGPU-S22]); it lies in Navi 21's
;;;;                         range too, so it does not name the chip alone
;;;;   :kmd-family 144       AMDGPU_FAMILY_VGH for MGFX0 [SGPU-S22]
;;;;   :chip-rev             GRBM_CHIP_REVISION: gen 31:24, mod 23:16 (#x60 big,
;;;;                         #x30 mid), EVT 15:8, minor 7:0; DEV_INFO's chip_rev
;;;;                         [SGPU-S22] [RADVXCLIPSE]
;;;;   :external-rev #x80    M0's [SGPU-S22]
;;;;   :se :sh-per-se :cu-per-sh :rbs :tccs   the M0 gpu_info table of the
;;;;                         kernel (1 SE, 1 SH, 6 CUs, 3 RBs, 4 TCCs) [SGPU-S22]
;;;;   :max-mhz :min-mhz     the s5e9925 devicetree's sgpu max_freq/min_freq
;;;;                         (1306000, 303000 kHz) [SGPU-S22]
;;;;   :cp-gfx 103           the command processor and registers are gfx10.3's
;;;;                         (gc_10_4_0 headers, HW_IP GFX version 10.0
;;;;                         reported) [SGPU-S22] [RADVXCLIPSE]
;;;;   :gfx 11               the shader core: RDNA 3's encodings. The kernel's
;;;;                         CWSR trap handler disassembles with no invalid word
;;;;                         as gfx1100 (llvm-mc 23.1.2) and with 191 as gfx1030;
;;;;                         radv-xclipse: "GFX10_3 command processor and
;;;;                         registers, GFX11 shader core" [RADVXCLIPSE]
;;;;   :codename :regmap     radv-xclipse's chip table; :titan is the register
;;;;                         map of the 530 and later (gc_10_4_0 _m1/_m2)
;;;;
;;;; What differs from AMD's parts: one SE with 3 WGPs, no SDMA, VCN, PSP or
;;;; SMU IP block (nv.c: nv_common, gmc_v10, ih, gfx_v10_0 only), an AMD
;;;; PCI-free identity (above), the command processor of gfx10.3 with a gfx11
;;;; shader core. Descriptors are gfx11's (radv-xclipse's desc_gfx_level).
;;;; :features as gfx1100's without :wmma (no source read says the Xclipse
;;;; has WMMA *(unverified)*); :bvh from radv-xclipse's ray-tracing column.

(in-package :isa.rdna)

(defmodel xclipse920 :family rdna :isa rdna
  :doc "Samsung Xclipse 920 (Exynos 2200, s5e9925): gfx10.3 CP, gfx11 shader core"
  :gfx 11
  :features (:bvh :dot :vopd)
  :opcodes :rdna3
  :soc "Exynos 2200" :soc-id "s5e9925" :codename "VANGOGHLITE" :regmap :vangogh-lite
  :device-id #x73A0 :kmd-family 144 :chip-rev #x00600201 :external-rev #x80
  :cp-gfx 103 :se 1 :sh-per-se 1 :cu-per-sh 6 :cus 6 :wgps 3 :rbs 3 :tccs 4
  :wave-size 32 :lds-kib 64
  :max-mhz 1306 :min-mhz 303)
