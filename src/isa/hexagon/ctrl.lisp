;;;; ctrl.lisp - the control registers C0-C31: their reads, and their writes' logs with the bits that do not change.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [QEMUHEX] genptr.c (gen_read_ctrl_reg, gen_write_ctrl_reg,
;;;; reg_immut_masks), hex_regs.h; [HEXV73PRM] 2.2 (the numbers, Table
;;;; 2-3; PC read-only, GP's bits 5-0, UTIMER read-only). A read gives the register before the
;;;; packet, except:
;;;;
;;;;   C4 (P3:0)   the four predicates, P0 in bits 7-0
;;;;   C9 (PC)     the packet's address
;;;;
;;;; A write is logged (state.lisp) and the commit applies it (packet.lisp),
;;;; except C4, whose bytes are four predicate writes (HEX-WP, the auto-AND
;;;; included). The bits that a write leaves as they were:
;;;;
;;;;   USR (C8)    #xC13000C0: bits 31-30, 24 (FPSAT, which V79 and later
;;;;               write), 21-20, 7-6 ([QEMUHEX]); in V73 and V75 also 19-17,
;;;;               #xC13E00C0: the V73 PRM's Table 2-6 [HEXV73PRM] has every
;;;;               one of these bits read-only (R), 17 too, which QEMU writes
;;;;               (its FPDAZ). The masks of the other versions are QEMU's.
;;;;   PC (C9)     all
;;;;   GP (C11)    bits 5-0
;;;;   UPCYCLELO/HI (C14, C15), UTIMERLO/HI (C30, C31)   all
;;;;
;;;; A write of USR goes to usrnew, where fSET_OVERFLOW and fSET_LPCFG write
;;;; their fields too: the last of them in execution order wins its bits.

(in-package :isa.hexagon)

(defhexfn read-ctrl ((n (unsigned-byte 8)))
  (cond ((= n +c-p3-0+)
         (logior (reg p 0) (ash (reg p 1) 8) (ash (reg p 2) 16) (ash (reg p 3) 24)))
        ((= n +c-pc+) (hex-pkt-pc cpu))
        (t (reg c (logand n 31)))))

;; the bits of control register N a write leaves as they were
(defhexfn (ctrl-keep (unsigned-byte 32)) ((n (unsigned-byte 8)))
  (cond ((= n +c-usr+) (cond ((>= (hex-version) 79) #xC03000C0)
                             ((>= (hex-version) 73) #xC13E00C0)
                             (t #xC13000C0)))
        ((= n +c-gp+) #x3F)
        ((or (= n +c-pc+) (= n +c-upcyclelo+) (= n +c-upcyclehi+) (= n +c-utimerlo+) (= n +c-utimerhi+))
         #xFFFFFFFF)
        (t 0)))

(defhexfn wc ((n (unsigned-byte 8)) v)
  (let ((n (logand n 31)))
    (cond ((= n +c-p3-0+)
           (hex-wp 0 (ldb (byte 8 0) v)) (hex-wp 1 (ldb (byte 8 8) v))
           (hex-wp 2 (ldb (byte 8 16) v)) (hex-wp 3 (ldb (byte 8 24) v)))
          (t
           (let* ((keep (mcall ctrl-keep n))
                  (x (logior (logandc2 v keep) (logand (reg c n) keep))))
             (if (= n +c-usr+)
                 (setf (hex-usrnew cpu) x (hex-usrw cpu) 1)
                 (progn (setf (aref (hex-cnew cpu) n) x)
                        (setf (hex-cmask cpu) (logior (hex-cmask cpu) (ash 1 n))))))))
    0))
