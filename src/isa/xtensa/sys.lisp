;;;; sys.lisp - Xtensa system instructions: the special registers (RSR, WSR, XSR), synchronization, the exception and interrupt returns, and the refusals of the options not described.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [XTISA] 5.3 (the special registers, their numbers and options), 4.4
;;;; (the Exception, Interrupt and High-Priority Interrupt Options), 6 (the
;;;; instruction pages). The numbers agree with [QEMUXT] cpu.h.
;;;;
;;;; A special register is three instructions, RSR.x, WSR.x and XSR.x at
;;;; their 8-bit number sr (RSR format: op2 0, 1, 6 and op1 3, 3, 1). A
;;;; register of an option the configuration does not have is no
;;;; instruction (an illegal instruction exception, exec.lisp); one of an
;;;; option that is configured but not described yet (the model's
;;;; :undescribed) is refused, so a program that needs it stops with its
;;;; name and never gets a wrong value. The registers 64 and above are
;;;; privileged [XTISA] 5.3.
;;;;
;;;; What a write keeps [XTISA] 5.3 and [QEMUXT] translate.c: SAR 6 bits,
;;;; BR 16, ACCHI 8 (read back sign-extended), WINDOWBASE moves the window,
;;;; WINDOWSTART NAREG/4 bits, PS the fields INTLEVEL EXCM UM OWB CALLINC
;;;; WOE and, with the rings, RING (translate_wsr_ps). INTSET sets only the
;;;; software interrupts' bits; INTCLEAR clears the software and the edge-
;;;; triggered interrupts' bits [XTISA] 4.4.4.2. RSR.INTERRUPT reads the
;;;; pending bits; it has no XSR.

(in-package :isa.xtensa)

;;; ---- special registers -----------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun xt-level-p (l)
    "does the configuration have the interrupt level L (2 to 7) and its EPC, EPS and EXCSAVE?"
    (and (xt-model-has :high-priority-interrupt)
         (or (<= l (xt-prop :nlevels)) (= l (xt-prop :nmi-level)))))

  (defun xt-sr-name (prefix name)
    (intern (format nil "~A.~A" prefix (string-upcase name)) :isa.xtensa))

  (defun xt-indexed (prefix i)
    "the symbol PREFIX followed by I: EPC2"
    (intern (format nil "~A~D" prefix i) :isa.xtensa)))

;; the bits of the levels 2 to 7 the configuration has
(defmacro levels-mask () (loop for l from 2 to 7 when (xt-level-p l) sum (ash 1 l)))
;; the INTERRUPT bits WSR.INTSET writes, and those WSR.INTCLEAR clears
(defmacro software-mask () (xt-type-mask :software))
(defmacro clearable-mask () (xt-type-mask :software :edge))

;; RSR.NAME, WSR.NAME and XSR.NAME of special register NUM. READ is its
;; value, WRITE a form of v that writes it. FEATURE: the option it needs;
;; UNDESCRIBED: the option whose being configured but not described makes
;; it a refusal; RSR WSR XSR nil: no such instruction
(defmacro defsr (name num &key feature undescribed (read `(reg ,name)) (write `(set-reg ,name v))
                              (rsr t) (wsr t) (xsr t))
  (let* ((there (cond ((and undescribed (xt-undescribed-p undescribed)) :refused)
                      ((and undescribed (null feature)) nil)
                      ((or (null feature) (xt-model-has feature)) t)))
         (priv (if (>= num 64) '((:privileged)) nil))
         (lname (string-downcase (symbol-name name))))
    (flet ((insn (prefix op2 op1 body)
             (let ((n (xt-sr-name prefix name)))
               `(defxt ,n (:rsr ,op2 ,op1 ,num tt 0) (:asm ,(format nil "~(~A~).~A" prefix lname) tt)
                  (:doc ,(format nil "~A.~:@(~A~) at (special register ~D)" prefix name num)) ,@priv (:ar tt)
                  ,(if (eq there :refused) `(refuse +refused-sr+) body)))))
      (when there
        `(progn
           ,@(when rsr (list (insn "RSR" 0 3 `(set-reg ar tt ,read))))
           ,@(when wsr (list (insn "WSR" 1 3 `(let ((v (reg ar tt))) ,write))))
           ,@(when xsr (list (insn "XSR" 6 1 `(let ((v (reg ar tt))) (set-reg ar tt ,read) ,write)))))))))

(defsr lbeg 0 :feature :loop)
(defsr lend 1 :feature :loop)
(defsr lcount 2 :feature :loop)
(defsr sar 3 :write (set-reg sar (wrap 6 v)))
(defsr br 4 :feature :boolean :write (set-reg br (wrap 16 v)))
(defsr litbase 5 :undescribed :extended-l32r)
(defsr scompare1 12 :feature :s32c1i)
(defsr acclo 16 :feature :mac16)
(defsr acchi 17 :feature :mac16 :write (set-reg acchi (wrap 32 (sext 8 v))))
(defsr m0 32 :feature :mac16 :read (reg m 0) :write (set-reg m 0 v))
(defsr m1 33 :feature :mac16 :read (reg m 1) :write (set-reg m 1 v))
(defsr m2 34 :feature :mac16 :read (reg m 2) :write (set-reg m 2 v))
(defsr m3 35 :feature :mac16 :read (reg m 3) :write (set-reg m 3 v))
;; XSR.WINDOWBASE: at gets the old WindowBase in the old window, then the
;; window moves (the view's write-back keeps at's new value)
(defsr windowbase 72 :feature :windowed :write (xtensa-rotate cpu (wb-wrap v)))
(defsr windowstart 73 :feature :windowed :write (set-reg windowstart (wrap (nquad) v)))
(defsr ptevaddr 83 :undescribed :mmu)
(defsr rasid 90 :undescribed :mmu)
(defsr itlbcfg 91 :undescribed :mmu)
(defsr dtlbcfg 92 :undescribed :mmu)
(defsr ibreakenable 96 :undescribed :debug)
(defsr memctl 97 :undescribed :dcache)
(defsr ddr 104 :undescribed :debug)
(defsr ibreaka0 128 :undescribed :debug)
(defsr ibreaka1 129 :undescribed :debug)
(defsr dbreaka0 144 :undescribed :debug)
(defsr dbreaka1 145 :undescribed :debug)
(defsr dbreakc0 160 :undescribed :debug)
(defsr dbreakc1 161 :undescribed :debug)
(defsr configid0 176 :undescribed :prid)
(defsr epc1 177 :feature :exception :read (reg epc 1) :write (set-reg epc 1 v))
(defsr depc 192 :feature :depc)
(defsr configid1 208 :undescribed :prid)
(defsr excsave1 209 :feature :exception :read (reg excsave 1) :write (set-reg excsave 1 v))
(defsr cpenable 224 :undescribed :coprocessor)
(defsr interrupt 226 :feature :interrupt :xsr nil :wsr nil)
(defsr intset 226 :feature :interrupt :rsr nil :xsr nil
  :write (set-reg interrupt (logior (reg interrupt) (logand v (software-mask)))))
(defsr intclear 227 :feature :interrupt :rsr nil :xsr nil
  :write (set-reg interrupt (logandc2 (reg interrupt) (logand v (clearable-mask)))))
(defsr intenable 228 :feature :interrupt)
(defsr ps 230 :feature :exception :write (set-reg ps (logand v (ps-mask))))
(defsr vecbase 231 :feature :relocatable-vector)
(defsr exccause 232 :feature :exception)
(defsr debugcause 233 :undescribed :debug :wsr nil :xsr nil)
(defsr ccount 234 :undescribed :timer)
(defsr prid 235 :undescribed :prid :wsr nil :xsr nil)
(defsr icount 236 :undescribed :debug)
(defsr icountlevel 237 :undescribed :debug)
(defsr excvaddr 238 :feature :exception)

;; the levels' EPC, EPS and EXCSAVE, the timers' CCOMPARE, MISC0-MISC3
(defmacro defsr-levels ()
  `(progn
     ,@(loop for l from 2 to 7 when (xt-level-p l)
             append `((defsr ,(xt-indexed "EPC" l) ,(+ 176 l) :read (reg epc ,l) :write (set-reg epc ,l v))
                      (defsr ,(xt-indexed "EPS" l) ,(+ 192 l) :read (reg eps ,l) :write (set-reg eps ,l v))
                      (defsr ,(xt-indexed "EXCSAVE" l) ,(+ 208 l) :read (reg excsave ,l)
                        :write (set-reg excsave ,l v))))
     ,@(loop for i below (xt-prop :ntimers)
             collect `(defsr ,(xt-indexed "CCOMPARE" i) ,(+ 240 i) :undescribed :timer))
     ,@(when (xt-model-has :misc-sr)
         (loop for i below (xt-prop :nmisc)
               collect `(defsr ,(xt-indexed "MISC" i) ,(+ 244 i) :read (reg misc ,i) :write (set-reg misc ,i v))))))
(defsr-levels)

;;; ---- synchronization and no-operations [XTISA] 6 ----------------------------------
;;;
;;; One processor and no cache are described: each barrier waits for
;;; nothing (exec.lisp completes an instruction before the next).

(defmacro defnop (name t-field doc &rest opts)
  `(defxt ,name (:rrr 0 0 2 0 ,t-field 0) (:asm ,(string-downcase (symbol-name name))) (:doc ,doc) ,@opts nil))
(defnop isync 0 "ISYNC: instruction fetch synchronize")
(defnop rsync 1 "RSYNC: register read synchronize")
(defnop esync 2 "ESYNC: execute synchronize")
(defnop dsync 3 "DSYNC: load and store synchronize")
(defnop excw 8 "EXCW: exception wait" (:feature :exception))
(defnop memw 12 "MEMW: memory wait")
(defnop extw 13 "EXTW: external wait")
(defnop nop 15 "NOP")
(defxt nop.n (:rrrn 15 0 3 13) (:asm "nop.n") (:doc "NOP.N") (:feature :density) nil)

;;; ---- exceptions and their returns [XTISA] 4.4.1, 6 --------------------------------

(defxt ill (:callx 0 0 0 0 0 0 0) (:asm "ill") (:doc "ILL: an illegal instruction exception")
  (raise :illegal))
(defxt ill.n (:rrrn 15 0 6 13) (:asm "ill.n") (:doc "ILL.N") (:feature :density)
  (raise :illegal))
(defxt syscall (:rrr 0 0 5 0 0 0) (:asm "syscall") (:doc "SYSCALL: a system call exception")
  (:feature :exception)
  (raise :syscall))

;; RFE: PS.EXCM <- 0, to EPC1 [XTISA] 6, RFE
(defxt rfe (:rrr 0 0 3 0 0 0) (:asm "rfe") (:doc "RFE: return from exception") (:feature :exception) (:privileged)
  (set-reg-field ps excm 0)
  (jump (reg epc 1)))
;; RFDE: to DEPC [XTISA] 6, RFDE
(defxt rfde (:rrr 0 0 3 2 0 0) (:asm "rfde") (:doc "RFDE: return from a double exception") (:feature :depc)
  (:privileged)
  (jump (reg depc)))
;; RFWO, RFWU: the window handlers' returns [XTISA] 6, RFWO: PS.EXCM <- 0,
;; WindowStart[WindowBase] <- 0 (RFWO) or 1 (RFWU), WindowBase <- PS.OWB,
;; to EPC1
(defmacro defrfw (name s bit)
  `(defxt ,name (:rrr 0 0 3 ,s 0 0) (:asm ,(string-downcase (symbol-name name)))
     (:doc ,(format nil "~:@(~A~): return from a window ~:[overflow~;underflow~]" name (= bit 1)))
     (:feature :windowed) (:privileged)
     (let ((to (reg epc 1)))
       (set-reg windowstart (dpb ,bit (byte 1 (reg windowbase)) (reg windowstart)))
       (set-reg-field ps excm 0)
       (xtensa-rotate cpu (ps-field owb))
       (jump to))))
(defrfw rfwo 4 0)
(defrfw rfwu 5 1)

;; RFI level: PS <- EPS[level], to EPC[level], for a level 2 to 7 that the
;; configuration has [XTISA] 6, RFI; another level is an illegal instruction
(defxt rfi (:rrr 0 0 3 level 1 0) (:asm "rfi" level) (:doc "RFI level: return from a high-priority interrupt")
  (:feature :high-priority-interrupt) (:privileged)
  (if (= 0 (logand (ash 1 level) (levels-mask)))
      (raise :illegal)
      (let ((to (reg epc level)))
        (set-reg ps (logand (reg eps level) (ps-mask)))
        (jump to))))

;; RSIL at, level: at <- PS, PS.INTLEVEL <- level [XTISA] 6, RSIL
(defxt rsil (:rrr 0 0 6 level tt 0) (:asm "rsil" tt level) (:doc "RSIL at, level") (:feature :interrupt)
  (:privileged) (:ar tt)
  (let ((old (reg ps)))
    (set-reg-field ps intlevel level)
    (set-reg ar tt old)))
;; WAITI level: PS.INTLEVEL <- level, then the processor waits for an
;; interrupt (exec.lisp: stop 1)
(defxt waiti (:rrr 0 0 7 level 0 0) (:asm "waiti" level) (:doc "WAITI level") (:feature :interrupt) (:privileged)
  (set-reg-field ps intlevel level)
  (setf (xtensa-stop cpu) 1)
  nil)

;;; ---- the options configured but not described: refused -----------------------------
;;;
;;; Each group below is an instruction when the model lists its option in
;;; :undescribed: it refuses (state.lisp, REFUSE), the step stops, and the
;;; machine reports what was refused. In a configuration without the
;;; option the words are illegal instructions.

(defmacro defrefused (option &rest names-and-specs)
  (when (xt-undescribed-p option)
    `(progn
       ,@(loop for (name spec) in names-and-specs
               collect `(defxt ,name ,spec (:doc ,(format nil "~(~A~): the option ~(~A~) is not described" name option))
                          (refuse +refused-option+))))))

;; the Debug Option: BREAK s, t and BREAK.N s [XTISA] 4.7.6
(defrefused :debug (break (:rrr 0 0 4 ss tt 0)) (break.n (:rrrn 15 ss 2 13)))
;; the External Registers: RER and WER [XTISA] 6, RER
(defrefused :extern-regs (rer (:rrr 4 0 6 ss tt 0)) (wer (:rrr 4 0 7 ss tt 0)))
;; the Thread Pointer Option's user register 231 [XTISA] 4.7.7
(defrefused :threadptr (rur.threadptr (:rrr 14 3 rr 14 7 0)) (wur.threadptr (:rrr 15 3 14 7 tt 0)))
;; the MMU Option's TLB instructions (op2 5) [XTISA] 4.6.5
(defrefused :mmu (tlb (:rrr 5 0 rr ss tt 0)))
;; the cache options' instructions: CACHE (op0 2, r 7) and IMP (op1 1, op2 15)
(defrefused :dcache (cache (:rri8 imm8 7 ss tt 2)) (imp (:rrr 15 1 rr ss tt 0)))
;; the Floating-Point Coprocessor Option (op1 8, 10, 11 and op0 3) [XTISA] 4.3.11
(defrefused :fp (lscx (:rrr op2 8 rr ss tt 0)) (fp0 (:rrr op2 10 rr ss tt 0)) (fp1 (:rrr op2 11 rr ss tt 0))
  (lsci (:rri8 imm8 rr ss tt 3)))
