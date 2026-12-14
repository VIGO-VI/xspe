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
;;;; This slice translates the copy (VMOV), whose plan is the source, and the literal (LIMM), whose
;;;; value is the word's own bits because the cover has no operation for it. Every other instruction
;;;; is refused by index. A vertex program exports the clip position from the OUT bank's first four
;;;; words; a fragment exports its colour from the parameter bank at the GXP header's output
;;;; register, as the SPIR-V pair does (bank PA, or O with NATIVECOLOR, which this slice refuses).
;;;; A fragment whose GXP flags say it reads its pixel's colour (bit 7) starts with the colour
;;;; target 0 input in the OUT bank's first four words, as ux-fragment-color-in does for SPIR-V.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(usseair-program *usseair-steps* *usseair-refused* *usseair-refused-at*
            *usseair-why* *usseair-out* *usseair-bank* +usseair-vmov+)))

;; the one instruction this slice translates, by the index USSE-DECODE returns
(define-build-constant +usseair-vmov+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmov)))
(define-build-constant +usseair-limm+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::limm)))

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

(defun usseair-slot-v4 (sh bank num type)
  "the v4f32 a source slot names: BANK's words from NUM, or the immediate's value (bank 8) as the
   type says. The constant bank (7) needs the module's buffer and is refused here"
  (declare (type isa.air:air-shader sh) (type u32 bank num type))
  (cond
    ((= bank 8)
     (let ((v (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-sitofp+
                                 (isa.air::ais-const-i32 sh num)))
           (vec (isa.air::ais-undef sh isa.air::+aty-v4f32+)))
       (dotimes (c 4)
         (setq vec (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ vec v
                                           (isa.air::ais-const-i32 sh c))))
       vec))
    ((= bank 7) 0)
    ((<= bank 4) (usseair-v4 sh bank num))
    (t 0)))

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
  "V's masked lanes into words NUM..NUM+3 of BANK, one component a word"
  (declare (type isa.air:air-shader sh) (type u32 v bank num mask))
  (dotimes (c 4)
    (when (logbitp c mask)
      (setf (aref *usseair-bank* (+ (* bank 256) (+ num c)))
            (isa.air::ais-extractelt sh isa.air::+aty-f32+ v (isa.air::ais-const-i32 sh c)))))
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
    (when (and (= fragment 1) (= (isa.air::ash-reads-color sh) 1))
      (usseair-color-in sh))
    (dotimes (pc count)
      (when (= *usseair-why* 0)
        (setq w (mem-read 64 (wrap 32 (+ addr (* 8 pc))) :le)
              k (isa.usse:usse-decode w))
        (cond
          ((and (/= k +usseair-vmov+) (/= k +usseair-limm+))
           (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
          ((= k +usseair-limm+)
           (isa.usse:usse-reset cpu 0)
           (isa.usse:usse-execute cpu w)
           (setq o (isa.usse::usse-ops cpu)
                 bank (aref (isa.usse::uo-bank o) 0) num (aref (isa.usse::uo-num o) 0)
                 mask (isa.usse::uo-mask o))
           (if (or (> bank 4) (/= (aref (isa.usse::uo-type o) 0) 8))
               (setq *usseair-why* 4 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1))
               (progn
                 (usseair-store sh (usseair-literal sh w) bank num mask)
                 (setq *usseair-steps* (+ *usseair-steps* 1)))))
          (t
           (isa.usse:usse-reset cpu 0)
           (isa.usse:usse-execute cpu w)
           (setq o (isa.usse::usse-ops cpu)
                 bank (aref (isa.usse::uo-bank o) 0) num (aref (isa.usse::uo-num o) 0)
                 mask (isa.usse::uo-mask o))
           (dotimes (s 4)
             (setf (aref *usseair-src* s)
                   (usseair-slot-v4 sh (aref (isa.usse::uo-bank o) s) (aref (isa.usse::uo-num o) s)
                                   (aref (isa.usse::uo-type o) s))))
           (setq v (usseair-plan-src sh k *usseair-src* cpu w))
           (cond
             ((= v 0)
              (setq *usseair-why* 3 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
             ((or (> bank 4) (/= (aref (isa.usse::uo-type o) 0) 5))
              (setq *usseair-why* 4 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
             (t
              (usseair-store sh v bank num mask)
              (setq *usseair-steps* (+ *usseair-steps* 1))))))))
    (if (or (/= *usseair-why* 0) (= *usseair-steps* 0))
        0
        (progn
          (if (= fragment 1)
              (setq *usseair-out* (usseair-v4 sh 1 out))
              (setq *usseair-out* (usseair-v4 sh 2 0)))
          (isa.air::ais-out sh 0 *usseair-out*)
          (isa.air::ais-finish sh)))))
