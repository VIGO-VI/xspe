;;;; state.lisp - the Hexagon state: registers, the packet in flight, exceptions, memory.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One state for every model [HEXV73PRM] 2, [QEMUHEX] hex_regs.h:
;;;;
;;;;   r        R0-R31; R29 is SP, R30 FP, R31 LR. A pair Rdd is R(d+1):R(d)
;;;;   p        P0-P3, 8 bits each
;;;;   c        the control registers C0-C31 by number: SA0 LC0 SA1 LC1 (0-3),
;;;;            M0 M1 (6, 7), USR (8), UGP (10), GP (11), CS0 CS1 (12, 13),
;;;;            UPCYCLELO/HI (14, 15), FRAMELIMIT FRAMEKEY (16, 17),
;;;;            PKTCOUNTLO/HI (18, 19), UTIMERLO/HI (30, 31). C4 (P3:0) and C9
;;;;            (PC) are views: their slots are p and pc (ctrl.lisp)
;;;;   g s      the guest (G0-G31) and system (S0-S127) registers of the
;;;;            system mode, which is described later (README.md, "Next"):
;;;;            held so that the state is the whole machine's
;;;;   pc       the packet executing; npc the next one
;;;;
;;;; The packet in flight (packet.lisp). Every instruction of a packet reads
;;;; the registers as they were before the packet, and its writes wait
;;;; until the whole packet has run [HEXV73PRM] 3.3.1, [QEMUHEX] (the
;;;; register and predicate logs). So a write goes
;;;; to a log, and the packet's commit applies the logs:
;;;;
;;;;   rnew rmask      the GPRs written and their new values (a .new operand
;;;;                   reads rnew)
;;;;   pnew pmask      the predicates written; two writes of one predicate in
;;;;                   a packet are ANDed (the auto-AND rule)
;;;;   cnew cmask      the control registers written (by number)
;;;;   usrnew usrw     USR as the packet's writes leave it (fSET_OVERFLOW's
;;;;                   sticky OVF, fSET_LPCFG), copied from c[8] at the start
;;;;   staddr stsize stval ston   the stores, one per slot (0 and 1); the
;;;;                   commit stores slot 1's before slot 0's
;;;;   taken target    the first change of flow the packet takes
;;;;   pkt-pc pkt-bytes   the packet's address and size (fREAD_PC, fREAD_NPC)
;;;;
;;;; The instruction in flight: ext extv (its constant extender, which an
;;;; A4_ext word before it gives), slot, nreg (the register a .new operand
;;;; names), part1 (1: the compare half of a compare-and-jump runs).
;;;;
;;;; The packet's instructions (pk-*), up to 12: four words of up to two
;;;; instructions each (a duplex), an endloop, the copies of the
;;;; compare-and-jumps (packet.lisp). kind 0 a 32-bit instruction, 1 a
;;;; sub-instruction, 2 an endloop (word 0, 1 or 2: endloop0, endloop1,
;;;; endloop01). An extender is not an entry: its value is the next one's
;;;; ext, with extv 1.
;;;;
;;;; Exceptions (docs/norm.md, topic 3): a body raises by kind, and the code
;;;; is left in exc for the step. A packet that raises commits nothing: the
;;;; logs are dropped, pc stays at the packet (packet.lisp).

(in-package :isa.hexagon)

;;; HVX (hvx.lisp): every vector register, predicate and their packet copies
;;; in one array of words, vbuf. A vector takes 32 words (128 bytes, the
;;; longest length of a model), a predicate 4; a model with 64-byte vectors
;;; uses the first 16 and 2. Bases (word indexes):
;;;
;;;   +vb-arch+     V0-V31 as committed
;;;   +vb-future+   V0-V31 as the packet writes them (vmask: which)
;;;   +vb-tmp+      V0-V31 as a .tmp load gives them (vtmp: which), never committed
;;;   +vb-scratch+  the semantics' vector locals, then the two vector stores' data
;;;   +qb-arch+ +qb-future+ +qb-scratch+   Q0-Q3 the same (qmask), then the stores' byte masks
;;;   +vb-gtmp+     a gather's vtmp (vtcm.lisp)
;;;   +qb-vtcm+ +vb-vtcm+   the gathers' and scatters' byte log: which bytes, the scatter's data
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defconstant +vb-arch+ 0)
  (defconstant +vb-future+ 1024)
  (defconstant +vb-tmp+ 2048)
  (defconstant +vb-scratch+ 3072)
  (defconstant +vb-nscratch+ 6)           ; the locals; scratch 6 and 7 are the stores of slots 0 and 1
  (defconstant +qb-arch+ 3328)
  (defconstant +qb-future+ 3344)
  (defconstant +qb-scratch+ 3360)         ; scratch 0 and 1: the stores' masks
  (defconstant +vb-gtmp+ 3376)
  (defconstant +qb-vtcm+ 3408)
  (defconstant +vb-vtcm+ 3412)
  (defconstant +vb-words+ 3444))

(defmacro u32-array (n) `(make-array ,n :element-type '(unsigned-byte 32) :initial-element 0))
(defmacro u8-array (n) `(make-array ,n :element-type '(unsigned-byte 8) :initial-element 0))

(defstruct (hexagon (:conc-name hex-))
  (r (u32-array 32) :type (simple-array (unsigned-byte 32) (32)))
  (p (u8-array 4) :type (simple-array (unsigned-byte 8) (4)))
  (c (u32-array 32) :type (simple-array (unsigned-byte 32) (32)))
  (g (u32-array 32) :type (simple-array (unsigned-byte 32) (32)))
  (s (u32-array 128) :type (simple-array (unsigned-byte 32) (128)))
  (pc 0 :type (unsigned-byte 32))
  (npc 0 :type (unsigned-byte 32))
  ;; HVX (hvx.lisp)
  (vbuf (u32-array 3444) :type (simple-array (unsigned-byte 32) (3444)))
  ;; qfloat's extension bits from V79 (qfloat.lisp): 4 bits for each word of vbuf (its low 4 bits; a
  ;; vector's 32 words hold 128 bits: a qf32 element's LREQ, or two qf16 elements' LR each)
  (vext (u8-array 3444) :type (simple-array (unsigned-byte 8) (3444)))
  (vmask 0 :type (unsigned-byte 32))      ; the vectors the packet writes (in future)
  (vsel 0 :type (unsigned-byte 32))       ; those a .cur load wrote: the packet's readers read future
  (vtmp 0 :type (unsigned-byte 32))       ; those a .tmp load wrote: the packet's readers read tmp
  (qmask 0 :type (unsigned-byte 8))
  (vst-on (u8-array 2) :type (simple-array (unsigned-byte 8) (2)))   ; a vector store per slot
  (vst-pa (u32-array 2) :type (simple-array (unsigned-byte 32) (2)))  ; its first byte's physical address
  (vst-pa2 (u32-array 2) :type (simple-array (unsigned-byte 32) (2))) ; the address of byte vst-cut
  (vst-cut (make-array 2 :element-type '(unsigned-byte 16) :initial-element 0)   ; its address's offset in its page
   :type (simple-array (unsigned-byte 16) (2)))
  (vtcm-on 0 :type (unsigned-byte 8))     ; a scatter in the packet (vtcm.lisp): its log is written at the commit
  (vtcm-op 0 :type (unsigned-byte 8))     ; 0 a scatter, 2 or 4 a scatter-add of halves or words
  (vtcm-pa (u32-array 128) :type (simple-array (unsigned-byte 32) (128)))  ; the log's bytes' physical addresses
  ;; the packet in flight
  (rnew (u32-array 32) :type (simple-array (unsigned-byte 32) (32)))
  (rmask 0 :type (unsigned-byte 32))
  (pnew (u8-array 4) :type (simple-array (unsigned-byte 8) (4)))
  (pmask 0 :type (unsigned-byte 8))
  (cnew (u32-array 32) :type (simple-array (unsigned-byte 32) (32)))
  (cmask 0 :type (unsigned-byte 32))
  (usrnew 0 :type (unsigned-byte 32))
  (usrw 0 :type (unsigned-byte 8))
  (staddr (u32-array 2) :type (simple-array (unsigned-byte 32) (2)))
  (stsize (u8-array 2) :type (simple-array (unsigned-byte 8) (2)))
  (stval (make-array 2 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (2)))
  (ston (u8-array 2) :type (simple-array (unsigned-byte 8) (2)))
  (taken 0 :type (unsigned-byte 8))
  (target 0 :type (unsigned-byte 32))
  (pkt-pc 0 :type (unsigned-byte 32))
  (pkt-bytes 0 :type (unsigned-byte 8))
  ;; the instruction in flight
  (ext 0 :type (unsigned-byte 32))
  (extv 0 :type (unsigned-byte 8))
  (slot 0 :type (unsigned-byte 8))
  (nreg 0 :type (unsigned-byte 8))
  (part1 0 :type (unsigned-byte 8))
  ;; the packet's instructions
  (pk-n 0 :type (unsigned-byte 8))
  (pk-kind (u8-array 12) :type (simple-array (unsigned-byte 8) (12)))
  (pk-word (u32-array 12) :type (simple-array (unsigned-byte 32) (12)))
  (pk-idx (make-array 12 :element-type '(signed-byte 16) :initial-element 0)
   :type (simple-array (signed-byte 16) (12)))
  (pk-slot (u8-array 12) :type (simple-array (unsigned-byte 8) (12)))
  (pk-extv (u8-array 12) :type (simple-array (unsigned-byte 8) (12)))
  (pk-ext (u32-array 12) :type (simple-array (unsigned-byte 32) (12)))
  (pk-nreg (u8-array 12) :type (simple-array (unsigned-byte 8) (12)))
  (pk-part1 (u8-array 12) :type (simple-array (unsigned-byte 8) (12)))
  ;; system mode (sys.lisp): 0 the user level alone (an exception stops
  ;; the run), 1 the whole thread (events delivered, the MMU, interrupts)
  (sysmode 0 :type (unsigned-byte 8))
  (semi 0 :type (unsigned-byte 8))         ; 1: trap0(#0) stops (6) for the machine's semihosting first
  (fpop 0 :type (unsigned-byte 8))         ; the packet has a floating-point operation (fp.lisp)
  (snew (u32-array 128) :type (simple-array (unsigned-byte 32) (128)))
  (smask (make-array 2 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (2)))
  (gnew (u32-array 32) :type (simple-array (unsigned-byte 32) (32)))
  (gmask 0 :type (unsigned-byte 32))
  (tlb (make-array 256 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (256)))
  (tlbn 128 :type (unsigned-byte 16))       ; the TLB's entries (the machine's)
  (event 0 :type (unsigned-byte 8))         ; the event of a pending exception (sys.lisp)
  (badva 0 :type (unsigned-byte 32))        ; its address, for BADVA
  (badslot 0 :type (unsigned-byte 8))       ; its slot
  ;; requests to the machine of a thread's instruction: start(), resume(), nmi()
  (startmask 0 :type (unsigned-byte 32))
  (resumemask 0 :type (unsigned-byte 32))
  (nmimask 0 :type (unsigned-byte 32))
  ;; a load-locked's reservation (memw_locked, memd_locked)
  (resv-addr 0 :type (unsigned-byte 32))
  (resv-on 0 :type (unsigned-byte 8))
  ;; exceptions and the run
  (exc 0 :type (unsigned-byte 16))
  (rprev 0 :type (unsigned-byte 32))      ; the GPRs written before the running instruction
  (faddr 0 :type (unsigned-byte 32))
  (trapno 0 :type (unsigned-byte 32))
  (stop 0 :type (unsigned-byte 8))
  (refused 0 :type (unsigned-byte 8))
  (refused-insn -1 :type (signed-byte 32))
  (packets 0 :type (unsigned-byte 64)))

;;; pending exceptions (hex-exc): the cause code of the V73 PRM's Table
;;; 8-15 [HEXV73PRM] 8.10 (SSR[7:0] in system mode), or, for the traps and a
;;; refusal, the description's own numbers above #xFF. The machine (system
;;; mode) delivers them.
(defconstant +exc-illegal+ #x15)          ; an invalid packet or encoding
(defconstant +exc-privileged+ #x1B)       ; a supervisor instruction in User or Guest mode
(defconstant +exc-write-conflict+ #x1D)   ; two writes of one general register in a packet (3.3.5)
(defconstant +exc-pc-misaligned+ #x1E)    ; a packet at a pc not word-aligned (3.3.7)
(defconstant +exc-misaligned-load+ #x20)  ; a misaligned load
(defconstant +exc-misaligned-store+ #x21) ; a misaligned store
(defconstant +exc-stack-limit+ #x27)      ; allocframe below FRAMELIMIT (7.3.1)
(defconstant +exc-trap0+ #x108)           ; trap0(#u8) (the number in trapno); QEMU's event 8
(defconstant +exc-trap1+ #x109)           ; trap1(#u8); QEMU's event 9
(defconstant +exc-refused+ #x100)         ; not described yet: the step stops (hex-refused says what)
(defconstant +exc-guest-privileged+ #x1A) ; a guest instruction in User mode
(defconstant +exc-fetch-no-x+ #x11)       ; fetch from a page without X
(defconstant +exc-fetch-no-u+ #x12)       ; User fetch from a page without U
(defconstant +exc-no-read+ #x22)          ; read of a page without R
(defconstant +exc-no-write+ #x23)         ; write of a page without W
(defconstant +exc-no-uread+ #x24)         ; User read of a page without U
(defconstant +exc-no-uwrite+ #x25)        ; User write of a page without U
(defconstant +exc-tlbmiss-x+ #x60)        ; fetch, no TLB entry
(defconstant +exc-tlbmiss-x2+ #x61)       ; fetch of a packet's second page, no TLB entry
(defconstant +exc-tlbmiss-r+ #x70)        ; read, no TLB entry
(defconstant +exc-tlbmiss-w+ #x71)        ; write, no TLB entry
(defconstant +exc-fp+ #xBF)               ; a floating-point trap (fp.lisp)
(defconstant +exc-no-coproc+ #x16)        ; an HVX packet in system mode with SSR.XE clear (hvx.lisp)

;;; what a refusal names (hex-refused), each a thing not described yet
(defconstant +refused-semantics+ 1)       ; an instruction whose semantics the description cannot read yet
(defconstant +refused-hvx+ 2)             ; an HVX instruction (README.md, "Next")
(defconstant +refused-system+ 3)          ; a system-mode instruction or register (README.md, "Next")
(defconstant +refused-float+ 4)           ; a floating-point instruction not described yet

;;; ---- registers -------------------------------------------------------------------
;;;
;;; docs/norm.md, topics 1 and 2. USR's fields [QEMUHEX] reg_fields_def.h.inc:
;;; OVF 0, the FP flags 5-1, LPCFG 9-8, FPDAZ 17, FPRND 23-22, FPSAT 24, the FP
;;; enables 29-25.

(defregs hexagon
  (r :count 32 :width 32 :role :gpr :slot hex-r)
  (p :count 4 :width 8 :slot hex-p)
  (c :count 32 :width 32 :slot hex-c)
  (g :count 32 :width 32 :slot hex-g)
  (s :count 128 :width 32 :slot hex-s))

;; the control registers by number [QEMUHEX] hex_regs.h (HEX_REG_SA0 = 32 is C0)
(defconstant +c-sa0+ 0)
(defconstant +c-lc0+ 1)
(defconstant +c-sa1+ 2)
(defconstant +c-lc1+ 3)
(defconstant +c-p3-0+ 4)
(defconstant +c-m0+ 6)
(defconstant +c-m1+ 7)
(defconstant +c-usr+ 8)
(defconstant +c-pc+ 9)
(defconstant +c-ugp+ 10)
(defconstant +c-gp+ 11)
(defconstant +c-cs0+ 12)
(defconstant +c-cs1+ 13)
(defconstant +c-upcyclelo+ 14)
(defconstant +c-upcyclehi+ 15)
(defconstant +c-framelimit+ 16)
(defconstant +c-framekey+ 17)
(defconstant +c-pktcountlo+ 18)
(defconstant +c-pktcounthi+ 19)
(defconstant +c-utimerlo+ 30)
(defconstant +c-utimerhi+ 31)

;; USR's fields: (position width)
(defconstant +usr-ovf+ 0)
(defconstant +usr-lpcfg+ 8)

;;; ---- control flow ------------------------------------------------------------------
;;;
;;; docs/norm.md, topic 4: no delay slot. A packet is 4 to 16 bytes
;;; (:insn-bytes :variable): the step sets npc to the packet after it, and
;;; a change of flow the packet takes replaces it at the commit.

(defcontrol hexagon :pc (hex-pc cpu) :npc (hex-npc cpu) :addr-width 32 :insn-bytes :variable :rel-base :pc)

;;; ---- exceptions --------------------------------------------------------------------

(defexceptions hexagon :place (hex-exc cpu)
  :record ((:address (hex-faddr cpu) 32))
  :exit (return-from hex-sem 0)
  :kinds ((:illegal +exc-illegal+)
          (:alignment (:fetch +exc-pc-misaligned+) (:load +exc-misaligned-load+) (:store +exc-misaligned-store+))
          (:write-conflict +exc-write-conflict+) (:stack-limit +exc-stack-limit+)
          (:guest-privileged +exc-guest-privileged+)
          (:syscall +exc-trap0+) (:trap +exc-trap1+) (:privileged +exc-privileged+)
          (:not-described +exc-refused+)))

;; refuse what is not described yet: WHAT (a +refused-...+) recorded, the
;; step stops; never a silent wrong result (CLAUDE.md)
(defmacro refuse (what)
  `(progn (setf (hex-refused cpu) ,what) (raise :not-described)))

;;; ---- memory ------------------------------------------------------------------------
;;;
;;; docs/norm.md, topic 8: little-endian, 32-bit addresses [HEXV73PRM]
;;; 5.1. A misaligned access raises 0x20 or 0x21 ([HEXV73PRM] 8.10,
;;; [QEMUHEX] MO_ALIGN in its loads and stores).

(defmem hexagon :order :le :addr-width 32)

;; a packet's word at the physical address PA: memory, never a machine's device, also in a build
;; with the bus (bus.lisp): no device of a machine here holds code, and the fetch, a few words a
;; packet, then pays no bus call. QEMU executes from an I/O region by reading it; a program that
;; jumps into a device's registers runs what memory holds there instead (*unverified*: none known)
(defmacro hex-fetch32 (pa) `(mem-read 32 (host-ea ,pa) :le))
