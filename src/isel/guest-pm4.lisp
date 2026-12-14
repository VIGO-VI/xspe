;;;; guest-pm4.lisp - the PS4's PM4 draw read as guest work: the walks, the indices and the programs.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The command processor (src/isa/pm4) derives the abstract graphics state
;;;; at each draw. What the guest itself says, before a host sees it, is read
;;;; here: the VS and PS at SPI_SHADER_PGM_LO_VS/PS, walked with their user
;;;; SGPRs (SPI_SHADER_USER_DATA_VS/PS_0..15) and translated to SPIR-V
;;;; (amdspvt.lisp), and the draw's indices as VGT_INDEX_TYPE gives them.
;;;; The PM4 -> Vulkan pair (pm4vk.lisp) and a PM4 -> Metal pair read this one
;;;; file, so the guest side is written once.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(*vs-walk* *ps-walk* *cs-walk* *xl* *ps4-failed-op* ps4-walk ps4-index ps4-translate))

  (defparameter *vs-walk* (make-gcn-walk :stage 0))
  (defparameter *ps-walk* (make-gcn-walk :stage 1))
  (defparameter *cs-walk* (make-gcn-walk :stage 2))
  (defparameter *xl* (make-gcn-xl))
  (defparameter *ps4-failed-op* 0)        ; the last opcode index (+ 1) a translation failed on

  (defun ps4-walk (lvp w pgm user &optional (nuser 16))
    "walk the program whose address register is PGM with the user data from register USER (NUSER
     of them: the SGPRs after them 0, a compute program's workgroup ids) -> 1 or 0"
    (declare (type isa.pm4:lvp lvp) (type gcn-walk w) (type u32 pgm user nuser))
    (let ((address (wrap 32 (ash (logior (isa.pm4:pm4-reg lvp pgm)
                                        (ash (ldb (byte 8 0) (isa.pm4:pm4-reg lvp (+ pgm 1))) 32))
                                 8))))
      (when (= address 0) (return-from ps4-walk 0))
      (dotimes (i 16)
        (let ((v (if (< i nuser) (isa.pm4:pm4-reg lvp (+ user i)) 0)))
          (setf (aref (gw-table w) i) v (aref (gw-sgpr w) i) v)))
      (gcn-walk-program w address)))

  (defun ps4-index (lvp k)
    "index K of LVP's draw (after its first: DRAW_INDEX_OFFSET_2), 16 or 32-bit as VGT_INDEX_TYPE"
    (declare (type isa.pm4:lvp lvp) (type u32 k))
    (let ((i (+ k (isa.pm4:lvp-draw-first lvp))))
      (if (= (isa.pm4:lvp-index-type lvp) 1)
          (mem-read 32 (wrap 32 (+ (isa.pm4:lvp-index-base lvp) (* 4 i))) :le)
          (mem-read 16 (wrap 32 (+ (isa.pm4:lvp-index-base lvp) (* 2 i))) :le))))

  (defun ps4-translate (w ps-ena)
    "translate W's program under PS-ENA into *XL* -> its word count, or 0 on failure, with the
     opcode index + 1 (or #x20000 when the module's words did not fit) in *PS4-FAILED-OP*"
    (declare (type gcn-walk w) (type u32 ps-ena))
    (let ((n (gcnspv-translate *xl* w ps-ena)))
      (when (= n 0)
        (setq *ps4-failed-op* (if (= (gx-failed *xl*) 0) #x20000 (gx-failed *xl*))))
      n)))
