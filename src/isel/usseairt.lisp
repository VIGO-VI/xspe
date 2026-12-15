;;;; usseairt.lisp - USSE programs onto AIR: a program's instructions, from the plans usseair made.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A PAIR's translator: a draw translates a GXP program when it runs, so this is run-time code in
;;;; the static subset (no conses, no closures, fixed arrays, and a refusal counted as an integer).
;;;; The plans are usseair.lisp's, emitted over an operands array by USSEAIR-PLAN-SRC because an
;;;; emitted kit has no function value.
;;;;
;;;; The bank is words, as the ISA's own interpreter keeps it: an f32 destination word holds one
;;;; component (USSE-PACKED-COUNT of f32 is 1), so a plan's four-lane value is written one extracted
;;;; lane per word, and a source register is assembled from its words. Measured on the four words of
;;;; tests/sys/vita/gxm.s's vertex program: O0 = x, O1 = y, O2 = z, O3 = w, one word each.
;;;;
;;;; This slice translates the copy (VMOV), whose plan is the source, the literal (LIMM), whose
;;;; value is the word's own bits because the cover has no operation for it, and the float
;;;; arithmetic operations whose COVER plans exist (VMAD2, VMAD, and the V32NMAD add, multiply,
;;;; fraction, minimum and maximum). A source reads its swizzle, constants, immediate, internal
;;;; register, and absolute and negated sign bits. A guard predicate and a repeat are refused by
;;;; index, as every other instruction is. *USSEAIR-HARNESS* selects the differential test harness:
;;;; a compute kernel whose storage buffer carries PA and SA words in and the output banks out. A
;;;; vertex program exports the clip position from the OUT bank's first four
;;;; words; a fragment exports its colour from the parameter bank at the GXP header's output
;;;; register, as the SPIR-V pair does (bank PA, or O with NATIVECOLOR, which this slice refuses).
;;;; A fragment whose GXP flags say it reads its pixel's colour (bit 7) starts with the colour
;;;; target 0 input in the OUT bank's first four words, as ux-fragment-color-in does for SPIR-V.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(usseair-program *usseair-steps* *usseair-refused* *usseair-refused-at*
            *usseair-why* *usseair-out* *usseair-bank* *usseair-harness* +usseair-vmov+)))

;; the instructions this slice translates, by the index USSE-DECODE returns
(define-build-constant +usseair-vmov+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmov)))
(define-build-constant +usseair-limm+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::limm)))
(define-build-constant +usseair-vmad2+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmad2)))
(define-build-constant +usseair-vmad+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmad)))
(define-build-constant +usseair-nmad-mul+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-mul)))
(define-build-constant +usseair-nmad-add+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-add)))
(define-build-constant +usseair-nmad-frc+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-frc)))
(define-build-constant +usseair-nmad-min+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-min)))
(define-build-constant +usseair-nmad-max+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-max)))
(defun usseair-arith-p (k)
  "1 when K is one of the float arithmetic instructions in this slice"
  (declare (type s32 k))
  (if (or (= k +usseair-vmad2+) (= k +usseair-vmad+)
          (= k +usseair-nmad-mul+) (= k +usseair-nmad-add+) (= k +usseair-nmad-frc+)
          (= k +usseair-nmad-min+) (= k +usseair-nmad-max+))
      1 0))

;;; ---- the banks: one AIR id per 32-bit word, sixteen banks of 256 ------------------------------
(defparameter *usseair-bank* (make-array 4096 :element-type 'u32 :initial-element 0))
(defparameter *usseair-cpu* (isa.usse:make-usse) "the scratch invocation the operand decode fills")
(defparameter *usseair-src* (make-array 4 :element-type 'u32 :initial-element 0)
  "the instruction's source slots, by slot number")
(defparameter *usseair-out* 0 "the exported clip position, a v4f32 id")
(defvar *usseair-steps* 0 "the instructions translated")
(defvar *usseair-refused* 0 "the instructions refused")
(defvar *usseair-refused-at* 0 "the pcs of the last refusal")
(defvar *usseair-why* 0 "why the program stopped: 1 no word, 2 an instruction not taken, 3 no plan, 4 a bank, 5 no export")
(defvar *usseair-harness* 0 "1: translate as the differential compute harness over the storage buffer")

(defun usseair-word (sh bank i)
  "the f32 AIR id of word I of BANK, a zero constant the first time"
  (declare (type isa.air:air-shader sh) (type u32 bank i))
  (let ((k (+ (* bank 256) i)))
    (when (= (aref *usseair-bank* k) 0)
      (setf (aref *usseair-bank* k)
            (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+
                               (isa.air::ais-const-i32 sh 0))))
    (aref *usseair-bank* k)))

(defun usseair-v4 (sh bank num)
  "the v4f32 of words NUM..NUM+3 of BANK"
  (declare (type isa.air:air-shader sh) (type u32 bank num))
  (let ((v (isa.air::ais-undef sh isa.air::+aty-v4f32+)))
    (dotimes (c 4)
      (setq v (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ v (usseair-word sh bank (+ num c))
                                      (isa.air::ais-const-i32 sh c))))
    v))

(defun usseair-f32-const (sh bits)
  "the f32 AIR id whose bits are BITS"
  (declare (type isa.air:air-shader sh) (type u32 bits))
  (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+
                     (isa.air::ais-const-i32 sh bits)))

(defun usseair-source-v4 (sh cpu k)
  "source slot K as a v4f32: the swizzled words of its bank (internal registers are four words
   each), its immediate or its swizzle constants; 0 and a nonzero *USSEAIR-WHY* when it cannot
   be read"
  (declare (type isa.air:air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
  (let* ((o (isa.usse::usse-ops cpu))
         (bank (aref (isa.usse::uo-bank o) k))
         (num (aref (isa.usse::uo-num o) k))
         (type (aref (isa.usse::uo-type o) k))
         (swz (aref (isa.usse::uo-swz o) k))
         (flags (aref (isa.usse::uo-flags o) k))
         (v 0))
    (declare (type (unsigned-byte 8) bank type flags)
             (type (unsigned-byte 16) num swz)
             (type u32 v))
    (cond
      ((/= type 5) (setq *usseair-why* 4))
      ((and (> bank 4) (/= bank 8)) (setq *usseair-why* 4))
      ((and (= bank 4) (> num 3)) (setq *usseair-why* 4))
      (t
       (let ((vec (isa.air::ais-undef sh isa.air::+aty-v4f32+)) (imm 0))
         (declare (type u32 vec imm))
         (when (= bank 8)
           (setq imm (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-sitofp+
                                        (isa.air::ais-const-i32 sh num))))
         (dotimes (c 4)
           (let ((ch (ldb (byte 4 (* 4 c)) swz)) (val 0))
             (declare (type u32 ch val))
             (cond
               ((<= ch 3)
                (if (= bank 8)
                    (setq val imm)
                    (setq val (usseair-word sh bank
                                            (if (= bank 4)
                                                (+ (* 4 num) ch)
                                                (wrap 32 (+ num ch)))))))
               ((<= ch 7)
                (setq val (usseair-f32-const sh (isa.usse:usse-swizzle-constant ch 1))))
               (t (setq *usseair-why* 3)))
             (setq vec (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ vec val
                                               (isa.air::ais-const-i32 sh c)))))
         (when (= *usseair-why* 0)
           ;; uo-flags: 1 absolute, 2 negated, 4 the GPI register kind (no repeat here). The
           ;; sign-bit operations keep the sign of zero and NaN payloads as the guest keeps them
           (let ((bits vec))
             (declare (type u32 bits))
             (when (logtest flags 3)
               (setq bits (isa.air::ais-cast sh isa.air::+aty-v4i32+ isa.air::+cast-bitcast+ vec)))
             (when (logtest flags 1)
               (setq bits (isa.air::ais-binop sh isa.air::+aty-v4i32+ isa.air::+binop-and+ bits
                                               (isa.air::ais-const-v4i32 sh #x7FFFFFFF #x7FFFFFFF
                                                                         #x7FFFFFFF #x7FFFFFFF))))
             (when (logtest flags 2)
               (setq bits (isa.air::ais-binop sh isa.air::+aty-v4i32+ isa.air::+binop-xor+ bits
                                               (isa.air::ais-const-v4i32 sh #x80000000 #x80000000
                                                                         #x80000000 #x80000000))))
             (when (logtest flags 3)
               (setq vec (isa.air::ais-cast sh isa.air::+aty-v4f32+ isa.air::+cast-bitcast+ bits)))))
         (setq v vec))))
    v))

(defun usseair-literal (sh w)
  "the v4f32 whose lanes are W's literal: the encoding carries it in three fields (6 bits at 44,
   5 at 36, 21 at 0), as the SPIR-V pair builds it"
  (declare (type isa.air:air-shader sh) (type (unsigned-byte 64) w))
  (let* ((bits (logior (ash (ldb (byte 6 44) w) 26) (ash (ldb (byte 5 36) w) 21) (ldb (byte 21 0) w)))
         (v (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+
                               (isa.air::ais-const-i32 sh bits)))
         (vec (isa.air::ais-undef sh isa.air::+aty-v4f32+)))
    (dotimes (c 4)
      (setq vec (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ vec v
                                        (isa.air::ais-const-i32 sh c))))
    vec))

(defun usseair-color-in (sh)
  "the pixel's colour into the OUT bank's first four words, one component a word"
  (declare (type isa.air:air-shader sh))
  (let ((col (isa.air::ash-color-in-handle sh)))
    (declare (type u32 col))
    (dotimes (c 4)
      (setf (aref *usseair-bank* (+ (* 2 256) c))
            (isa.air::ais-extractelt sh isa.air::+aty-f32+ col (isa.air::ais-const-i32 sh c))))
    nil))

(defun usseair-store (sh v bank num mask)
  "V's masked lanes into BANK at NUM, one component a word; the internal bank's register NUM is
   its four words 4*NUM..4*NUM+3"
  (declare (type isa.air:air-shader sh) (type u32 v bank num mask))
  (let ((base (if (= bank 4) (* 4 num) num)))
    (declare (type u32 base))
    (dotimes (c 4)
      (when (logbitp c mask)
        (setf (aref *usseair-bank* (+ (* bank 256) (+ base c)))
              (isa.air::ais-extractelt sh isa.air::+aty-f32+ v (isa.air::ais-const-i32 sh c))))))
  nil)

(defun usseair-harness-in (sh)
  "the harness inputs: slots 0-15 PA words 0-63, 16-31 SA words 0-63"
  (declare (type isa.air:air-shader sh))
  (dotimes (s 32)
    (let* ((v (isa.air::ais-harness-load sh s))
           (bank (if (< s 16) 1 3))
           (base (* 4 (if (< s 16) s (- s 16)))))
      (declare (type u32 v bank base))
      (dotimes (c 4)
        (setf (aref *usseair-bank* (+ (* bank 256) (+ base c)))
              (isa.air::ais-extractelt sh isa.air::+aty-f32+ v
                                       (isa.air::ais-const-i32 sh c))))))
  nil)

(defun usseair-harness-out (sh)
  "the harness outputs: slots 0-7 O 0-31, 8-23 temporaries 0-63, 24-27 internal
   registers 0-15, 28 P0-P3 (zero, because this slice writes no predicate)"
  (declare (type isa.air:air-shader sh))
  (dotimes (s 29)
    (let ((v 0))
      (declare (type u32 v))
      (if (= s 28)
          (setq v (isa.air::ais-const-v4f32 sh 0 0 0 0))
          (let ((bank (cond ((< s 8) 2) ((< s 24) 0) (t 4)))
                (base (cond ((< s 8) (* 4 s)) ((< s 24) (* 4 (- s 8))) (t (* 4 (- s 24))))))
            (declare (type u32 bank base))
            (setq v (usseair-v4 sh bank base))))
      (isa.air::ais-harness-store sh s v)))
  nil)

(defun usseair-program (sh addr count fragment out)
  "translate the COUNT USSE instructions at ADDR into SH's module, which the caller has begun as a
   stage and whose interface declares its output, and export it: a fragment's colour from the
   parameter bank at OUT (the GXP header's output register), a vertex's clip position from the OUT
   bank -> the module's length, or 0 when nothing was translated or the program was refused"
  (declare (type isa.air:air-shader sh) (type u32 addr count fragment out))
  (let* ((cpu *usseair-cpu*) (o (isa.usse::usse-ops *usseair-cpu*))
           (w 0) (k 0) (bank 0) (num 0) (mask 0) (v 0))
    (declare (type isa.usse:usse cpu) (type (unsigned-byte 64) w) (type s32 k)
             (type u32 bank num mask v))
    (setq *usseair-steps* 0 *usseair-refused* 0 *usseair-refused-at* 0 *usseair-why* 0)
    (dotimes (i 4096) (setf (aref *usseair-bank* i) 0))
    (when (= *usseair-harness* 1) (usseair-harness-in sh))
    (when (and (= *usseair-harness* 0) (= fragment 1) (= (isa.air::ash-reads-color sh) 1))
      (usseair-color-in sh))
    (dotimes (pc count)
      (when (= *usseair-why* 0)
        (setq w (mem-read 64 (wrap 32 (+ addr (* 8 pc))) :le)
              k (isa.usse:usse-decode w))
        (cond
          ((/= (isa.usse:usse-predicate w) 0)
           (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
          ((= k +usseair-limm+)
           (isa.usse:usse-reset cpu 0)
           (isa.usse:usse-execute cpu w)
           (setq o (isa.usse::usse-ops cpu)
                 bank (aref (isa.usse::uo-bank o) 0) num (aref (isa.usse::uo-num o) 0)
                 mask (isa.usse::uo-mask o))
           (if (or (> bank 4) (/= (aref (isa.usse::uo-type o) 0) 8)
                   (and (= bank 4) (> num 3)))
               (setq *usseair-why* 4 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1))
               (progn
                 (usseair-store sh (usseair-literal sh w) bank num mask)
                 (setq *usseair-steps* (+ *usseair-steps* 1)))))
          ((and (/= k +usseair-vmov+) (= (usseair-arith-p k) 0))
           (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
          (t
           (isa.usse:usse-reset cpu 0)
           (isa.usse:usse-execute cpu w)
           (setq o (isa.usse::usse-ops cpu)
                 bank (aref (isa.usse::uo-bank o) 0) num (aref (isa.usse::uo-num o) 0)
                 mask (isa.usse::uo-mask o))
           (cond
             ((/= (isa.usse::uo-count o) 0)
              (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
             ((or (> bank 4) (/= (aref (isa.usse::uo-type o) 0) 5)
                  (and (= bank 4) (> num 3)))
              (setq *usseair-why* 4 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
             (t
              (if (= k +usseair-vmov+)
                  (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2))
                  (progn
                    (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2)
                          (aref *usseair-src* 3) (usseair-source-v4 sh cpu 3))
                    (when (or (= k +usseair-vmad2+) (= k +usseair-vmad+))
                      (setf (aref *usseair-src* 1) (usseair-source-v4 sh cpu 1)))))
              (if (/= *usseair-why* 0)
                  (setq *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1))
                  (progn
                    (setq v (usseair-plan-src sh k *usseair-src* cpu w))
                    (cond
                      ((= v 0)
                       (setq *usseair-why* 3 *usseair-refused-at* pc
                             *usseair-refused* (+ *usseair-refused* 1)))
                      (t
                       (usseair-store sh v bank num mask)
                       (setq *usseair-steps* (+ *usseair-steps* 1))))))))))))
    (if (or (/= *usseair-why* 0) (= *usseair-steps* 0))
        0
        (if (= *usseair-harness* 1)
            (progn
              (setq *usseair-out* 0)
              (usseair-harness-out sh)
              (isa.air::ais-finish sh))
            (progn
              (if (= fragment 1)
                  (setq *usseair-out* (usseair-v4 sh 1 out))
                  (setq *usseair-out* (usseair-v4 sh 2 0)))
              (isa.air::ais-out sh 0 *usseair-out*)
              (isa.air::ais-finish sh))))))
