;;;; gcnair.lisp - GCN -> AIR: the plans, every covering proved (isel_gcnair).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(print-gcnair-tilings)
(print-gcnair-proofs)
;; the guide's "D.u = SCC = ..." left the generator with a D write of SCC; the errata body is
;; the scalar compare and must be a proved covering
(let ((entry (find 'isa.gcn::s_cmpk_le_u32 (gcn-air-tilings) :key #'first :test #'eq)))
  (unless (and entry (third entry))
    (error "isel_gcnair: s_cmpk_le_u32 is not covered: ~S" entry)))

;; trunc, round-to-nearest-even, the DX9 legacy multiply, the reciprocal and square-root forms
;; and the fused multiply-adds are covered (the NaN rule of the covered floats is GCN's default)
(dolist (name '(isa.gcn::v_mul_legacy_f32 isa.gcn::v_trunc_f32 isa.gcn::v_rndne_f32
                isa.gcn::v_rcp_f32 isa.gcn::v_rcp_clamp_f32 isa.gcn::v_rcp_iflag_f32
                isa.gcn::v_rcp_legacy_f32 isa.gcn::v_rsq_f32 isa.gcn::v_rsq_clamp_f32
                isa.gcn::v_rsq_legacy_f32 isa.gcn::v_sqrt_f32
                isa.gcn::v_mac_f32 isa.gcn::v_mac_legacy_f32
                isa.gcn::v_madak_f32 isa.gcn::v_madmk_f32 isa.gcn::v_mullit_f32
                isa.gcn::v_mad_f32 isa.gcn::v_mad_legacy_f32 isa.gcn::v_fma_f32))
  (let ((entry (find name (gcn-air-tilings) :key #'first :test #'eq)))
    (unless (and entry (third entry))
      (error "isel_gcnair: ~A is not covered: ~S" name entry))))
