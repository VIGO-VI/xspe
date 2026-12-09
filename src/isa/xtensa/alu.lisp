;;;; alu.lisp - Xtensa computation: add, logic, shifts, moves, and the options' multiply, divide, misc operations and Booleans.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each instruction from its page in [XTISA] chapter 6 ("Operation"), its
;;;; encoding from the opcode tables of [XTISA] 7.3 (tests/isa/xtensa
;;;; checks every word against llvm-mc [LLVMMC-XT]). The fields keep the
;;;; manual's names doubled (rr ss tt: r s t, as t is CL's constant).
;;;;
;;;; Undefined results [XTISA]: SLLI with its shift field 0 ("the result of
;;;; this instruction is undefined") and ANY4, ALL4, ANY8, ALL8 with a bs
;;;; that is not a multiple of 4 or 8 ("the operation of this instruction
;;;; is not defined") are (undefined 32) and (undefined 1). QUOS of
;;;; -2147483648 by -1 is "not detected": the quotient 2^31 wrapped to 32
;;;; bits, as the operation's 32-bit result.

(in-package :isa.xtensa)

;; an AR as a signed 32-bit integer
(defmacro sreg (n) `(sext 32 (reg ar ,n)))

;; Boolean register N (Boolean Option) and its write
(defmacro bbit (n) `(bit-at (reg br) ,n))
(defmacro set-bbit (n v) `(set-reg br (dpb ,v (byte 1 ,n) (reg br))))

;;; ---- the core: add, subtract, logic [XTISA] 6 ---------------------------------------

(defxt add (:rrr 8 0 rr ss tt 0) (:asm "add" rr ss tt) (:doc "ADD ar, as, at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (+ (reg ar ss) (reg ar tt)))))
(defxt addx2 (:rrr 9 0 rr ss tt 0) (:asm "addx2" rr ss tt) (:doc "ADDX2: (as << 1) + at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (+ (ash (reg ar ss) 1) (reg ar tt)))))
(defxt addx4 (:rrr 10 0 rr ss tt 0) (:asm "addx4" rr ss tt) (:doc "ADDX4: (as << 2) + at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (+ (ash (reg ar ss) 2) (reg ar tt)))))
(defxt addx8 (:rrr 11 0 rr ss tt 0) (:asm "addx8" rr ss tt) (:doc "ADDX8: (as << 3) + at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (+ (ash (reg ar ss) 3) (reg ar tt)))))
(defxt sub (:rrr 12 0 rr ss tt 0) (:asm "sub" rr ss tt) (:doc "SUB ar, as, at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (- (reg ar ss) (reg ar tt)))))
(defxt subx2 (:rrr 13 0 rr ss tt 0) (:asm "subx2" rr ss tt) (:doc "SUBX2: (as << 1) - at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (- (ash (reg ar ss) 1) (reg ar tt)))))
(defxt subx4 (:rrr 14 0 rr ss tt 0) (:asm "subx4" rr ss tt) (:doc "SUBX4: (as << 2) - at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (- (ash (reg ar ss) 2) (reg ar tt)))))
(defxt subx8 (:rrr 15 0 rr ss tt 0) (:asm "subx8" rr ss tt) (:doc "SUBX8: (as << 3) - at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (- (ash (reg ar ss) 3) (reg ar tt)))))
(defxt and (:rrr 1 0 rr ss tt 0) (:asm "and" rr ss tt) (:doc "AND ar, as, at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (logand (reg ar ss) (reg ar tt)))))
(defxt or (:rrr 2 0 rr ss tt 0) (:asm "or" rr ss tt) (:doc "OR ar, as, at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (logior (reg ar ss) (reg ar tt)))))
(defxt xor (:rrr 3 0 rr ss tt 0) (:asm "xor" rr ss tt) (:doc "XOR ar, as, at") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (logxor (reg ar ss) (reg ar tt)))))
(defxt neg (:rrr 6 0 rr 0 tt 0) (:asm "neg" rr tt) (:doc "NEG ar, at: 0 - at") (:ar rr tt)
  (set-reg ar rr (wrap 32 (- (reg ar tt)))))
;; "ABS ... the absolute value of at ... -2^31 ... yields -2^31" [XTISA] 6, ABS
(defxt abs (:rrr 6 0 rr 1 tt 0) (:asm "abs" rr tt) (:doc "ABS ar, at") (:ar rr tt)
  (set-reg ar rr (wrap 32 (abs (sreg tt)))))

;; ADDI at, as, -128..127; ADDMI at, as, -32768..32512 (a multiple of 256)
(defxt addi (:rri8 imm8 12 ss tt 2) (:asm "addi" tt ss (:simm imm8)) (:doc "ADDI at, as, imm8") (:ar ss tt)
  (set-reg ar tt (wrap 32 (+ (reg ar ss) (sext 8 imm8)))))
(defxt addmi (:rri8 imm8 13 ss tt 2) (:asm "addmi" tt ss (:sscale imm8 256)) (:doc "ADDMI at, as, imm8 << 8")
  (:ar ss tt)
  (set-reg ar tt (wrap 32 (+ (reg ar ss) (ash (sext 8 imm8) 8)))))
;; MOVI at, -2048..2047: the s field holds imm12's bits 11..8
(defxt movi (:rri8 imm8 10 immhi tt 2) (:asm "movi" tt (:split immhi imm8 :signed t)) (:doc "MOVI at, imm12")
  (:ar tt)
  (set-reg ar tt (wrap 32 (sext 12 (logior (ash immhi 8) imm8)))))

;;; ---- the Code Density Option's computation [XTISA] 4.3.1 ---------------------------

(defxt add.n (:rrrn rr ss tt 10) (:asm "add.n" rr ss tt) (:doc "ADD.N ar, as, at") (:feature :density)
  (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (+ (reg ar ss) (reg ar tt)))))
;; ADDI.N ar, as, -1 or 1..15: "the immediate ... 0 encodes -1" [XTISA] 6, ADDI.N
(defxt addi.n (:rrrn rr ss imm4 11) (:asm "addi.n" rr ss (:addin imm4)) (:doc "ADDI.N ar, as, imm")
  (:feature :density) (:ar rr ss)
  (set-reg ar rr (wrap 32 (+ (reg ar ss) (if (= imm4 0) -1 imm4)))))
(defxt mov.n (:rrrn 0 ss tt 13) (:asm "mov.n" tt ss) (:doc "MOV.N at, as") (:feature :density) (:ar ss tt)
  (set-reg ar tt (reg ar ss)))
;; MOVI.N as, -32..95: imm7 sign-extended "with the logical and of its two
;; most significant bits" [XTISA] 6, MOVI.N
(defxt movi.n (:ri7 immlo ss ((0 1) (immhi 3)) 12) (:asm "movi.n" ss (:movin immhi immlo))
  (:doc "MOVI.N as, imm7") (:feature :density) (:ar ss)
  (let ((imm7 (logior (ash immhi 4) immlo)))
    (set-reg ar ss (wrap 32 (if (= (logand imm7 #x60) #x60) (- imm7 128) imm7)))))

;;; ---- shifts [XTISA] 3.6.4, 6 ----------------------------------------------------------
;;;
;;; SAR holds 0..63. SRC, SRL, SRA and SLL shift a 64-bit value right by
;;; SAR and keep its low 32 bits: SRC as || at, SRL 0^32 || at, SRA at
;;; sign-extended, SLL as || 0^32 (so SSL's SAR = 32 - n shifts left by n).

(defxt extui (:rrr maskimm ((2 3) (shhi 1)) rr shlo tt 0) (:asm "extui" rr tt (:split shhi shlo) (:sub maskimm 1))
  (:doc "EXTUI ar, at, shiftimm, maskimm") (:ar rr tt)
  (set-reg ar rr (wrap 32 (logand (ash (reg ar tt) (- (logior (ash shhi 4) shlo))) (ones (+ maskimm 1))))))
;; SLLI ar, as, 1..31: the field holds 32 - the shift
(defxt slli (:rrr ((0 3) (sahi 1)) 1 rr ss salo 0) (:asm "slli" rr ss (:neg32 sahi salo))
  (:doc "SLLI ar, as, sa") (:ar rr ss)
  (let ((f (logior (ash sahi 4) salo)))
    (set-reg ar rr (if (= f 0) (undefined 32) (wrap 32 (ash (reg ar ss) (- 32 f)))))))
(defxt srai (:rrr ((1 3) (sahi 1)) 1 rr salo tt 0) (:asm "srai" rr tt (:split sahi salo))
  (:doc "SRAI ar, at, sa") (:ar rr tt)
  (set-reg ar rr (wrap 32 (ash (sreg tt) (- (logior (ash sahi 4) salo))))))
(defxt srli (:rrr 4 1 rr sa tt 0) (:asm "srli" rr tt sa) (:doc "SRLI ar, at, 0..15") (:ar rr tt)
  (set-reg ar rr (wrap 32 (ash (reg ar tt) (- sa)))))
(defxt src (:rrr 8 1 rr ss tt 0) (:asm "src" rr ss tt) (:doc "SRC ar, as, at: (as || at) >> SAR") (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (ash (logior (ash (reg ar ss) 32) (reg ar tt)) (- (reg sar))))))
(defxt srl (:rrr 9 1 rr 0 tt 0) (:asm "srl" rr tt) (:doc "SRL ar, at: (0 || at) >> SAR") (:ar rr tt)
  (set-reg ar rr (wrap 32 (ash (reg ar tt) (- (reg sar))))))
(defxt sll (:rrr 10 1 rr ss 0 0) (:asm "sll" rr ss) (:doc "SLL ar, as: (as || 0) >> SAR") (:ar rr ss)
  (set-reg ar rr (wrap 32 (ash (ash (reg ar ss) 32) (- (reg sar))))))
(defxt sra (:rrr 11 1 rr 0 tt 0) (:asm "sra" rr tt) (:doc "SRA ar, at: at sign-extended >> SAR") (:ar rr tt)
  (set-reg ar rr (wrap 32 (ash (sreg tt) (- (reg sar))))))

(defxt ssr (:rrr 4 0 0 ss 0 0) (:asm "ssr" ss) (:doc "SSR as: SAR <- as[4:0]") (:ar ss)
  (set-reg sar (wrap 5 (reg ar ss))))
(defxt ssl (:rrr 4 0 1 ss 0 0) (:asm "ssl" ss) (:doc "SSL as: SAR <- 32 - as[4:0]") (:ar ss)
  (set-reg sar (- 32 (wrap 5 (reg ar ss)))))
(defxt ssa8l (:rrr 4 0 2 ss 0 0) (:asm "ssa8l" ss) (:doc "SSA8L as: SAR <- as[1:0] * 8") (:ar ss)
  (set-reg sar (ash (wrap 2 (reg ar ss)) 3)))
(defxt ssa8b (:rrr 4 0 3 ss 0 0) (:asm "ssa8b" ss) (:doc "SSA8B as: SAR <- 32 - as[1:0] * 8") (:ar ss)
  (set-reg sar (- 32 (ash (wrap 2 (reg ar ss)) 3))))
(defxt ssai (:rrr 4 0 4 salo ((0 3) (sahi 1)) 0) (:asm "ssai" (:split sahi salo)) (:doc "SSAI 0..31")
  (set-reg sar (logior (ash sahi 4) salo)))

;;; ---- Miscellaneous Operations Option [XTISA] 4.3.8 -------------------------------

(defxt nsa (:rrr 4 0 14 ss tt 0) (:asm "nsa" tt ss) (:doc "NSA at, as: the redundant sign bits")
  (:feature :nsa) (:ar ss tt)
  (set-reg ar tt (cls 32 (reg ar ss))))
(defxt nsau (:rrr 4 0 15 ss tt 0) (:asm "nsau" tt ss) (:doc "NSAU at, as: the leading zeros, 32 for 0")
  (:feature :nsa) (:ar ss tt)
  (set-reg ar tt (clz 32 (reg ar ss))))
(defxt min (:rrr 4 3 rr ss tt 0) (:asm "min" rr ss tt) (:doc "MIN ar, as, at (signed)") (:feature :minmax)
  (:ar rr ss tt)
  (set-reg ar rr (if (< (sreg ss) (sreg tt)) (reg ar ss) (reg ar tt))))
(defxt max (:rrr 5 3 rr ss tt 0) (:asm "max" rr ss tt) (:doc "MAX ar, as, at (signed)") (:feature :minmax)
  (:ar rr ss tt)
  (set-reg ar rr (if (< (sreg ss) (sreg tt)) (reg ar tt) (reg ar ss))))
(defxt minu (:rrr 6 3 rr ss tt 0) (:asm "minu" rr ss tt) (:doc "MINU ar, as, at") (:feature :minmax)
  (:ar rr ss tt)
  (set-reg ar rr (if (< (reg ar ss) (reg ar tt)) (reg ar ss) (reg ar tt))))
(defxt maxu (:rrr 7 3 rr ss tt 0) (:asm "maxu" rr ss tt) (:doc "MAXU ar, as, at") (:feature :minmax)
  (:ar rr ss tt)
  (set-reg ar rr (if (< (reg ar ss) (reg ar tt)) (reg ar tt) (reg ar ss))))
;; SEXT ar, as, 7..22: bit imm of as copied to the bits above; the t field holds imm - 7
(defxt sext (:rrr 2 3 rr ss imm 0) (:asm "sext" rr ss (:sub imm 7)) (:doc "SEXT ar, as, imm")
  (:feature :sext) (:ar rr ss)
  (set-reg ar rr (wrap 32 (sext (+ imm 8) (reg ar ss)))))
;; CLAMPS ar, as, 7..22: as clamped to the signed range of imm + 1 bits
(defxt clamps (:rrr 3 3 rr ss imm 0) (:asm "clamps" rr ss (:sub imm 7)) (:doc "CLAMPS ar, as, imm")
  (:feature :clamps) (:ar rr ss)
  (let ((hi (- (ash 1 (+ imm 7)) 1)) (lo (- (ash 1 (+ imm 7)))) (x (sreg ss)))
    (set-reg ar rr (wrap 32 (if (< x lo) lo (if (> x hi) hi x))))))

;;; ---- conditional moves [XTISA] 6 --------------------------------------------------

(defxt moveqz (:rrr 8 3 rr ss tt 0) (:asm "moveqz" rr ss tt) (:doc "MOVEQZ: ar <- as if at = 0") (:ar rr ss tt)
  (set-reg ar rr (if (= (reg ar tt) 0) (reg ar ss) (reg ar rr))))
(defxt movnez (:rrr 9 3 rr ss tt 0) (:asm "movnez" rr ss tt) (:doc "MOVNEZ: ar <- as if at /= 0") (:ar rr ss tt)
  (set-reg ar rr (if (/= (reg ar tt) 0) (reg ar ss) (reg ar rr))))
(defxt movltz (:rrr 10 3 rr ss tt 0) (:asm "movltz" rr ss tt) (:doc "MOVLTZ: ar <- as if at < 0") (:ar rr ss tt)
  (set-reg ar rr (if (< (sreg tt) 0) (reg ar ss) (reg ar rr))))
(defxt movgez (:rrr 11 3 rr ss tt 0) (:asm "movgez" rr ss tt) (:doc "MOVGEZ: ar <- as if at >= 0") (:ar rr ss tt)
  (set-reg ar rr (if (>= (sreg tt) 0) (reg ar ss) (reg ar rr))))
(defxt movf (:rrr 12 3 rr ss bt 0) (:asm "movf" rr ss bt) (:doc "MOVF: ar <- as if bt is false")
  (:feature :boolean) (:ar rr ss)
  (set-reg ar rr (if (= (bbit bt) 0) (reg ar ss) (reg ar rr))))
(defxt movt (:rrr 13 3 rr ss bt 0) (:asm "movt" rr ss bt) (:doc "MOVT: ar <- as if bt is true")
  (:feature :boolean) (:ar rr ss)
  (set-reg ar rr (if (= (bbit bt) 1) (reg ar ss) (reg ar rr))))

;;; ---- multiply and divide [XTISA] 4.3.4 to 4.3.6 ------------------------------------

(defxt mul16u (:rrr 12 1 rr ss tt 0) (:asm "mul16u" rr ss tt) (:doc "MUL16U: as[15:0] * at[15:0]")
  (:feature :mul16) (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (* (wrap 16 (reg ar ss)) (wrap 16 (reg ar tt))))))
(defxt mul16s (:rrr 13 1 rr ss tt 0) (:asm "mul16s" rr ss tt) (:doc "MUL16S: as[15:0] * at[15:0], signed")
  (:feature :mul16) (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (* (sext 16 (reg ar ss)) (sext 16 (reg ar tt))))))
(defxt mull (:rrr 8 2 rr ss tt 0) (:asm "mull" rr ss tt) (:doc "MULL: the low 32 bits of as * at")
  (:feature :mul32) (:ar rr ss tt)
  (set-reg ar rr (wrap 32 (* (reg ar ss) (reg ar tt)))))
(defxt muluh (:rrr 10 2 rr ss tt 0) (:asm "muluh" rr ss tt) (:doc "MULUH: the high 32 bits, unsigned")
  (:feature :mul32high) (:ar rr ss tt)
  (set-reg ar rr (mulh 32 (reg ar ss) (reg ar tt) :unsigned)))
(defxt mulsh (:rrr 11 2 rr ss tt 0) (:asm "mulsh" rr ss tt) (:doc "MULSH: the high 32 bits, signed")
  (:feature :mul32high) (:ar rr ss tt)
  (set-reg ar rr (mulh 32 (reg ar ss) (reg ar tt) :signed)))
;; a divisor of 0: an Integer Divide by Zero exception [XTISA] 6, QUOU
(defxt quou (:rrr 12 2 rr ss tt 0) (:asm "quou" rr ss tt) (:doc "QUOU ar, as, at") (:feature :div32)
  (:ar rr ss tt)
  (if (= (reg ar tt) 0) (raise :divide-error) (set-reg ar rr (wrap 32 (truncate (reg ar ss) (reg ar tt))))))
(defxt quos (:rrr 13 2 rr ss tt 0) (:asm "quos" rr ss tt) (:doc "QUOS ar, as, at") (:feature :div32)
  (:ar rr ss tt)
  (if (= (reg ar tt) 0) (raise :divide-error) (set-reg ar rr (wrap 32 (truncate (sreg ss) (sreg tt))))))
(defxt remu (:rrr 14 2 rr ss tt 0) (:asm "remu" rr ss tt) (:doc "REMU ar, as, at") (:feature :div32)
  (:ar rr ss tt)
  (if (= (reg ar tt) 0) (raise :divide-error) (set-reg ar rr (wrap 32 (rem (reg ar ss) (reg ar tt))))))
(defxt rems (:rrr 15 2 rr ss tt 0) (:asm "rems" rr ss tt) (:doc "REMS ar, as, at") (:feature :div32)
  (:ar rr ss tt)
  (if (= (reg ar tt) 0) (raise :divide-error) (set-reg ar rr (wrap 32 (rem (sreg ss) (sreg tt))))))

;;; ---- Boolean Option [XTISA] 4.3.10 -------------------------------------------------

(defxt andb (:rrr 0 2 br bs bt 0) (:asm "andb" br bs bt) (:doc "ANDB br, bs, bt") (:feature :boolean)
  (set-bbit br (logand (bbit bs) (bbit bt))))
(defxt andbc (:rrr 1 2 br bs bt 0) (:asm "andbc" br bs bt) (:doc "ANDBC br, bs, bt: bs and not bt")
  (:feature :boolean)
  (set-bbit br (logand (bbit bs) (- 1 (bbit bt)))))
(defxt orb (:rrr 2 2 br bs bt 0) (:asm "orb" br bs bt) (:doc "ORB br, bs, bt") (:feature :boolean)
  (set-bbit br (logior (bbit bs) (bbit bt))))
(defxt orbc (:rrr 3 2 br bs bt 0) (:asm "orbc" br bs bt) (:doc "ORBC br, bs, bt: bs or not bt")
  (:feature :boolean)
  (set-bbit br (logior (bbit bs) (- 1 (bbit bt)))))
(defxt xorb (:rrr 4 2 br bs bt 0) (:asm "xorb" br bs bt) (:doc "XORB br, bs, bt") (:feature :boolean)
  (set-bbit br (logxor (bbit bs) (bbit bt))))
;; ANY4 ALL4 ANY8 ALL8 bt, bs: bs must be a multiple of 4 (8) (header)
(defxt any4 (:rrr 0 0 8 bs bt 0) (:asm "any4" bt bs) (:doc "ANY4 bt, bs") (:feature :boolean)
  (set-bbit bt (if (= (wrap 2 bs) 0) (b2i (/= (bit-field (reg br) bs 4) 0)) (undefined 1))))
(defxt all4 (:rrr 0 0 9 bs bt 0) (:asm "all4" bt bs) (:doc "ALL4 bt, bs") (:feature :boolean)
  (set-bbit bt (if (= (wrap 2 bs) 0) (b2i (= (bit-field (reg br) bs 4) 15)) (undefined 1))))
(defxt any8 (:rrr 0 0 10 bs bt 0) (:asm "any8" bt bs) (:doc "ANY8 bt, bs") (:feature :boolean)
  (set-bbit bt (if (= (wrap 3 bs) 0) (b2i (/= (bit-field (reg br) bs 8) 0)) (undefined 1))))
(defxt all8 (:rrr 0 0 11 bs bt 0) (:asm "all8" bt bs) (:doc "ALL8 bt, bs") (:feature :boolean)
  (set-bbit bt (if (= (wrap 3 bs) 0) (b2i (= (bit-field (reg br) bs 8) 255)) (undefined 1))))
