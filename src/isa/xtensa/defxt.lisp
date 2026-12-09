;;;; defxt.lisp - Xtensa encodings in the manual's formats, in either byte order, and DEFXT, an instruction with its semantics.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The instruction word. An instruction is 24 bits, or 16 bits with the
;;;; Code Density Option [XTISA] 3.5.4, 7.1. The step reads three bytes at
;;;; the PC as one 24-bit word in the configuration's byte order: little-
;;;; endian, the first byte is bits 7..0; big-endian, the first byte is bits
;;;; 23..16 (exec.lisp, XTENSA-FETCH). A 16-bit instruction is then the
;;;; word's first two bytes, and the third byte (the next instruction's) is
;;;; not decoded.
;;;;
;;;; The formats [XTISA] 7.1. "Each chart shows both big-endian and
;;;; little-endian encodings ... The vertical bars in the formats indicate
;;;; the points at which the opcode is separated, reversed in order, and
;;;; reassembled to arrive at the opposite endianness format" [XTISA] 7.1.
;;;; So a format is a list of units, each with its width; the little-endian
;;;; word lists the units from bit 23 down (the manual's "Little End."
;;;; charts), and the big-endian word is the same units in the reverse
;;;; order, each unit's own bits kept in their order:
;;;;
;;;;   RRR    op2 op1 r s t op0          (4 4 4 4 4 4)
;;;;   RRI8   imm8 r s t op0             (8 4 4 4 4)
;;;;   RI16   imm16 t op0                (16 4 4)
;;;;   RSR    op2 op1 sr t op0           (4 4 8 4 4)
;;;;   CALL   offset n op0               (18 2 4)
;;;;   CALLX  op2 op1 r s m n op0        (4 4 4 4 2 2 4)
;;;;   BRI8   imm8 r s m n op0           (8 4 4 2 2 4)
;;;;   BRI12  imm12 s m n op0            (12 4 2 2 4)
;;;;   RRRN   r s t op0                  (4 4 4 4), 16 bits
;;;;   RI7    imm7[3:0] s (i imm7[6:4]) op0       16 bits, the third unit
;;;;   RI6    imm6[3:0] s (i z imm6[5:4]) op0     one unit of 4 bits
;;;;
;;;; A 16-bit format has an undecoded unit of 8 bits before it (little-
;;;; endian: bits 23..16) or after it (big-endian: bits 7..0).
;;;;
;;;; An encoding names its format and gives each unit: an integer (fixed
;;;; bits), a symbol (a field of the unit's width), or a list of parts
;;;; ((value-or-field width) ...) whose widths make the unit's; the symbol _
;;;; is bits that are not decoded:
;;;;
;;;;   (:rrr 8 0 r s t 0)                         ADD
;;;;   (:rrr ((0 3) (sahi 1)) 1 r s salo 0)       SLLI
;;;;
;;;; The semantics: (defxt name encoding options... body). Options:
;;;;
;;;;   (:feature f...)   the instruction exists only in a configuration with
;;;;                     these options (core's definsn, model.lisp)
;;;;   (:asm "mnemonic" operand...)   the assembler's operands (asm.lisp)
;;;;   (:doc "...")
;;;;   (:ar f...)        the fields that name an AR: the window overflow
;;;;                     test of [XTISA] 4.7.1.3 for the highest of them
;;;;                     (state.lisp, WINDOW-CHECK)
;;;;   (:quad form)      the quad of that test given as a form (CALLn,
;;;;                     ENTRY: the manual's WindowCheck arguments)
;;;;   (:privileged)     a privileged instruction: in a ring other than 0
;;;;                     a privileged instruction exception [XTISA] 4.4.1.5
;;;;
;;;; The body runs in a block XT-SEM, which a raise leaves (state.lisp).

(in-package :isa.xtensa)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *xt-formats*
    '((:rrr 4 4 4 4 4 4) (:rri4 4 4 4 4 4 4) (:rri8 8 4 4 4 4) (:ri16 16 4 4) (:rsr 4 4 8 4 4)
      (:call 18 2 4) (:callx 4 4 4 4 2 2 4) (:bri8 8 4 4 2 2 4) (:bri12 12 4 2 2 4)
      (:rrrn 4 4 4 4) (:ri7 4 4 4 4) (:ri6 4 4 4 4))
    "each format and its units' widths, the little-endian word's order (from bit 23 down)")

  (defun xt-narrow-format-p (format) (member format '(:rrrn :ri7 :ri6)))

  (defun xt-unit-string (unit width)
    "UNIT of WIDTH bits as an encoding string's part"
    (flet ((part (v w)
             (cond ((integerp v)
                    (unless (< v (ash 1 w)) (error "defxt: ~D does not fit ~D bits" v w))
                    (format nil "~v,'0B" w v))
                   ((and (symbolp v) (string= (symbol-name v) "_")) (make-string w :initial-element #\-))
                   ((symbolp v) (format nil "~(~A~):~D" v w))
                   (t (error "defxt: bad part ~S" v)))))
      (if (consp unit)
          (progn
            (unless (= (reduce #'+ unit :key #'second) width)
              (error "defxt: the unit ~S is not ~D bits" unit width))
            (format nil "~{~A~^ ~}" (mapcar (lambda (p) (part (first p) (second p))) unit)))
          (part unit width))))

  (defun xt-encoding (spec &optional (big (xt-big-p)))
    "the 24-bit encoding string of SPEC ((format unit...)) in the configuration's byte order (BIG: big-endian)"
    (let* ((widths (or (cdr (assoc (first spec) *xt-formats*))
                       (error "defxt: no format ~S" (first spec))))
           (units (rest spec)))
      (unless (= (length widths) (length units))
        (error "defxt: the format ~S has ~D units: ~S" (first spec) (length widths) spec))
      (let ((parts (mapcar #'xt-unit-string units widths)))
        (when (xt-narrow-format-p (first spec))
          (push "--------" parts))
        (format nil "~{~A~^ | ~}" (if big (reverse parts) parts)))))

  (defun xt-ar-quad (fields)
    "the quad of the highest AR of FIELDS, a form"
    (cond ((null fields) 0)
          ((null (cdr fields)) `(ash ,(first fields) -2))
          (t `(max ,@(mapcar (lambda (f) `(ash ,f -2)) fields))))))

(defmacro defxt (name spec &rest options-and-body)
  (let ((opts nil) (ar nil) (quad nil) (priv nil) (body options-and-body))
    (loop while (and (consp (car body)) (keywordp (caar body)))
          do (let ((o (pop body)))
               (case (car o)
                 (:ar (setq ar (cdr o)))
                 (:quad (setq quad (second o)))
                 (:privileged (setq priv t))
                 (t (push o opts)))))
    (setq opts (nreverse opts))
    (let* ((q (or quad (xt-ar-quad ar)))
           (b (if (eql q 0) `(progn ,@body) `(window-check ,q ,@body))))
      (when priv (setq b `(privileged ,b)))
      `(definsn xtensa ,name ,(xt-encoding spec) ,@opts
         (block xt-sem ,b 0)))))

;; the same body for several instructions: (defxt* ((name spec) ...) options... body)
(defmacro defxt* (names-and-specs &rest options-and-body)
  `(progn ,@(mapcar (lambda (n) `(defxt ,(first n) ,(second n) ,@options-and-body)) names-and-specs)))

;;; ---- immediates [XTISA] 7.2, 6 ----------------------------------------------------

;; B4CONST and B4CONSTU: the branch-immediate tables [XTISA] 6, BEQI, BLTUI
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *b4const* '(-1 1 2 3 4 5 6 7 8 10 12 16 32 64 128 256))
  (defparameter *b4constu* '(32768 65536 2 3 4 5 6 7 8 10 12 16 32 64 128 256)))

(defmacro b4const (r)
  `(case ,r ,@(loop for v in *b4const* for i from 0 collect `(,i ,(wrap 32 v))) (t 0)))
(defmacro b4constu (r)
  `(case ,r ,@(loop for v in *b4constu* for i from 0 collect `(,i ,v)) (t 0)))

;; a branch's target: the instruction's address + 4 + OFFSET [XTISA] 6, BEQ
(defmacro br-target (offset) `(pc-rel (+ 4 ,offset)))

;; an AR as a signed 32-bit integer
(defmacro sar32 (n) `(sext 32 (reg ar ,n)))
