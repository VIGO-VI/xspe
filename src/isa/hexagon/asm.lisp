;;;; asm.lisp - a Hexagon packet assembler at transpile time, for tests and programs, from the generated encodings.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; (hex-assemble m packets org) -> the 32-bit words of PACKETS placed at
;;;; ORG, for model M (a keyword). PACKETS is a list of
;;;;
;;;;   label                       a symbol: the address of the next packet
;;;;   (flags... insn...)          a packet. Flags: :endloop0 :endloop1
;;;;                               (the parse bits 10 in word 0 or 1; the
;;;;                               packet needs the words)
;;;;   (.word v)                   a word of data
;;;;
;;;; An instruction is (NAME key value ...), NAME as in gen/ (A2_add), a key
;;;; the field's letter: (A2_add :d 1 :s 2 :t 3) is R1=add(R2,R3). A
;;;; register is its number (R16 for a field of R0-R7 and R16-R23 is 16; a
;;;; pair by its low register); a predicate, M or C register its number; an
;;;; N field (.new) the field's bits as encoded (the distance back times
;;;; 2). An immediate is :i (the first) or :j (the second), its value
;;;; before the scale (#s11:2 takes a multiple of 4) or a label (a
;;;; PC-relative one: the label less the packet's address). When the
;;;; extendable immediate does not fit, an A4_ext word comes before the
;;;; instruction, with the value's bits 31-6 [QEMUHEX] (decode.c,
;;;; apply_extender). A duplex is (:duplex slot1-insn slot0-insn), a
;;;; packet's last word.
;;;;
;;;; Labels are resolved in a second pass: a PC-relative immediate to a
;;;; label is not extended.

(in-package :isa.hexagon)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun hex-asm-field (i letter)
    "(lsb width) of field LETTER of instruction I in its definsn word"
    (let ((f (find letter (hex-enc-fields (hx i :encoding)) :key #'first :test #'string=)))
      (and f (list (third f) (second f)))))

  (defun hex-asm-reg (spec n)
    "the field value of register N for register operand SPEC (kind id width)"
    (destructuring-bind (kind id width &rest r) spec
      (declare (ignore r))
      (let ((pair (= (length (symbol-name id)) 2)))
        (cond ((and (eq kind :r) (= width 16))
               (cond ((< n 8) n) ((<= 16 n 23) (- n 8)) (t (error "hex-assemble: R~D is not in R0-R7, R16-R23" n))))
              ((and (eq kind :r) (= width 8) pair)
               (cond ((and (evenp n) (< n 8)) (/ n 2)) ((and (evenp n) (<= 16 n 22)) (/ (- n 8) 2))
                     (t (error "hex-assemble: R~D:~D is not a pair of the 8" (1+ n) n))))
              (t n)))))

  (defun hex-asm-insn (name args pc labels)
    "(values word extender-word-or-nil) of instruction NAME at the packet PC"
    (let* ((i (or (hex-insn-info name) (error "hex-assemble: no instruction ~S" name)))
           (enc (hx i :encoding))
           (word (let ((m 0))
                   (loop for tok in (hex-split enc)
                         do (if (position #\: tok)
                                (setq m (ash m (parse-integer tok :start (1+ (position #\: tok)))))
                                (loop for c across tok do (setq m (+ (* m 2) (if (char= c #\1) 1 0))))))
                   m))
           (ext nil)
           (exti (hex-extended-imm (hx i :sem))))
      (loop for (key v) on args by #'cddr
            do (let* ((letter (string-downcase (symbol-name key)))
                      (im (find (string-upcase letter) (hx i :imms) :key (lambda (x) (symbol-name (fourth x))) :test #'string=)))
                 (if im
                     (destructuring-bind (type bits shift field) im
                       (let* ((val (cond ((not (symbolp v)) v)
                                         ((eq labels :first) 0)
                                         (t (- (or (cdr (assoc v labels)) (error "hex-assemble: no label ~S" v)) pc))))
                              (signed (member type '(:s :r :m)))
                              (csym (string-upcase (format nil "~(~A~)~(~A~)V" type field)))
                              (fits (let ((x (ash val (- shift))))
                                      (and (= (mod val (ash 1 shift)) 0)
                                           (if signed (<= (- (ash 1 (1- bits))) x (1- (ash 1 (1- bits))))
                                               (<= 0 x (1- (ash 1 bits)))))))
                              (raw (cond (fits (ldb (byte bits 0) (ash val (- shift))))
                                         ((equal exti csym)
                                          (setq ext (ldb (byte 26 6) val))
                                          (ldb (byte 6 0) val))
                                         (t (error "hex-assemble: ~S ~S=~D does not fit #~(~A~)~D:~D" name key val type bits shift))))
                              (pieces (hex-imm-pieces enc (string-downcase (symbol-name field))))
                              (at bits))
                         (dolist (p pieces)
                           (let ((f (hex-asm-field i (first p))))
                             (decf at (second p))
                             (setq word (dpb (ldb (byte (second p) at) raw) (byte (second f) (first f)) word))))))
                     (let ((f (hex-asm-field i letter))
                           (spec (find-if (lambda (r) (string= (subseq (string-downcase (symbol-name (second r))) 0 1) letter))
                                          (hx i :regs))))
                       (unless f (error "hex-assemble: ~S has no field ~S" name key))
                       (setq word (dpb (if spec (hex-asm-reg spec v) v) (byte (second f) (first f)) word))))))
      (values word (and ext (values (hex-asm-insn 'a4_ext (list :i (ash ext 6)) 0 nil))))))

  (defun hex-sub-group (i)
    (ecase (hx i :class) (:sub-a 0) (:sub-l1 1) (:sub-l2 2) (:sub-s1 3) (:sub-s2 4)))

  (defun hex-duplex-word (slot1 slot0 pc labels)
    "the duplex word of sub-instructions SLOT1 and SLOT0"
    (let* ((i1 (hex-insn-info (first slot1))) (i0 (hex-insn-info (first slot0)))
           (g1 (hex-sub-group i1)) (g0 (hex-sub-group i0))
           (iclass (loop for c below 15
                         when (and (= (ldb (byte 4 (* 4 c)) +duplex-slot1+) g1) (= (ldb (byte 4 (* 4 c)) +duplex-slot0+) g0))
                           return c)))
      (unless iclass (error "hex-assemble: no duplex of groups ~D (slot 1) and ~D (slot 0)" g1 g0))
      (multiple-value-bind (w1 e1) (hex-asm-insn (first slot1) (rest slot1) pc labels)
        (multiple-value-bind (w0) (hex-asm-insn (first slot0) (rest slot0) pc labels)
          (values (logior (ash (ldb (byte 3 1) iclass) 29) (ash (ldb (byte 13 0) w1) 16)
                          (ash (ldb (byte 1 0) iclass) 13) (ldb (byte 13 0) w0))
                  e1)))))

  (defun hex-asm-packet (p pc labels)
    "the words of packet P at PC, the parse bits set"
    (let ((flags (remove-if-not #'keywordp p)) (insns (remove-if #'keywordp p)) (words nil) (duplex nil))
      (dolist (x insns)
        (if (eq (first x) :duplex)
            (multiple-value-bind (w e) (hex-duplex-word (second x) (third x) pc labels)
              (when e (push e words))
              (push w words) (setq duplex t))
            (multiple-value-bind (w e) (hex-asm-insn (first x) (rest x) pc labels)
              (when e (push e words))
              (push w words))))
      (setq words (nreverse words))
      (when (> (length words) 4) (error "hex-assemble: a packet of ~D words" (length words)))
      (loop for k from 0 for w in words
            collect (cond ((= k (1- (length words))) (if duplex w (dpb 3 (byte 2 14) w)))
                          ((or (and (= k 0) (member :endloop0 flags)) (and (= k 1) (member :endloop1 flags)))
                           (dpb 2 (byte 2 14) w))
                          (t (dpb 1 (byte 2 14) w))))))

  (defun hex-assemble (m packets org)
    "PACKETS (the header) as 32-bit words from ORG, for model M"
    (declare (ignore m))
    (let ((labels nil) (addr org) (out nil))
      (dolist (p packets)
        (cond ((symbolp p) (push (cons p addr) labels))
              ((eq (first p) '.word) (incf addr 4))
              (t (incf addr (* 4 (length (hex-asm-packet p addr :first)))))))
      (setq addr org)
      (dolist (p packets (nreverse out))
        (cond ((symbolp p) nil)
              ((eq (first p) '.word) (push (ldb (byte 32 0) (second p)) out) (incf addr 4))
              (t (dolist (w (hex-asm-packet p addr labels))
                   (push w out) (incf addr 4))))))))
