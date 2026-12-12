;;;; defia64.lisp - IA-64 encodings (generated, gen/opcodes.lisp), DEFIA64 (semantics by mnemonic and completers), the operand forms.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The encodings come from GNU binutils' IA-64 tables (opcodes/ia64-opc-*.c
;;;; and bfd/cpu-ia64-opc.c [BINUTILS]) through tools/isagen/ia64.lisp, one line per
;;;; encoding:
;;;;
;;;;   (defia64enc adds "00- 1000 s:1 10 0 imm6d:6 r3:7 imm7b:7 r1:7 qp:6" :type :a
;;;;     :ops (:r1 :imm14 :r3) :syntax "adds r1=imm14,r3" :also ("mov r1=r3"))
;;;;
;;;; DEFIA64ENC only records it. The word is 44 bits: the unit the slot is
;;;; decoded for, then the 41-bit slot (exec.lisp, tools/isagen/ia64.lisp).
;;;; The semantics name the encodings by binutils' mnemonic: its base (the
;;;; text before the first dot) and its completers (the rest, as keywords),
;;;; and by their operand kinds:
;;;;
;;;;   (defia64 ("ld1" "ld2" "ld4" "ld8") (:r1 :mr3) body)
;;;;
;;;; is one (definsn ia64 NAME "..." ...) for every encoding whose base is
;;;; one of those and whose operands are (:r1 :mr3) (:any: whatever they
;;;; are): ld8, ld8.nt1, ld8.s, ld8.s.nta, ld8.c.clr.acq ... Each body is
;;;; resolved for its encoding: %m is its base as a keyword (:ld8), %c its
;;;; completers as (:c :s :nta), %o its operand kinds, and the macros that
;;;; take them read them when they expand, as constants:
;;;;
;;;;   (c? %c :s)                 t when the encoding has the completer :s
;;;;   (c-case %c (:s a) (t b))   the first clause whose completer it has
;;;;   (m-case %m (:ld1 a) ...)   the clause of its base
;;;;   (o? %o :imm9b)             t when it has the operand kind
;;;;
;;;; A data argument and not a MACROLET around the body: isel reads a body
;;;; by expanding this description's macros with no environment
;;;; (src/isel/match.lisp, CANON), as Alpha's DEFFP does.
;;;;
;;;; The body runs inside a block IA64-SEM that a raise leaves, and only
;;;; when its qualifying predicate is 1 ([ITANIUM] Vol. 1, 3.3.1; Vol. 3,
;;;; 2.1: "if (PR[qp]) { ... }"), unless the options say (:qp :self) (the
;;;; unconditional compares, which write their targets when it is 0). The
;;;; options:
;;;;
;;;;   (:qp :self)          the body reads qp itself
;;;;   (:feature f ...)     the encoding exists only in a model with the
;;;;                        features (model/*.lisp); in the others it is an
;;;;                        Illegal Operation fault (exec.lisp)
;;;;   (:with k ...)        only the encodings with every completer K
;;;;   (:without k ...)     only those with none of them
;;;;
;;;; An encoding given semantics twice is an error, as is a selection that
;;;; matches nothing.

(in-package :isa.ia64)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *ia64-encodings* nil
    "((name encoding type ops flags lslot syntax also) ...), the last defined first")
  (defvar *ia64-defined* (make-hash-table :test 'eq) "encoding name -> t once DEFIA64 gave it semantics")
  (defvar *ia64-illegal* nil "the encodings a model lacks (a feature): Illegal Operation faults")

  (defun ia64-encodings ()
    "every encoding read, in table order"
    (reverse *ia64-encodings*))

  (defun ia64-encoding (name)
    "the table entry of encoding NAME, or nil"
    (find name *ia64-encodings* :key #'first))

  (defun ia64-mnemonic (syntax)
    "the mnemonic of SYNTAX (the text before the first space)"
    (subseq syntax 0 (or (position #\Space syntax) (length syntax))))

  (defun ia64-split (mnemonic)
    "MNEMONIC as its base (a string) and its completers (keywords)"
    (let ((parts nil) (start 0))
      (loop for i = (position #\. mnemonic :start start)
            do (push (subseq mnemonic start (or i (length mnemonic))) parts)
               (if i (setq start (1+ i)) (return)))
      (setq parts (nreverse parts))
      (values (car parts) (mapcar (lambda (p) (intern (string-upcase p) :keyword)) (cdr parts)))))

  (defun ia64-select (bases ops with without)
    "the entries whose base is in BASES (strings), whose operands are OPS (or OPS :any), with the completers
     WITH and none of WITHOUT"
    (remove-if-not
     (lambda (e)
       (multiple-value-bind (base cs) (ia64-split (ia64-mnemonic (seventh e)))
         (and (member base bases :test #'string-equal)
              (or (eq ops :any) (equal ops (fourth e)))
              (every (lambda (k) (member k cs)) with)
              (notany (lambda (k) (member k cs)) without))))
     (ia64-encodings))))

(defmacro defia64enc (name encoding &key type ops flags lslot syntax also)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (setq *ia64-encodings*
           (cons (list ',name ,encoding ',type ',ops ',flags ',lslot ,syntax ',also)
                 (remove ',name *ia64-encodings* :key #'first)))
     ',name))

;;; the constants of an encoding (header); HAS-C and HAS-O are the same for
;;; the macros that take %c and %o as their arguments
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun has-c (c k) "t when the completers C have K" (if (member k (cdr c)) t nil))
  (defun has-o (o k) "t when the operand kinds O have K" (if (member k (cdr o)) t nil)))
(defmacro c? (c k) (has-c c k))
(defmacro o? (o k) (has-o o k))
(defmacro c-case (c &rest clauses)
  (let ((cl (find-if (lambda (x) (or (eq (car x) t)
                                     (if (listp (car x))
                                         (some (lambda (k) (member k (cdr c))) (car x))
                                         (member (car x) (cdr c)))))
                     clauses)))
    (if cl `(progn ,@(cdr cl)) (error "C-CASE: no clause for ~S" c))))
(defmacro m-case (m &rest clauses)
  (let ((cl (find-if (lambda (x) (or (eq (car x) t) (if (listp (car x)) (member m (car x)) (eq m (car x)))))
                     clauses)))
    (if cl `(progn ,@(cdr cl)) (error "M-CASE: no clause for ~S" m))))

(defmacro defia64 (bases ops &rest options-and-body)
  (let ((opts nil) (body options-and-body))
    (loop while (and (consp (car body)) (keywordp (caar body)))
          do (push (pop body) opts))
    (let* ((bases (mapcar #'string bases))
           (self (eq (second (assoc :qp opts)) :self))
           (features (cdr (assoc :feature opts)))
           (with (cdr (assoc :with opts)))
           (without (cdr (assoc :without opts)))
           (entries (ia64-select bases ops with without)))
      (unless entries
        (error "DEFIA64 ~S ~S: no such encoding in gen/opcodes.lisp" bases ops))
      `(progn
         ,@(loop for e in entries
                 for name = (first e)
                 do (when (gethash name *ia64-defined*)
                      (error "DEFIA64 ~S: the encoding ~S has semantics already" bases name))
                    (setf (gethash name *ia64-defined*) t)
                 if (and features (not (model-has-all (isa-model 'ia64) features)))
                   do (pushnew name *ia64-illegal*)
                 else
                   collect
                   (multiple-value-bind (base cs) (ia64-split (ia64-mnemonic (seventh e)))
                     (let* ((qp (search "qp:6" (second e)))
                            (b (sublis (list (cons '%c (cons :c cs))
                                             (cons '%m (intern (string-upcase base) :keyword))
                                             (cons '%o (cons :o (fourth e))))
                                       body)))
                       `(definsn ia64 ,name ,(second e) (:doc ,(seventh e))
                          (block ia64-sem
                            ,@(if (and qp (not self))
                                  `((when (= (pred qp) 1) ,@b))
                                  b)
                            0)))))
         ',(first bases)))))

;;; ---- the operands (Vol. 3, 4.8, Table 4-74) ----------------------------------------
;;;
;;; Each reads the fields of the encoding it expands in.

(defmacro imm8 () `(sext 8 (logior (ash s 7) imm7b)))
(defmacro imm9a () `(sext 9 (logior (ash s 8) (ash i 7) imm7a)))
(defmacro imm9b () `(sext 9 (logior (ash s 8) (ash i 7) imm7b)))
(defmacro imm14 () `(sext 14 (logior (ash s 13) (ash imm6d 7) imm7b)))
(defmacro imm22 () `(sext 22 (logior (ash s 21) (ash imm5c 16) (ash imm9d 7) imm7b)))
(defmacro imm21 () `(logior (ash i 20) imm20a))
(defmacro imm24 () `(logior (ash i 23) (ash i2d 21) imm21a))
(defmacro mask17 () `(sext 17 (logior (ash s 16) (ash mask8c 8) (ash mask7a 1))))
(defmacro imm44 () `(sext 44 (logior (ash s 43) (ash imm27a 16))))
(defmacro imm62 () `(logior (ash (reg lslot) 21) (ash i 20) imm20a))
(defmacro imm64 ()
  `(logior (ash i 63) (ash (reg lslot) 22) (ash ic 21) (ash imm5c 16) (ash imm9d 7) imm7b))
;; IP-relative targets: an offset in bundles, as bytes
(defmacro tgt25 () `(ash (sext 21 (logior (ash s 20) imm20a)) 4))
(defmacro tgt25b () `(ash (sext 21 (logior (ash s 20) (ash imm13c 7) imm7a)) 4))
(defmacro tgt25c () `(ash (sext 21 (logior (ash s 20) imm20b)) 4))
(defmacro tgt64 () `(ash (logior (ash i 59) (ash (bit-field (reg lslot) 2 39) 20) imm20b) 4))
;; counts and positions
(defmacro count2a () `(+ ct2d 1))
(defmacro count2c () `(case ct2d (0 0) (1 7) (2 15) (t 16)))
(defmacro count5i8 () `(- 31 ccount5c))
(defmacro len4 () `(+ len4d 1))
(defmacro len6 () `(+ len6d 1))
(defmacro inc3 ()
  `(* (if (= (bit-at inc3 2) 1) -1 1) (if (= (bit-field inc3 0 2) 3) 1 (ash 1 (- 4 (bit-field inc3 0 2))))))

;;; ---- registers ----------------------------------------------------------------------

;; PRn (0 or 1); a write of PR0 is dropped (Vol. 1, 3.1.2)
(defmacro pred (n) `(bit-at (reg pr) ,n))
(defmacro set-pred (n v)
  (let ((g (gensym "N")))
    `(let ((,g ,n))
       (unless (= ,g 0)
         (set-reg pr (dpb ,v (byte 1 ,g) (reg pr))))
       nil)))

;; GRn and its NaT. A stacked register past the frame: "Reading a stacked
;; register outside the current frame will return an undefined result"
;; ([ITANIUM] Vol. 1, 4.1.1); "Read of a register outside the current frame.
;; An undefined value is returned (no fault)." (Vol. 3, Table 2-5); "out-of-
;; frame reads are required to propagate NaT bits" (Vol. 2, 6.1). No fault
;; then, and the value the option :out-of-frame-read gives (state.lisp): by
;; default the view's, else the physical register's (IA64-GR-OUT-OF-FRAME),
;; its NaT with it.
(defmacro gr (n)
  (if (eq (ia64-option :out-of-frame-read) :physical)
      (let ((g (gensym "N")))
        `(let ((,g ,n))
           (if (< ,g (+ 32 (reg-field cfm sof))) (reg gr ,g) (ia64-gr-out-of-frame cpu ,g 0))))
      `(reg gr ,n)))
(defmacro gnat (n)
  (if (eq (ia64-option :out-of-frame-read) :physical)
      (let ((g (gensym "N")))
        `(let ((,g ,n))
           (if (< ,g (+ 32 (reg-field cfm sof))) (reg nat ,g) (ia64-gr-out-of-frame cpu ,g 1))))
      `(reg nat ,n)))

;; check_target_register (Vol. 3, 3:? pseudo-code functions): GR0 or a
;; stacked register past the frame (SOF) is an Illegal Operation fault
(defmacro check-gr-target (n &optional (sof '(reg-field cfm sof)))
  (let ((g (gensym "N")))
    `(let ((,g ,n))
       (when (or (= ,g 0) (>= ,g (+ 32 ,sof)))
         (raise :illegal)))))

;; GRn <- V with NaT NAT (V a 64-bit value); the target checked first
(defmacro set-gr (n v &optional (nat 0))
  `(progn (set-reg gr ,n ,v) (set-reg nat ,n ,nat) nil))

;; FRn: the 82-bit register format
(defmacro fr (n) `(reg fr ,n))
(defmacro set-fr (n v) `(progn (set-reg fr ,n ,v) nil))
;; fp_check_target_register: FR0 or FR1 is an Illegal Operation fault
(defmacro check-fr-target (n)
  (let ((g (gensym "N")))
    `(let ((,g ,n)) (when (< ,g 2) (raise :illegal)))))

(defmacro brr (n) `(reg br ,n))
(defmacro set-brr (n v) `(progn (set-reg br ,n ,v) nil))

(defmacro arr (n) `(reg ar ,n))
(defmacro set-arr (n v) `(progn (set-reg ar ,n ,v) nil))
