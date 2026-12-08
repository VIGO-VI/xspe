;;;; branch.lisp - IA-64 branches, the register stack instructions (alloc, cover, clrrrb, flushrs, loadrs), the moves of BR, AR, CPUID and the user mask; nop, hint, break.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each body follows the Operation of its instruction in [ITANIUM] Vol. 3,
;;;; 2.2. A taken branch ends its bundle (exec.lisp). The frame changes go
;;;; through IA64-SET-FRAME (frame.lisp). The privileged instructions are in
;;;; sys.lisp.

(in-package :isa.ia64)

;; AR.PFS's fields (Vol. 1, Figure 3-12): pfm 37:0, pec 57:52, ppl 63:62
(defmacro pfs-pack (cfm ec cpl)
  `(logior (bit-field ,cfm 0 38) (ash (bit-field ,ec 0 6) 52) (ash ,cpl 62)))

;; the slot the instruction is in (PSR.ri while it runs)
(defmacro slot () `(ia64-ri cpu))

;;; ---- nop, hint, break --------------------------------------------------------

(defia64 ("nop") :any)
(defia64 ("hint") :any)
;; brp, mov b1=r2,tag13: prediction hints; the mov writes BR (below)
(defia64 ("brp") :any)

;; break: a Break Instruction fault with IIM the immediate (Vol. 3, break)
(defia64 ("break") (:immu21)
  (setf (ia64-iim cpu) (imm21))
  (raise :breakpoint))
(defia64 ("break") (:immu62)
  (setf (ia64-iim cpu) (imm21))
  (raise :breakpoint))

;;; ---- branches ----------------------------------------------------------------

;; br.call: the return link, AR.PFS, the caller's locals preserved (B3, B5)
(defmacro do-call (b1 target)
  (let ((tg (gensym "T")))
    `(let ((,tg ,target) (c (ia64-cfm cpu)))
       (set-brr ,b1 (wrap 64 (+ (insn-pc) 16)))
       (set-arr +ar-pfs+ (pfs-pack c (arr +ar-ec+) (reg-field psr cpl)))
       (ia64-set-frame cpu (make-cfm (- (cfm-sof c) (cfm-sol c)) 0 0 0 0 0) (cfm-sol c))
       (br-taken ,tg))))

;; br.ret: CFM and EC from AR.PFS, the caller's frame back, PSR.cpl not
;; lowered past PFS.ppl (B4)
(defmacro do-ret (target)
  (let ((tg (gensym "T")))
    `(let* ((,tg ,target) (pfs (arr +ar-pfs+)) (pfm (bit-field pfs 0 38)))
       (ia64-set-frame cpu pfm (- (cfm-sol pfm)))
       (set-arr +ar-ec+ (bit-field pfs 52 6))
       (when (< (reg-field psr cpl) (bit-field pfs 62 2))
         (set-reg-fields psr :cpl (bit-field pfs 62 2)))
       (br-taken ,tg))))

;; the loop branches (B1: cloop, ctop, cexit, wtop, wexit); slot 2 only
(defmacro do-loop (c target)
  (let ((tg (gensym "T")))
    `(let ((,tg ,target))
       (unless (= (slot) 2) (raise :illegal))
       ,(cond
          ((has-c c :cloop)
           `(unless (= (arr +ar-lc+) 0)
              (set-arr +ar-lc+ (wrap 64 (- (arr +ar-lc+) 1)))
              (br-taken ,tg)))
          ((or (has-c c :ctop) (has-c c :cexit))
           `(let ((go (if (or (/= (arr +ar-lc+) 0) (> (arr +ar-ec+) 1)) 1 0)))
              (cond ((/= (arr +ar-lc+) 0)
                     (set-arr +ar-lc+ (wrap 64 (- (arr +ar-lc+) 1)))
                     (set-pred 63 1)
                     (ia64-rotate cpu))
                    ((/= (arr +ar-ec+) 0)
                     (set-arr +ar-ec+ (wrap 64 (- (arr +ar-ec+) 1)))
                     (set-pred 63 0)
                     (ia64-rotate cpu))
                    (t (set-pred 63 0)))
              (when (= go ,(if (has-c c :ctop) 1 0)) (br-taken ,tg))))
          (t
           `(let* ((q (pred qp)) (go (if (or (= q 1) (> (arr +ar-ec+) 1)) 1 0)))
              (cond ((= q 1)
                     (set-pred 63 0)
                     (ia64-rotate cpu))
                    ((/= (arr +ar-ec+) 0)
                     (set-arr +ar-ec+ (wrap 64 (- (arr +ar-ec+) 1)))
                     (set-pred 63 0)
                     (ia64-rotate cpu))
                    (t (set-pred 63 0)))
              (when (= go ,(if (has-c c :wtop) 1 0)) (br-taken ,tg))))))))

;; the IP-relative branches (B1, B3)
(defia64 ("br") (:tgt25c) (:qp :self)
  (let ((target (wrap 64 (+ (insn-pc) (tgt25c)))))
    (c-case %c
      ((:cloop :ctop :cexit :wtop :wexit) (do-loop %c target))
      (t (when (= (pred qp) 1) (br-taken target))))))
(defia64 ("br") (:b1 :tgt25c)
  (do-call b1 (wrap 64 (+ (insn-pc) (tgt25c)))))
;; the indirect branches (B4, B5); br.ia is IA-32's: refused
(defia64 ("br") (:b2)
  (c-case %c
    (:ret (do-ret (brr b2)))
    (:ia (refuse +refused-ia32+))
    (t (br-taken (brr b2)))))
(defia64 ("br") (:b1 :b2)
  (do-call b1 (brr b2)))
;; brl (X3, X4): a model with CPUID[4].lb
(defia64 ("brl") (:tgt64) (:feature :lb)
  (br-taken (wrap 64 (+ (insn-pc) (tgt64)))))
(defia64 ("brl") (:b1 :tgt64) (:feature :lb)
  (do-call b1 (wrap 64 (+ (insn-pc) (tgt64)))))

;;; ---- the register stack ------------------------------------------------------

;; alloc (M34): never predicated; the target checked against the new frame
(defia64 ("alloc") (:r1 :ar.pfs :sof :sol :sor) (:qp :self)
  (let ((c (ia64-cfm cpu)) (r (* 8 sor)))
    (check-gr-target r1 sof)
    (when (or (> sof 96) (> r sof) (> sol sof) (/= qp 0))
      (raise :illegal))
    (when (and (/= sor (bit-field c 14 4))
               (or (/= (cfm-rrbgr c) 0) (/= (cfm-rrbfr c) 0) (/= (cfm-rrbpr c) 0)))
      (raise :reserved-reg))
    (let ((pfs (arr +ar-pfs+)))
      (ia64-set-frame cpu (make-cfm sof sol sor (cfm-rrbgr c) (cfm-rrbfr c) (cfm-rrbpr c)) 0)
      (set-gr r1 pfs 0))))

;; cover (B8): the frame becomes the caller's, an empty one; IFS is the
;; system's (PSR.ic 0 at CPL 3 cannot happen)
(defia64 ("cover") ()
  (let ((c (ia64-cfm cpu)))
    (ia64-set-frame cpu 0 (cfm-sof c))))

;; clrrrb, clrrrb.pr (B8)
(defia64 ("clrrrb") ()
  (let ((c (ia64-cfm cpu)))
    (ia64-set-frame cpu (if (c? %c :pr)
                            (make-cfm (cfm-sof c) (cfm-sol c) (bit-field c 14 4) (cfm-rrbgr c) (cfm-rrbfr c) 0)
                            (make-cfm (cfm-sof c) (cfm-sol c) (bit-field c 14 4) 0 0 0))
                    0)))

;; flushrs (M25)
(defia64 ("flushrs") ()
  (ia64-flushrs cpu))

;; loadrs (M25): RSC.loadrs bytes below BSP stay in the register file, the
;; rest are dropped. This model's RSE keeps no clean registers: the dirty
;; ones beyond that count are stored, so the register file holds no more
;; than RSC.loadrs bytes' worth.
(defia64 ("loadrs") ()
  (let ((rsc (arr +ar-rsc+)))
    (when (or (/= (bit-field rsc 0 2) 0) (and (/= (cfm-sof (ia64-cfm cpu)) 0) (/= (bit-field rsc 16 14) 0)))
      (raise :illegal))
    (refuse +refused-rse+)))

;;; ---- BR, AR, PR moves ---------------------------------------------------------

;; mov b1=r2 (I21), its tag a hint
(defia64 ("mov") (:b1 :r2 :tag13b)
  (if (= (gnat r2) 1)
      (raise :nat-consumption)
      (set-brr b1 (gr r2))))
(defia64 ("mov") (:r1 :b2)
  (check-gr-target r1)
  (set-gr r1 (brr b2) 0))

;; the ARs an M-unit (a mov.m) and an I-unit (a mov.i) name (Vol. 1,
;; Table 3-3): 0 reserved, 1 a register, 2 ignored (reads 0, writes dropped)
(defmacro ar-kind (i-form n)
  (let ((g (gensym "N")))
    `(let ((,g ,n))
       (cond ((or (<= 48 ,g 63) (<= 112 ,g 127)) 2)
             (,i-form (if (<= 64 ,g 66) 1 0))
             ((or (<= ,g 7) (<= 16 ,g 19) (= ,g 21) (<= 24 ,g 30) (= ,g 32) (= ,g 36) (= ,g 40) (= ,g 44))
              1)
             ((= ,g 45) (feature-case (:ru 1) (t 0)))
             (t 0)))))

;; the reserved fields of the ARs written (Vol. 1, 3.1.8): 1 when V sets one
(defmacro ar-reserved-field (n v)
  `(case ,n
     (16 (if (or (/= (bit-field ,v 30 34) 0) (/= (bit-field ,v 5 11) 0)) 1 0))
     (,+ar-pfs+ (if (or (/= (bit-field ,v 38 14) 0) (/= (bit-field ,v 58 4) 0)) 1 0))
     (,+ar-ec+ (if (/= (bit-field ,v 6 58) 0) 1 0))
     (,+ar-fpsr+ (if (/= (bit-field ,v 58 6) 0) 1 0))
     (t 0)))

(defmacro ar-read (i-form)
  `(let ((k (ar-kind ,i-form ar3)))
     (when (= k 0) (raise :illegal))
     (check-gr-target r1)
     (when (and (or (= ar3 +ar-bspstore+) (= ar3 +ar-rnat+)) (/= (bit-field (arr +ar-rsc+) 0 2) 0))
       (raise :illegal))
     (set-gr r1 (if (= k 2) 0 (arr ar3)) 0)))

(defmacro ar-write (i-form v nat)
  `(let ((k (ar-kind ,i-form ar3)) (v ,v))
     (when (= k 0) (raise :illegal))
     (when (or (= ar3 +ar-bsp+)
               (and (or (= ar3 +ar-bspstore+) (= ar3 +ar-rnat+)) (/= (bit-field (arr +ar-rsc+) 0 2) 0)))
       (raise :illegal))
     (when (= ,nat 1) (raise :nat-consumption))
     (when (= (ar-reserved-field ar3 v) 1) (raise :reserved-reg))
     (when (and (or (<= ar3 7) (= ar3 +ar-itc+) (= ar3 +ar-ruc+)) (/= (reg-field psr cpl) 0))
       (raise :privileged-reg))
     (when (= k 1)
       (cond ((= ar3 +ar-rsc+)
              ;; RSC.pl not below PSR.cpl; this model's RSE is lazy and little-endian
              (when (= (bit-at v 4) 1) (refuse +refused-big-endian+))
              (set-arr ar3 (if (< (bit-field v 2 2) (reg-field psr cpl))
                               (dpb (reg-field psr cpl) (byte 2 2) v)
                               v)))
             ((= ar3 +ar-bspstore+)
              (set-arr ar3 (logandc2 v 7))
              (set-arr +ar-bsp+ (ia64-bsp cpu)))
             (t (set-arr ar3 v))))))

(defia64 ("mov") (:r1 :ar3)
  (ar-read (c? %c :i)))
(defia64 ("mov") (:ar3 :r2)
  (ar-write (c? %c :i) (gr r2) (gnat r2)))
(defia64 ("mov") (:ar3 :imm8)
  (ar-write (c? %c :i) (wrap 64 (imm8)) 0))

;; mov r1=cpuid[r3] (M43): the model's CPUID registers (Vol. 1, 3.1.11)
(defia64 ("mov") (:r1 :cpuid_r3)
  (check-gr-target r1)
  (when (= (gnat r3) 1) (raise :nat-consumption))
  (let ((n (bit-field (gr r3) 0 8)))
    (when (> n 4) (raise :reserved-reg))
    (set-gr r1 (case n
                 (0 #x49656e69756e6547)    ; "GenuineI"
                 (1 #x000000006c65746e)    ; "ntel"
                 (2 0)
                 (3 (logior 4 (ash (model-value :cpuid-revision) 8) (ash (model-value :cpuid-model) 16)
                            (ash (model-value :cpuid-family) 24) (ash (model-value :cpuid-archrev) 32)))
                 (t (model-value :cpuid4)))
            0)))

;; the user mask, PSR{5:0} (M35, M36, M44): be, up, ac, mfl, mfh
(defmacro set-um (v)
  `(let ((v ,v))
     (when (= (bit-at v 1) 1) (refuse +refused-big-endian+))
     (set-reg psr (logior (logandc2 (reg psr) #x3e) (logand v #x3e)))))
(defia64 ("mov") (:r1 :psr.um)
  (check-gr-target r1)
  (set-gr r1 (bit-field (reg psr) 0 6) 0))
(defia64 ("mov") (:psr.um :r2)
  (when (= (gnat r2) 1) (raise :nat-consumption))
  (when (/= (bit-field (gr r2) 6 58) 0) (raise :reserved-reg))
  (set-um (gr r2)))
(defia64 ("sum") (:immu24)
  (set-um (logior (reg psr) (imm24))))
(defia64 ("rum") (:immu24)
  (set-um (logandc2 (reg psr) (imm24))))
