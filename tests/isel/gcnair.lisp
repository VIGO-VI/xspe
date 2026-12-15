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
