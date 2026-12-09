;;;; state.lisp - the IA-64 application state: the register files, the CFM and the register stack, the ALAT, control flow, exceptions, memory.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The application register state of [ITANIUM] Vol. 1, 3.1 (Figure 3-4):
;;;;
;;;;   gr nat     GR0-GR127, 64 bits, each with its NaT bit (3.1.1). GR0
;;;;              reads 0 (its NaT 0); a write to it is an Illegal
;;;;              Operation fault (Vol. 3, check_target_register), so its
;;;;              slot stays 0 (core's :zero).
;;;;   fr         FR0-FR127 in the 82-bit register format (5.1.2): bit 81
;;;;              the sign, 80-64 the biased exponent, 63-0 the
;;;;              significand. FR0 is +0.0 and FR1 +1.0; a write to either
;;;;              is an Illegal Operation fault (fp_check_target_register).
;;;;   pr         PR0-PR63 as one 64-bit word, bit n PRn; PR0 is always 1
;;;;              (3.1.2): a write to it is dropped.
;;;;   br         BR0-BR7 (3.1.3).
;;;;   ar         AR0-AR127 (3.1.8, Table 3-3): the KRs, RSC, BSP, BSPSTORE,
;;;;              RNAT, the IA-32 registers, CCV, UNAT, FPSR, ITC, RUC,
;;;;              PFS, LC, EC. What each holds and which unit reaches it is
;;;;              branch.lisp's (mov to and from an AR).
;;;;   cfm        the current frame marker (3.1.7): sof 6-0, sol 13-7, sor
;;;;              17-14 (in units of 8 registers), rrb.gr 24-18, rrb.fr
;;;;              31-25, rrb.pr 37-32.
;;;;   psr        the processor status register; the application sees its
;;;;              user mask UM (bits 5-0: be up ac mfl mfh) (3.3.2,
;;;;              Vol. 2, 3.3.2). Its other bits are a machine's: they
;;;;              stay as the machine writes them, and every instruction
;;;;              that writes them is privileged (sys.lisp).
;;;;   ip npc ri  the bundle executing, the next one, and the slot in the
;;;;              bundle (PSR.ri, 0-2) (3.1.4); exec.lisp.
;;;;   taken      1 when an instruction of the bundle took a branch: the
;;;;              bundle's later slots do not run (exec.lisp).
;;;;   lslot      the L slot (41 bits) of an MLX bundle while its X slot
;;;;              runs (movl, brl, break.x, nop.x).
;;;;
;;;; The CPUID registers (3.1.11) are the model's constants (model/*.lisp),
;;;; not state: mov r1=cpuid[r3] reads them (int.lisp).
;;;;
;;;; The register stack (frame.lisp): GR32-GR127 are the current frame's
;;;; view of the physical stacked registers (Vol. 1, 4.1; Vol. 2, 6). The
;;;; slots gr and nat 32-127 hold the frame as the instructions name it,
;;;; rotation applied; stk and stk-nat are the physical stacked registers
;;;; (the model's :stacked-regs) that hold the frames of the callers, bof
;;;; the physical index of the current frame's first register, ndirty the
;;;; number of registers below it that the RSE has not stored. A change of
;;;; the frame (br.call, br.ret, alloc, cover, rotation) writes the view
;;;; back and reads the new one (frame.lisp, IA64-SET-FRAME). The same for
;;;; the rotating FRs (FR32-FR127) and PRs (PR16-PR63), which are not
;;;; stacked: their views rotate in place.
;;;;
;;;; The ALAT (Vol. 1, 4.4.5.2): alat-tag, alat-addr and alat-size per
;;;; entry (the model's :alat-entries); a tag 0 is an empty entry, else the
;;;; register's physical identity plus one (mem.lisp). alat-next is the
;;;; entry the next allocation replaces when none is free (round robin: the
;;;; replacement policy is the implementation's).
;;;;
;;;; Control flow (docs/norm.md topic 4): the pc is the bundle's address
;;;; (16-byte aligned); a branch writes npc (the target bundle, slot 0) and
;;;; taken. pc-rel is IP-relative: (+ ip offset).
;;;;
;;;; Exceptions (topic 3): a raise leaves its code in exc and the body at
;;;; once (:exit); the step leaves ip and ri at the instruction (the
;;;; run-loop contract, docs/isa.md). The interruption's code is what
;;;; [ITANIUM] Vol. 2, 5.6 (Table 5-6, the IVA-based interruption
;;;; vectors, and the ISR codes of 8.2) names it:
;;;;
;;;;   :illegal          Illegal Operation fault (an undefined encoding, a
;;;;                     write of GR0, FR0, FR1 or a register out of the
;;;;                     frame, an alloc out of range, a missing feature)
;;;;   :privileged       Privileged Operation fault (an instruction of PL0
;;;;                     run at PL3; sys.lisp)
;;;;   :privileged-reg   Privileged Register fault (a write of a KR at PL3)
;;;;   :reserved-reg     Reserved Register/Field fault (a reserved AR or
;;;;                     CPUID register, a reserved field)
;;;;   :breakpoint       Break Instruction fault (break; iim holds the
;;;;                     immediate). A system call of the FreeBSD and Linux
;;;;                     ABIs is break 0x100000: the machine's.
;;;;   :nat-consumption  Register NaT Consumption fault (a NaT source where
;;;;                     the instruction may not defer it)
;;;;   :alignment        Unaligned Data Reference fault (:address, :access)
;;;;   :float            a Floating-point Exception fault or trap
;;;;                     (fp.lisp; isr holds the ISR code)
;;;;   :disabled-fp      Disabled Floating-point Register fault (PSR.dfl or
;;;;                     dfh set by the machine)
;;;;   :speculation      Speculative Operation fault (Vol. 2, 5.5.5; not
;;;;                     raised by an application-level model: chk.s
;;;;                     branches instead)
;;;;   :not-described    a refusal (refused says what)
;;;;
;;;; Memory (topic 8): little-endian (PSR.be = 0; a machine that sets
;;;; UM.be is refused, mem.lisp). Virtual addresses of 64 bits in 8
;;;; regions; without a machine's translation the description takes them
;;;; modulo 2^32 in core's flat space, as the other 64-bit guests of the
;;;; kit do (README.md, "The boundary").

(in-package :isa.ia64)

;; the instruction word of the decoder: the unit above the 41-bit slot (exec.lisp)
(defisa ia64 :width 44 :endian :little :state ia64
  :doc "the Intel Itanium architecture (IA-64), application level: src/isa/ia64/README.md")

(defconstant +natval+ (ash #x1FFFE 64) "NaTVal: sign 0, exponent 0x1FFFE, significand 0 ([ITANIUM] Vol. 1, 5.1.3)")
(defconstant +fr-one+ (logior (ash #xFFFF 64) (ash 1 63)) "FR1: +1.0")

;;; The build's options (files.cmake writes them, <build>/gen/ia64-options.lisp, loaded after the model):
;;;   :unaligned          :fault, every access not aligned to its size is an Unaligned Data Reference fault
;;;                       (the architecture permits it); :hardware, the accesses that the model's
;;;                       :unaligned-hardware says its chip does are done (mem.lisp)
;;;   :out-of-frame-read  :frame, a stacked register past CFM.sof reads the value it last had in the
;;;                       instructions' view (qemu-ia64's and nephrite-ia64's result); :physical, the physical
;;;                       register that the name gives above the frame (frame.lisp)
;;; Both are read when a body expands: each choice costs nothing at run time. The options file defines
;;; *IA64-OPTIONS*, a plist; a key it leaves out has the default.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun ia64-option (key)
    "the build's option KEY"
    (getf *ia64-options* key (ecase key (:unaligned :fault) (:out-of-frame-read :frame)))))

(defconstant +stk-max+ 256 "the most physical stacked registers a model may have (the arrays' size)")
(defconstant +alat-max+ 64 "the most ALAT entries a model may have")

(defstruct (ia64 (:conc-name ia64-))
  (gr (make-array 128 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (128)))
  (nat (make-array 128 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (128)))
  (fr (make-array 128 :element-type '(unsigned-byte 128) :initial-element 0)
   :type (simple-array (unsigned-byte 128) (128)))
  (pr 1 :type (unsigned-byte 64))
  (br (make-array 8 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (8)))
  (ar (make-array 128 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (128)))
  (cfm 0 :type (unsigned-byte 64))
  (psr 0 :type (unsigned-byte 64))
  (ip 0 :type (unsigned-byte 64))
  (npc 0 :type (unsigned-byte 64))
  (ri 0 :type (unsigned-byte 8))
  (taken 0 :type (unsigned-byte 8))
  (lslot 0 :type (unsigned-byte 64))
  ;; the register stack (frame.lisp)
  (stk (make-array +stk-max+ :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (256)))
  (stk-nat (make-array +stk-max+ :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (bof 0 :type (unsigned-byte 32))
  (ndirty 0 :type (unsigned-byte 32))
  ;; the ALAT (mem.lisp)
  (alat-tag (make-array +alat-max+ :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (64)))
  (alat-addr (make-array +alat-max+ :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (64)))
  (alat-size (make-array +alat-max+ :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (64)))
  (alat-next 0 :type (unsigned-byte 32))
  ;; a pending interruption
  (exc 0 :type (unsigned-byte 16))
  (ifa 0 :type (unsigned-byte 64))       ; the faulting data address
  (iim 0 :type (unsigned-byte 64))       ; break's immediate
  (isr 0 :type (unsigned-byte 64))       ; the ISR code of a floating-point exception
  (stop 0 :type (unsigned-byte 8))
  (refused 0 :type (unsigned-byte 8)))

;;; pending interruptions (ia64-exc): the description's own numbers
(defconstant +exc-illegal+ 1)
(defconstant +exc-privileged+ 2)
(defconstant +exc-privileged-reg+ 3)
(defconstant +exc-reserved-reg+ 4)
(defconstant +exc-break+ 5)
(defconstant +exc-nat+ 6)
(defconstant +exc-unaligned-load+ 7)
(defconstant +exc-unaligned-store+ 8)
(defconstant +exc-fp-fault+ 9)
(defconstant +exc-fp-trap+ 10)
(defconstant +exc-disabled-fp+ 11)
(defconstant +exc-speculation+ 12)
(defconstant +exc-refused+ #x100)

;;; what a refusal names (ia64-refused)
(defconstant +refused-undescribed+ 1)  ; an encoding of the table without semantics (exec.lisp)
(defconstant +refused-big-endian+ 2)   ; an access with PSR.be set (mem.lisp)
(defconstant +refused-system+ 3)       ; a system instruction of a machine (sys.lisp)
(defconstant +refused-ia32+ 4)         ; br.ia / the IA-32 instruction set (branch.lisp)
(defconstant +refused-rse+ 5)          ; an RSE state the model does not hold (frame.lisp)

;;; the application registers (Vol. 1, Table 3-3)
(defconstant +ar-kr0+ 0)
(defconstant +ar-rsc+ 16)
(defconstant +ar-bsp+ 17)
(defconstant +ar-bspstore+ 18)
(defconstant +ar-rnat+ 19)
(defconstant +ar-fcr+ 21)
(defconstant +ar-eflag+ 24)
(defconstant +ar-csd+ 25)
(defconstant +ar-ssd+ 26)
(defconstant +ar-cflg+ 27)
(defconstant +ar-fsr+ 28)
(defconstant +ar-fir+ 29)
(defconstant +ar-fdr+ 30)
(defconstant +ar-ccv+ 32)
(defconstant +ar-unat+ 36)
(defconstant +ar-fpsr+ 40)
(defconstant +ar-itc+ 44)
(defconstant +ar-ruc+ 45)
(defconstant +ar-pfs+ 64)
(defconstant +ar-lc+ 65)
(defconstant +ar-ec+ 66)

;;; ---- registers -------------------------------------------------------------------
;;;
;;; docs/norm.md, topics 1 and 2. CFM's fields (Vol. 1, Figure 3-11); PFS's
;;; (Figure 3-12: pfm 37-0, pec 57-52, ppl 63-62); RSC's (Figure 3-13: mode
;;; 1-0, pl 3-2, be 4, loadrs 29-16); FPSR's (5.2: traps 5-0, sf0-sf3 of 13
;;; bits from 6); PSR's user mask (Vol. 2, Table 3-2: be 1, up 2, ac 3, mfl
;;; 4, mfh 5).

(defregs ia64
  (gr :count 128 :width 64 :zero 0 :role :gpr)
  (nat :count 128 :width 1 :storage 8 :zero 0)
  (fr :count 128 :width 82 :storage 128 :role :fpr)
  (pr :width 64)
  (br :count 8 :width 64)
  (ar :count 128 :width 64)
  (cfm :width 64 :fields ((sof 0 7) (sol 7 7) (sor 14 4) (rrbgr 18 7) (rrbfr 25 7) (rrbpr 32 6)))
  (psr :width 64 :fields ((be 1) (up 2) (ac 3) (mfl 4) (mfh 5) (ic 13) (i 14) (dfl 18) (dfh 19)
                          (cpl 32 2) (is 34) (ri 41 2)))
  (lslot :width 41 :storage 64))

;;; ---- control flow ------------------------------------------------------------------

(defcontrol ia64 :pc (ia64-ip cpu) :npc (ia64-npc cpu) :addr-width 64 :align 16 :insn-bytes 16 :rel-base :pc)

;; a taken branch to TARGET: the bundle's later slots do not run (exec.lisp)
(defmacro br-taken (target)
  `(progn (branch-to ,target) (setf (ia64-taken cpu) 1) nil))

;;; ---- exceptions --------------------------------------------------------------------

(defexceptions ia64 :place (ia64-exc cpu)
  :record ((:address (ia64-ifa cpu) 64))
  :exit (return-from ia64-sem 0)
  :kinds ((:illegal +exc-illegal+) (:privileged +exc-privileged+) (:privileged-reg +exc-privileged-reg+)
          (:reserved-reg +exc-reserved-reg+) (:breakpoint +exc-break+) (:nat-consumption +exc-nat+)
          (:alignment (:load +exc-unaligned-load+) (:store +exc-unaligned-store+))
          (:float (:fault +exc-fp-fault+) (:trap +exc-fp-trap+))
          (:disabled-fp +exc-disabled-fp+) (:speculation +exc-speculation+)
          (:not-described +exc-refused+)))

;; refuse what is not described yet: WHAT (a +refused-...+) recorded, the
;; step stops; never a silent wrong result (CLAUDE.md)
(defmacro refuse (what)
  `(progn (setf (ia64-refused cpu) ,what) (raise :not-described)))

;;; ---- memory ------------------------------------------------------------------------

(defmem ia64 :order :le :addr-width 64)
