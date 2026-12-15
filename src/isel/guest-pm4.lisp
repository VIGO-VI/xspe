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

;; The two a pair reads at run time, so they are top level: a value that only exists inside
;; EVAL-WHEN is absent from the emitted kit.
(defun ps4-program-address (lvp pgm)
  "the guest address of the program whose low/high registers start at PGM: LO's [31:8] and HI's
   [7:0] form the address's [39:8]"
  (declare (type isa.pm4:lvp lvp) (type u32 pgm))
  (wrap 32 (ash (logior (isa.pm4:pm4-reg lvp pgm)
                        (ash (ldb (byte 8 0) (isa.pm4:pm4-reg lvp (+ pgm 1))) 32))
                8)))

(defun ps4-program (address buf)
  "the words of the program at ADDRESS, up to and including S_ENDPGM, into BUF -> their count, or 0
   when BUF is too small or the program does not end"
  (declare (type u32 address) (type (simple-array u32 (1024)) buf))
  (let ((n 0) (stop 0))
    (declare (type u32 n stop))
    (when (= address 0) (return-from ps4-program 0))
    (dotimes (k (length buf))
      (when (= stop 0)
        (let ((w (mem-read 32 (wrap 32 (+ address (* 4 k))) :le)))
          (declare (type u32 w))
          (setf (aref buf k) w)
          (setq n (+ n 1))
          (when (= w #xBF810000) (setq stop 1)))))
    (if (= stop 0) 0 n)))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(*vs-walk* *ps-walk* *cs-walk* *xl* *ps4-failed-op* ps4-walk ps4-index ps4-index-at
            ps4-translate ps4-program-address ps4-program))

  (defparameter *vs-walk* (make-gcn-walk :stage 0))
  (defparameter *ps-walk* (make-gcn-walk :stage 1))
  (defparameter *cs-walk* (make-gcn-walk :stage 2))
  (defparameter *ps4-failed-op* 0)        ; the last opcode index (+ 1) a translation failed on

  (defun ps4-walk (lvp w pgm user &optional (nuser 16))
    "walk the program whose address register is PGM with the user data from register USER (NUSER
     of them: the SGPRs after them 0, a compute program's workgroup ids) -> 1 or 0"
    (declare (type isa.pm4:lvp lvp) (type gcn-walk w) (type u32 pgm user nuser))
    (let ((address (ps4-program-address lvp pgm)))
      (when (= address 0) (return-from ps4-walk 0))
      (dotimes (i 16)
        (let ((v (if (< i nuser) (isa.pm4:pm4-reg lvp (+ user i)) 0)))
          (setf (aref (gw-table w) i) v (aref (gw-sgpr w) i) v)))
      (gcn-walk-program w address)))

  (defun ps4-index-at (base type first k)
    "index K of the array at BASE, whose elements are TYPE 0 (16-bit) or 1 (32-bit), from element
     FIRST: the guest's own words, as VGT_INDEX_TYPE and DRAW_INDEX_OFFSET_2 give them"
    (declare (type u32 base type first k))
    (let ((i (+ k first)))
      (declare (type u32 i))
      (if (= type 1)
          (mem-read 32 (wrap 32 (+ base (* 4 i))) :le)
          (mem-read 16 (wrap 32 (+ base (* 2 i))) :le))))

  (defun ps4-index (lvp k)
    "index K of LVP's draw (after its first: DRAW_INDEX_OFFSET_2), 16 or 32-bit as VGT_INDEX_TYPE"
    (declare (type isa.pm4:lvp lvp) (type u32 k))
    (ps4-index-at (isa.pm4:lvp-index-base lvp) (isa.pm4:lvp-index-type lvp)
                  (isa.pm4:lvp-draw-first lvp) k))

  (defun ps4-translate (w ps-ena)
    "translate W's program under PS-ENA into *XL* -> its word count, or 0 on failure, with the
     opcode index + 1 (or #x20000 when the module's words did not fit) in *PS4-FAILED-OP*"
    (declare (type gcn-walk w) (type u32 ps-ena))
    (let ((n (gcnspv-translate *xl* w ps-ena)))
      (when (= n 0)
        (setq *ps4-failed-op* (if (= (gx-failed *xl*) 0) #x20000 (gx-failed *xl*))))
      n)))
