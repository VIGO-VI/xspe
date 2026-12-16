;;;; usseairt.lisp - USSE programs onto AIR: a program's instructions, from the plans usseair made.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A PAIR's translator: a draw translates a GXP program when it runs, so this is run-time code in
;;;; the static subset (no conses, no closures, fixed arrays, and a refusal counted as an integer).
;;;; The plans are guest-usse.lisp's, emitted over an operands array by USSEAIR-PLAN-SRC because an
;;;; emitted kit has no function value.
;;;;
;;;; The bank is words, as the ISA's own interpreter keeps it: an f32 destination word holds one
;;;; component (USSE-PACKED-COUNT of f32 is 1), so a plan's four-lane value is written one extracted
;;;; lane per word, and a source register is assembled from its words. Measured on the four words of
;;;; tests/sys/vita/gxm.s's vertex program: O0 = x, O1 = y, O2 = z, O3 = w, one word each.
;;;;
;;;; This slice translates the copy (VMOV), whose plan is the source, the literal (LIMM), whose
;;;; value is the word's own bits because the cover has no operation for it, the float arithmetic
;;;; operations whose COVER plans exist (VMAD2, VMAD, V32NMAD add, multiply, fraction, minimum and
;;;; maximum, and VCOMP rcp, rsq, log and exp), the bitwise VBW operations, the integer
;;;; multiply-adds the cover plans, the conditional move (VMOVC), and the tests VTST and VTSTMSK.
;;;; A source reads its swizzle, constants, immediate, internal register, packed integer type, and
;;;; absolute and negated modifiers. A guard predicate and a repeat are refused by index, as every
;;;; other instruction is; VTST's predicate bits are kept in P0-P3 and exported by the harness.
;;;; *USSEAIR-HARNESS* selects the differential test harness:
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
(define-build-constant +usseair-vcomp-rcp+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-rcp)))
(define-build-constant +usseair-vcomp-rsq+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-rsq)))
(define-build-constant +usseair-vcomp-log+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-log)))
(define-build-constant +usseair-vcomp-exp+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-exp)))
(define-build-constant +usseair-vbw-and+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-and)))
(define-build-constant +usseair-vbw-or+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-or)))
(define-build-constant +usseair-vbw-xor+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-xor)))
(define-build-constant +usseair-vbw-shl+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-shl)))
(define-build-constant +usseair-vbw-rol+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-rol)))
(define-build-constant +usseair-vbw-rol16+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-rol16)))
(define-build-constant +usseair-vbw-shr+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-shr)))
(define-build-constant +usseair-vbw-asr+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-asr)))
(define-build-constant +usseair-i16mad+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i16mad)))
(define-build-constant +usseair-i32mad+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i32mad)))
(define-build-constant +usseair-i32mad2+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i32mad2)))
(define-build-constant +usseair-i32mad2-sn+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i32mad2-sn)))
(define-build-constant +usseair-vmovc+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmovc)))
(define-build-constant +usseair-vtst+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vtst)))
(define-build-constant +usseair-vtstmsk+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vtstmsk)))
(define-build-constant +usseair-vtst-chan+
  (second (assoc 'isa.usse::chan (insn-fields (find-insn 'isa.usse::usse 'isa.usse::vtst)))))
(define-build-constant +usseair-vtst-pdst+
  (second (assoc 'isa.usse::pdst-n (insn-fields (find-insn 'isa.usse::usse 'isa.usse::vtst)))))
(defun usseair-arith-p (k)
  "1 when K is one of the float arithmetic instructions in this slice"
  (declare (type s32 k))
  (if (or (= k +usseair-vmad2+) (= k +usseair-vmad+)
          (= k +usseair-nmad-mul+) (= k +usseair-nmad-add+) (= k +usseair-nmad-frc+)
          (= k +usseair-nmad-min+) (= k +usseair-nmad-max+))
      1 0))
(defun usseair-op-class (k)
  "the translator class of instruction index K: 0 not in the slice, 1 VMOV, 2 float arithmetic, 3 VCOMP,
   4 VBW, 5 VMOVC, 6 I16MAD/I32MAD (SRCN), 7 I32MAD2/I32MAD2-SN (SRC), 8 VTSTMSK, 9 VTST"
  (declare (type s32 k))
  (cond ((= k +usseair-vmov+) 1)
        ((= (usseair-arith-p k) 1) 2)
        ((or (= k +usseair-vcomp-rcp+) (= k +usseair-vcomp-rsq+)
             (= k +usseair-vcomp-log+) (= k +usseair-vcomp-exp+)) 3)
        ((or (= k +usseair-vbw-and+) (= k +usseair-vbw-or+) (= k +usseair-vbw-xor+)
             (= k +usseair-vbw-shl+) (= k +usseair-vbw-rol+) (= k +usseair-vbw-rol16+)
             (= k +usseair-vbw-shr+) (= k +usseair-vbw-asr+)) 4)
        ((= k +usseair-vmovc+) 5)
        ((or (= k +usseair-i16mad+) (= k +usseair-i32mad+)) 6)
        ((or (= k +usseair-i32mad2+) (= k +usseair-i32mad2-sn+)) 7)
        ((= k +usseair-vtstmsk+) 8)
        ((= k +usseair-vtst+) 9)
        (t 0)))

;;; ---- the banks: one AIR id per 32-bit word, sixteen banks of 256 ------------------------------
(defparameter *usseair-bank* (make-array 4096 :element-type 'u32 :initial-element 0))
(defparameter *usseair-cpu* (isa.usse:make-usse) "the scratch invocation the operand decode fills")
(defparameter *usseair-src* (make-array 4 :element-type 'u32 :initial-element 0)
  "the instruction's source slots, by slot number")
(defparameter *usseair-pred* (make-array 4 :element-type 'u32 :initial-element 0)
  "the predicate registers P0-P3 as scalar i32 AIR ids; 0 means the constant zero")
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

(defun usseair-splat-i32 (sh x)
  "the v4i32 of the scalar i32 id X in every lane"
  (declare (type isa.air:air-shader sh) (type u32 x))
  (let ((v (isa.air::ais-undef sh isa.air::+aty-v4i32+)))
    (declare (type u32 v))
    (dotimes (c 4)
      (setq v (isa.air::ais-insertelt sh isa.air::+aty-v4i32+ v x (isa.air::ais-const-i32 sh c))))
    v))

(defun usseair-splat-f32 (sh x)
  "the v4f32 of the scalar f32 id X in every lane"
  (declare (type isa.air:air-shader sh) (type u32 x))
  (let ((v (isa.air::ais-undef sh isa.air::+aty-v4f32+)))
    (declare (type u32 v))
    (dotimes (c 4)
      (setq v (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ v x (isa.air::ais-const-i32 sh c))))
    v))

(defun usseair-int-type-p (ty)
  "1 when T is a 32-bit, 16-bit or 8-bit integer type this translator packs"
  (declare (type u32 ty))
  (if (or (= ty 0) (= ty 1) (= ty 2) (= ty 6) (= ty 7) (= ty 8)) 1 0))

(defun usseair-load-type (bank ty)
  "the type USSE-LOAD reads from BANK for type TY: the internal bank's type is normalized"
  (declare (type u32 bank ty))
  (if (= bank 4)
      (cond ((= ty 4) 5)
            ((or (= ty 0) (= ty 1)) 2)
            ((or (= ty 6) (= ty 7)) 8)
            (t ty))
      ty))

(defun usseair-src-per (ty)
  "the components one 32-bit word holds in type TY"
  (declare (type u32 ty))
  (cond ((or (= ty 1) (= ty 7)) 2)
        ((or (= ty 0) (= ty 6)) 4)
        (t 1)))

(defun usseair-src-bits (ty)
  "the bits of one component in type TY"
  (declare (type u32 ty))
  (cond ((or (= ty 0) (= ty 6)) 8)
        ((or (= ty 1) (= ty 7)) 16)
        (t 32)))

(defun usseair-extract-int (sh wi ty at)
  "the component AT of the i32 word id WI in integer type TY, sign-extended when signed"
  (declare (type isa.air:air-shader sh) (type u32 wi ty at))
  (let ((bits (usseair-src-bits ty)))
    (declare (type u32 bits))
    (if (= bits 32)
        wi
        (let* ((mask (if (= bits 16) #xFFFF #xFF))
               (signed (or (= ty 0) (= ty 1)))
               (shifted (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-lshr+ wi
                                            (isa.air::ais-const-i32 sh (wrap 32 (* at bits)))))
               (masked (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-and+ shifted
                                           (isa.air::ais-const-i32 sh mask))))
          (declare (type u32 shifted masked))
          (if signed
              (let ((l (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-shl+ masked
                                           (isa.air::ais-const-i32 sh (wrap 32 (- 32 bits))))))
                (declare (type u32 l))
                (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-ashr+ l
                                    (isa.air::ais-const-i32 sh (wrap 32 (- 32 bits)))))
              masked)))))

(defun usseair-modify-i32 (sh x flags)
  "the scalar i32 id X with integer flags FLAGS: absolute value, then two's complement negation"
  (declare (type isa.air:air-shader sh) (type u32 x flags))
  (let ((v x))
    (declare (type u32 v))
    (when (logtest flags 1)
      (let ((neg (isa.air::ais-icmp sh isa.air::+aty-i1+ isa.air::+icmp-slt+ v
                                    (isa.air::ais-const-i32 sh 0))))
        (setq v (isa.air::ais-select sh isa.air::+aty-i32+ neg
                                     (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-sub+
                                                         (isa.air::ais-const-i32 sh 0) v)
                                     v))))
    (when (logtest flags 2)
      (setq v (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-sub+
                                  (isa.air::ais-const-i32 sh 0) v)))
    v))

(defun usseair-source-i4 (sh cpu k)
  "source slot K as a v4i32: the swizzled components of its bank, immediate, constants or internal
   registers in the integer type USSE-LOAD gives, its modifiers applied; 0 and a nonzero *USSEAIR-WHY*
   when it cannot be read"
  (declare (type isa.air:air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
  (let* ((o (isa.usse::usse-ops cpu))
         (bank (aref (isa.usse::uo-bank o) k))
         (num (aref (isa.usse::uo-num o) k))
         (raw (aref (isa.usse::uo-type o) k))
         (type (usseair-load-type bank raw))
         (swz (aref (isa.usse::uo-swz o) k))
         (flags (aref (isa.usse::uo-flags o) k))
         (per (usseair-src-per type))
         (vec (isa.air::ais-undef sh isa.air::+aty-v4i32+)))
    (declare (type (unsigned-byte 8) bank raw type flags)
             (type (unsigned-byte 16) num swz)
             (type u32 per vec))
    (cond
      ((/= (usseair-int-type-p type) 1) (setq *usseair-why* 4))
      ((and (> bank 4) (/= bank 8)) (setq *usseair-why* 4))
      ((and (= bank 4) (> num 3)) (setq *usseair-why* 4))
      (t
       (let ((base (if (= bank 4) (* 4 num) num)))
         (declare (type u32 base))
         (dotimes (c 4)
           (let ((ch (ldb (byte 4 (* 4 c)) swz))
                 (val 0)
                 (entry 0))
             (declare (type u32 ch val entry))
             (cond
               ((<= ch 3)
                (if (= bank 8)
                    (setq val (isa.air::ais-const-i32 sh (wrap 32 num)))
                    (let* ((wid (wrap 32 (+ base (floor ch per))))
                           (wi (isa.air::ais-cast sh isa.air::+aty-i32+ isa.air::+cast-bitcast+
                                                  (usseair-word sh bank wid))))
                      (declare (type u32 wid wi))
                      (setq val (usseair-extract-int sh wi type (mod ch per))))))
               ((<= ch 7)
                (case ch (4 (setq entry 0)) (5 (setq entry 1)) (6 (setq entry 2)) (t (setq entry 0)))
                (setq val (isa.air::ais-const-i32 sh entry)))
               (t (setq *usseair-why* 3)))
             (when (= *usseair-why* 0)
               (setq val (usseair-modify-i32 sh val flags))
               (setq vec (isa.air::ais-insertelt
                          sh isa.air::+aty-v4i32+ vec val
                          (isa.air::ais-const-i32 sh c)))))))))
    vec))

(defun usseair-source-bits (sh cpu k)
  "source slot K as the v4i32 word bits the VTST and VTSTMSK plans read, with its modifiers applied"
  (declare (type isa.air:air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
  (let* ((o (isa.usse::usse-ops cpu))
         (bank (aref (isa.usse::uo-bank o) k))
         (ty (usseair-load-type bank (aref (isa.usse::uo-type o) k)))
         (v 0))
    (declare (type (unsigned-byte 8) bank ty) (type u32 v))
    (cond
      ((= ty 5)
       (let ((fv (usseair-source-v4 sh cpu k)))
         (declare (type u32 fv))
         (when (= *usseair-why* 0)
           (setq v (isa.air::ais-cast sh isa.air::+aty-v4i32+ isa.air::+cast-bitcast+ fv)))))
      ((= (usseair-int-type-p ty) 1) (setq v (usseair-source-i4 sh cpu k)))
      (t (setq *usseair-why* 4)))
    v))

(defun usseair-source-f32-comp (sh cpu k)
  "source slot K's component UO-COMP, splatted: the scalar source VCOMP reads"
  (declare (type isa.air:air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
  (let* ((o (isa.usse::usse-ops cpu))
         (c (logand (isa.usse::uo-comp o) 3))
         (vec (usseair-source-v4 sh cpu k)))
    (declare (type u32 c vec))
    (when (= *usseair-why* 0)
      (let ((x (isa.air::ais-extractelt sh isa.air::+aty-f32+ vec (isa.air::ais-const-i32 sh c))))
        (declare (type u32 x))
        (setq vec (usseair-splat-f32 sh x))))
    vec))

(defun usseair-source-i4-comp (sh cpu k)
  "source slot K's component UO-SEL(k), splatted: the source USSE-SRCN reads"
  (declare (type isa.air:air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
  (let* ((o (isa.usse::usse-ops cpu))
         (c (logand (aref (isa.usse::uo-sel o) k) 3))
         (vec (usseair-source-i4 sh cpu k)))
    (declare (type u32 c vec))
    (when (= *usseair-why* 0)
      (let ((x (isa.air::ais-extractelt sh isa.air::+aty-i32+ vec (isa.air::ais-const-i32 sh c))))
        (declare (type u32 x))
        (setq vec (usseair-splat-i32 sh x))))
    vec))

(defun usseair-vbw-src (sh cpu insn)
  "VBW's second operand as a v4i32: src2 rotated left by rot and inverted, or the immediate so"
  (declare (type isa.air:air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
  (let* ((o (isa.usse::usse-ops cpu))
         (bits (if (= (ldb (byte 1 34) insn) 1) 16 32))
         (rot (ldb (byte 5 38) insn))
         (invert (ldb (byte 1 43) insn))
         (b0 0)
         (res 0))
    (declare (type u32 bits rot invert b0 res))
    (cond
      ((and (= (ldb (byte 1 48) insn) 1) (= (aref (isa.usse::uo-bank o) 3) 8))
       (setq b0 (isa.air::ais-const-i32
                 sh (wrap 32 (logior (ash (ldb (byte 2 36) insn) 14)
                                     (ash (ldb (byte 7 14) insn) 7)
                                     (ldb (byte 7 0) insn))))))
      (t
       (let ((v (usseair-source-i4 sh cpu 3)))
         (declare (type u32 v))
         (when (= *usseair-why* 0)
           (setq b0 (isa.air::ais-extractelt sh isa.air::+aty-i32+ v
                                             (isa.air::ais-const-i32 sh 0)))))))
    (when (= *usseair-why* 0)
      (let* ((maskbits (if (= bits 16) 15 31))
             (nval (logand rot maskbits))
             (rval (logand (wrap 32 (- bits nval)) maskbits))
             (x (if (= bits 16)
                    (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-and+ b0
                                        (isa.air::ais-const-i32 sh #xFFFF))
                    b0))
             (l (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-shl+ x
                                    (isa.air::ais-const-i32 sh nval)))
             (r (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-lshr+ x
                                    (isa.air::ais-const-i32 sh rval))))
        (declare (type u32 maskbits nval rval x l r))
        (setq res (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-or+ l r))))
    (when (= *usseair-why* 0)
      (when (= bits 16)
        (setq res (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-and+ res
                                      (isa.air::ais-const-i32 sh #xFFFF))))
      (when (= invert 1)
        (setq res (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-xor+ res
                                      (isa.air::ais-const-i32 sh #xFFFFFFFF))))
      (when (= bits 16)
        (setq res (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-and+ res
                                      (isa.air::ais-const-i32 sh #xFFFF)))))
    (if (= *usseair-why* 0) (usseair-splat-i32 sh res) 0)))

(defun usseair-store-int (sh v bank num mask type)
  "V's masked components into BANK at NUM in integer TYPE, packed into the bank's 32-bit words"
  (declare (type isa.air:air-shader sh) (type u32 v bank num mask type))
  (let ((base (if (= bank 4) (* 4 num) num))
        (per (usseair-src-per type))
        (bits (usseair-src-bits type))
        (nwords (if (or (= type 2) (= type 8)) 4 (if (or (= type 1) (= type 7)) 2 1))))
    (declare (type u32 base per bits nwords))
    (dotimes (g nwords)
      (let ((word 0) (any 0) (c0 (* g per)) (c1 (* (+ g 1) per)))
        (declare (type u32 word any c0 c1))
        (when (> c1 4) (setq c1 4))
        (setq word (isa.air::ais-cast sh isa.air::+aty-i32+ isa.air::+cast-bitcast+
                                      (usseair-word sh bank (wrap 32 (+ base g)))))
        (dotimes (c 4)
          (when (and (>= c c0) (< c c1) (logbitp c mask))
            (let* ((x (isa.air::ais-extractelt sh isa.air::+aty-i32+ v
                                               (isa.air::ais-const-i32 sh c)))
                   (wide (if (= bits 32) x
                             (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-and+ x
                                                 (isa.air::ais-const-i32
                                                  sh (if (= bits 16) #xFFFF #xFF)))))
                   (at (* (- c c0) bits))
                   (shifted (if (= at 0) wide
                                (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-shl+ wide
                                                    (isa.air::ais-const-i32 sh (wrap 32 at))))))
              (declare (type u32 x wide at shifted))
              (if (= bits 32)
                  (setq word shifted)
                  (let ((fldmask (ash (if (= bits 16) #xFFFF #xFF) at)))
                    (declare (type u32 fldmask))
                    (setq word (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-and+ word
                                                   (isa.air::ais-const-i32
                                                    sh (logxor #xFFFFFFFF (wrap 32 fldmask)))))
                    (setq word (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-or+
                                                   word shifted))))
              (setq any 1))))
        (when (= any 1)
          (setf (aref *usseair-bank* (+ (* bank 256) (+ base g)))
                (isa.air::ais-cast sh isa.air::+aty-f32+ isa.air::+cast-bitcast+ word)))))
  nil))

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
   registers 0-15, 28 P0-P3 (1.0 bits when set, else zero)"
  (declare (type isa.air:air-shader sh))
  (dotimes (s 29)
    (let ((v 0))
      (declare (type u32 v))
      (if (= s 28)
          (let ((mask (isa.air::ais-undef sh isa.air::+aty-v4i32+)))
            (declare (type u32 mask))
            (dotimes (p 4)
              (let ((pv (aref *usseair-pred* p)) (w 0))
                (declare (type u32 pv w))
                (if (= pv 0)
                    (setq w (isa.air::ais-const-i32 sh 0))
                    (setq w (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-mul+ pv
                                                (isa.air::ais-const-i32 sh #x3F800000))))
                (setq mask (isa.air::ais-insertelt sh isa.air::+aty-v4i32+ mask w
                                                    (isa.air::ais-const-i32 sh p)))))
            (setq v (isa.air::ais-cast sh isa.air::+aty-v4f32+ isa.air::+cast-bitcast+ mask)))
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
    (dotimes (p 4) (setf (aref *usseair-pred* p) 0))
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
          ((= (usseair-op-class k) 0)
           (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
          (t
           (isa.usse:usse-reset cpu 0)
           (isa.usse:usse-execute cpu w)
           (setq o (isa.usse::usse-ops cpu)
                 bank (aref (isa.usse::uo-bank o) 0) num (aref (isa.usse::uo-num o) 0)
                 mask (isa.usse::uo-mask o))
           (let* ((cls (usseair-op-class k))
                  (dt (aref (isa.usse::uo-type o) 0))
                  (dtype (usseair-load-type bank dt))
                  (intdt (usseair-int-type-p dtype)))
             (declare (type s32 cls) (type (unsigned-byte 8) dt dtype)
                      (type u32 intdt))
             (cond
               ((/= (isa.usse::uo-count o) 0)
                (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
               ((if (= cls 9)
                    nil
                    (or (> bank 4) (and (= bank 4) (> num 3))
                        (if (or (= cls 4) (= cls 6) (= cls 7))
                            (/= intdt 1)
                            (if (= cls 8)
                                (if (= dt 5) nil (/= intdt 1))
                                (/= dt 5)))))
                (setq *usseair-why* 4 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
               (t
                (cond
                  ((= cls 1) (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2)))
                  ((= cls 2)
                   (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2)
                         (aref *usseair-src* 3) (usseair-source-v4 sh cpu 3))
                   (when (or (= k +usseair-vmad2+) (= k +usseair-vmad+))
                     (setf (aref *usseair-src* 1) (usseair-source-v4 sh cpu 1))))
                  ((= cls 3)
                   (setf (aref *usseair-src* 2) (usseair-source-f32-comp sh cpu 2)))
                  ((= cls 4)
                   (setf (aref *usseair-src* 2) (usseair-source-i4 sh cpu 2)
                         (aref *usseair-src* 3) (usseair-vbw-src sh cpu w)))
                  ((= cls 5)
                   ;; VMOVC's plan is a word plan: its float sources are the words' bits
                   (dotimes (s 3)
                     (setq v (usseair-source-v4 sh cpu (+ s 1)))
                     (setf (aref *usseair-src* (+ s 1))
                           (isa.air::ais-cast sh isa.air::+aty-v4i32+ isa.air::+cast-bitcast+ v))))
                  ((= cls 6)
                   (setf (aref *usseair-src* 1) (usseair-source-i4-comp sh cpu 1)
                         (aref *usseair-src* 2) (usseair-source-i4-comp sh cpu 2)
                         (aref *usseair-src* 3) (usseair-source-i4-comp sh cpu 3)))
                  ((or (= cls 8) (= cls 9))
                   (setf (aref *usseair-src* 2) (usseair-source-bits sh cpu 2)
                         (aref *usseair-src* 3) (usseair-source-bits sh cpu 3)))
                  (t
                   (setf (aref *usseair-src* 1) (usseair-source-i4 sh cpu 1)
                         (aref *usseair-src* 2) (usseair-source-i4 sh cpu 2)
                         (aref *usseair-src* 3) (usseair-source-i4 sh cpu 3))))
                (if (/= *usseair-why* 0)
                    (setq *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1))
                    (progn
                      (setq v (usseair-plan-src sh k *usseair-src* cpu w))
                      (cond
                        ((= v 0)
                         (setq *usseair-why* 3 *usseair-refused-at* pc
                               *usseair-refused* (+ *usseair-refused* 1)))
                        ((= cls 9)
                         (let ((chan (ldb (byte 3 +usseair-vtst-chan+) w))
                               (pn (ldb (byte 2 +usseair-vtst-pdst+) w)))
                           (declare (type u32 chan pn))
                           (if (and (< chan 4) (< pn 4))
                               (progn
                                 (setf (aref *usseair-pred* pn)
                                       (isa.air::ais-extractelt
                                        sh isa.air::+aty-i32+ v (isa.air::ais-const-i32 sh chan)))
                                 (setq *usseair-steps* (+ *usseair-steps* 1)))
                               (setq *usseair-why* 3 *usseair-refused-at* pc
                                     *usseair-refused* (+ *usseair-refused* 1)))))
                        (t
                         (if (or (= cls 5) (and (= cls 8) (= dt 5)))
                             (setq v (isa.air::ais-cast sh isa.air::+aty-v4f32+ isa.air::+cast-bitcast+ v)))
                         (if (= intdt 1)
                             (usseair-store-int sh v bank num mask dtype)
                             (usseair-store sh v bank num mask))
                         (setq *usseair-steps* (+ *usseair-steps* 1)))))))))))))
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
