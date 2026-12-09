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

;;; ---- the text of an instruction (tests, listings) --------------------------------------------
;;;
;;; (hex-render name word pc) -> instruction NAME's syntax (gen/'s
;;; :syntax, QEMU's) with WORD's operands, the form the encoding test
;;; compares with llvm-mc's: lower case, no spaces and no #, each number
;;; as an unsigned decimal of 32 bits. A register is r<n>, a pair
;;; r<n+1>:<n>, P p<n>, M m<n>, a control register by LLVM's name
;;; (*hex-ctrl-names*), a system or guest register by LLVM's name
;;; (*hex-sys-names*, *hex-guest-names*) or s<n> / g<n>; an immediate its value, a PC-relative one PC plus
;;; its value (EXT: the extender's, when the immediate is the extended
;;; one); an N field (.new) r<NREG>, the producer's register the packet
;;; decoder found. For a sub-instruction WORD is its 16-bit word.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *hex-ctrl-names*
    '((0 . "sa0") (1 . "lc0") (2 . "sa1") (3 . "lc1") (4 . "p3:0") (6 . "m0") (7 . "m1") (8 . "usr")
      (9 . "pc") (10 . "ugp") (11 . "gp") (12 . "cs0") (13 . "cs1") (14 . "upcyclelo") (15 . "upcyclehi")
      (16 . "framelimit") (17 . "framekey") (18 . "pktcountlo") (19 . "pktcounthi") (30 . "utimerlo")
      (31 . "utimerhi")))

  ;; the system (S) and guest (G) registers LLVM names (llvm-mc 23.1.2's
  ;; disassembly of r0 = sN and r0 = gN, [LLVMMC-HEX]); the others are sN, gN
  (defparameter *hex-sys-names*
    '((0 . "sgp0") (1 . "sgp1") (2 . "stid") (3 . "elr") (4 . "badva0") (5 . "badva1") (6 . "ssr")
      (7 . "ccr") (8 . "htid") (9 . "badva") (10 . "imask") (16 . "evb") (17 . "modectl") (18 . "syscfg")
      (21 . "vid") (27 . "cfgbase") (28 . "diag") (29 . "rev") (30 . "pcyclelo") (31 . "pcyclehi")
      (32 . "isdbst") (33 . "isdbcfg0") (34 . "isdbcfg1") (36 . "brkptpc0") (37 . "brkptcfg0")
      (38 . "brkptpc1") (39 . "brkptcfg1") (40 . "isdbmbxin") (41 . "isdbmbxout") (42 . "isdben")
      (43 . "isdbgpr") (48 . "pmucnt0") (49 . "pmucnt1") (50 . "pmucnt2") (51 . "pmucnt3")
      (52 . "pmuevtcfg") (53 . "pmucfg")))
  (defparameter *hex-guest-names*
    '((0 . "gelr") (1 . "gsr") (2 . "gosp") (3 . "gbadva") (16 . "gpmucnt4") (17 . "gpmucnt5")
      (18 . "gpmucnt6") (19 . "gpmucnt7") (24 . "gpcyclelo") (25 . "gpcyclehi") (26 . "gpmucnt0")
      (27 . "gpmucnt1") (28 . "gpmucnt2") (29 . "gpmucnt3")))

  (defun hex-ctrl-name (n pair)
    (if pair
        (format nil "c~D:~D" (1+ n) n)
        (or (cdr (assoc n *hex-ctrl-names*)) (format nil "c~D" n))))

  (defun hex-field-value (i word letter)
    "the value of field LETTER of I in WORD (its pieces joined), or nil"
    (let ((acc nil))
      (dolist (f (hex-enc-fields (hx i :encoding)) acc)
        (when (or (string= (first f) letter)
                  (and (> (length (first f)) 2) (string= (subseq (first f) 0 2) (concatenate 'string letter "_"))))
          (setq acc (logior (ash (or acc 0) (second f)) (ldb (byte (second f) (third f)) word)))))))

  (defun hex-imm-value (i word field pc &optional ext)
    "the value of immediate FIELD (\"i\" or \"j\") of I in WORD as the semantics see it, with the
     extender's value EXT (or nil)"
    (let ((im (find (string-upcase field) (hx i :imms) :key (lambda (x) (symbol-name (fourth x))) :test #'string=)))
      (when im
        (destructuring-bind (type bits shift f) im
          (let* ((raw (hex-field-value i word field))
                 (csym (string-upcase (format nil "~(~A~A~)V" type f)))
                 (v (if (and ext (equal csym (hex-extended-imm (hx i :sem))))
                        (sext 32 (logior ext (ldb (byte 6 0) raw)))
                        (ash (if (member type '(:s :r :m)) (if (logbitp (1- bits) raw) (- raw (ash 1 bits)) raw) raw)
                             shift))))
            (if (eq type :r) (+ pc v) v))))))

  (defun hex-render (name word pc &optional ext nreg)
    "the normalized text of NAME (the header); EXT its extender's value, NREG its .new register"
    (let* ((i (hex-insn-info name)) (s (hx i :syntax)) (n (length s)) (k 0)
           (out (make-string-output-stream)))
      (loop
        (when (>= k n) (return))
        (let ((c (char s k)))
          (cond
            ;; an operand: Kind, an id in lower case, the count: Rdd32, Pu4, Nt8
            ((and (upper-case-p c) (< (1+ k) n) (lower-case-p (char s (1+ k))))
             (let* ((e (position-if-not #'lower-case-p s :start (1+ k)))
                    (id (subseq s (1+ k) e))
                    (d (or (position-if-not #'digit-char-p s :start e) n))
                    (kind (intern (string (char-upcase c)) :keyword))
                    (spec (find-if (lambda (r) (and (eq (first r) (intern (string (char-upcase c)) :keyword))
                                                    (string= (string-downcase (symbol-name (second r))) id)))
                                   (hx i :regs)))
                    (v (hex-field-value i word (subseq id 0 1))))
               (setq k d)
               (cond ((null v) (format out "~(~A~A~)" c id))
                     ((eq kind :r)
                      (let ((r (if spec
                                   (let ((w (third spec)) (pair (= (length id) 2)))
                                     (cond ((and (= w 16)) (if (< v 8) v (+ v 8)))
                                           ((and (= w 8) pair) (if (< v 4) (* 2 v) (+ (* 2 v) 8)))
                                           (t v)))
                                   v)))
                        (if (= (length id) 2) (format out "r~D:~D" (1+ r) r) (format out "r~D" r))))
                     ((eq kind :p) (format out "p~D" v))
                     ((eq kind :m) (format out "m~D" v))
                     ((eq kind :n) (format out "r~D" (or nreg v)))
                     ((eq kind :c) (format out "~A" (hex-ctrl-name v (= (length id) 2))))
                     ;; system and guest registers: LLVM's name, else the number; a pair by numbers
                     ((member kind '(:s :g))
                      (if (= (length id) 2)
                          (format out "~(~A~)~D:~D" kind (1+ v) v)
                          (format out "~A" (or (cdr (assoc v (if (eq kind :s) *hex-sys-names* *hex-guest-names*)))
                                               (format nil "~(~A~)~D" kind v)))))
                     (t (format out "~(~A~A~)~D" c id v)))))
            ;; the syntax's fixed pair SGP1:0 is S1:0
            ((and (char-equal c #\s) (<= (+ k 6) n) (string-equal (subseq s k (+ k 6)) "sgp1:0"))
             (write-string "s1:0" out)
             (incf k 6))
            ;; an immediate: #s16, #u6:2, #r15:2, #U5
            ((and (char= c #\#) (< (1+ k) n) (alpha-char-p (char s (1+ k))))
             (let* ((field (if (upper-case-p (char s (1+ k))) "j" "i"))
                    (e (or (position-if-not #'digit-char-p s :start (+ k 2)) n))
                    (e (if (and (< (1+ e) n) (char= (char s e) #\:) (digit-char-p (char s (1+ e))))
                           (or (position-if-not #'digit-char-p s :start (1+ e)) n)
                           e))
                    (v (hex-imm-value i word field pc ext)))
               (format out "~D" (ldb (byte 32 0) (or v 0)))
               (setq k e)))
            ((char= c #\Space) (incf k))
            ((char= c #\#) (incf k))
            ;; a half's or byte's mark after a register: .H32 .L32 are .h .l
            ((and (upper-case-p c) (< (1+ k) n) (digit-char-p (char s (1+ k))))
             (write-char (char-downcase c) out)
             (setq k (or (position-if-not #'digit-char-p s :start (1+ k)) n)))
            ((or (digit-char-p c)
                 (and (char= c #\-) (< (1+ k) n) (digit-char-p (char s (1+ k)))
                      (or (= k 0) (not (or (alphanumericp (char s (1- k))) (char= (char s (1- k)) #\)))))))
             ;; a number of the syntax itself (loop0, #-1, <<1): unsigned decimal of 32 bits, as the other side
             (let* ((neg (char= c #\-)) (b (if neg (1+ k) k))
                    (e (or (position-if-not #'digit-char-p s :start b) n)))
               (format out "~D" (ldb (byte 32 0) (* (if neg -1 1) (parse-integer s :start b :end e))))
               (setq k e)))
            (t (write-char (char-downcase c) out) (incf k)))))
      (get-output-stream-string out))))
