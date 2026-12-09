;;;; xclipse950.lisp - the RDNA model xclipse950: Samsung's Xclipse 950, the Exynos 2500's GPU (gfx11 shader core).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; No kernel source of the s5e9955 (Exynos 2500, the Galaxy Z Flip7's) was
;;;; found. From radv-xclipse's chip table [RADVXCLIPSE]: chip_rev #x03600200
;;;; (gen 3, mod #x60), AMDGPU_FAMILY_MGFX 147, the TITAN register map, the
;;;; codename GALILEO, ray tracing on. :gfx 11 and :cp-gfx 103 as on the 920
;;;; and 940 (radv-xclipse takes every Xclipse as a gfx10.3 command processor
;;;; with a gfx11 shader core).
;;;;
;;;; The shape and the clock are public figures, each *(unverified)* (the
;;;; maintainer chose, 2026-12-09):
;;;;
;;;;   :se 2 :wgps 8 :rbs 8   Samsung's Exynos 2500 page: "a two-shader engine
;;;;                          structure ... upgraded from 6WGP/4RB to 8WGP/8RB"
;;;;                          [EXY2500] (its 6WGP/4RB is the 940's, as
;;;;                          xclipse940.lisp has from the kernel)
;;;;   :cus 16                two CUs to a WGP (RDNA's); "8 WGPs (16 CUs)" in
;;;;                          [NBC-EXY2500-GB]
;;;;   :max-mhz 999           Geekbench 6 OpenCL reports of the s5e9955 on retail
;;;;                          Z Flip7s (SM-F766B): "Maximum Frequency 999 MHz",
;;;;                          "Compute Units 8" (OpenCL counts WGPs) [GB-XC950];
;;;;                          a pre-launch report of October 2024 said 1306 MHz
;;;;                          [NBC-EXY2500-GB]
;;;;
;;;; :sh-per-se, :cu-per-sh, :tccs and the lowest clock: no source gives them
;;;; (nil). :device-id #x73A0 and :external-rev (MGFX2's rule, the raw
;;;; chip_rev) are *(unverified)*: every Xclipse kernel read sets them so;
;;;; this one was not read. No WMMA in :features: no source read says an
;;;; Xclipse has it *(unverified)*.

(in-package :isa.rdna)

(defmodel xclipse950 :family rdna :isa rdna
  :doc "Samsung Xclipse 950 (Exynos 2500, s5e9955): gfx10.3 CP, gfx11 shader core (radv-xclipse, public figures)"
  :gfx 11
  :features (:bvh :dot :vopd)
  :opcodes :rdna3
  :soc "Exynos 2500" :soc-id "s5e9955" :codename "GALILEO" :regmap :titan
  :device-id #x73A0 :kmd-family 147 :chip-rev #x03600200 :external-rev #x03600200
  :cp-gfx 103 :se 2 :sh-per-se nil :cu-per-sh nil :cus 16 :wgps 8 :rbs 8 :tccs nil
  :wave-size 32 :lds-kib 64
  :max-mhz 999)
