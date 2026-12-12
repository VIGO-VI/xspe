;;;; ia64.lisp - the IA-64 opcode tables of GNU binutils as src/isa/ia64/gen/opcodes.lisp (was tools/ia64gen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: dir (a binutils source tree, GPL-3.0-or-later), version (its version). It reads binutils' own
;;;; tables as the preprocessor gives them: opcodes/ia64-opc-{a,i,m,b,f,x}.c, the instruction tables of the
;;;; assembler and the disassembler, and bfd/cpu-ia64-opc.c, the operand table (each operand's bit fields), with
;;;; include/opcode/ia64.h and opcodes/ia64-opc.h. It writes one
;;;;
;;;;   (defia64enc add/r1.r2.r3.c1 "00- 1000 - 00 0 0000 01 r3:7 r2:7 r1:7 qp:6"
;;;;     :type :a :ops (:r1 :r2 :r3 :c1) :syntax "add r1=r2,r3,1")
;;;;
;;;; per encoding (a key: a unit, a match and a mask). The encoding is 44 bits MSB first in the notation of
;;;; definsn (src/core/isa.lisp): 3 bits of the execution unit the slot is decoded for (src/isa/ia64/README.md,
;;;; "Slots"), then the 41-bit instruction slot. The unit bits: 000 the I-unit, 001 the M-unit, 00- either
;;;; (binutils' A type: the integer ALU instructions that both units run, [ITANIUM] Vol. 3, 3.2), 010 the F-unit,
;;;; 011 the B-unit, 100 the X slot of an MLX bundle (binutils' X type; the L slot's bits are no field of the
;;;; word, :lslot names them). In the slot: runs of 0/1 for the bits of the entry's mask, name:width for an
;;;; operand field, - for a bit that is neither (an ignored field).
;;;;
;;;; Fields. qp:6 (bits 5-0, the qualifying predicate) for every entry whose mask leaves those bits. The others
;;;; are the pieces of each operand's bit fields in elf64_ia64_operands[] (bfd/cpu-ia64-opc.c), each named as
;;;; the instruction formats of [ITANIUM] Vol. 3, 4.1 name it (*IA64-PIECE-NAMES*: r1 r2 r3, f1-f4, p1 p2, b1 b2,
;;;; ar3 cr3, imm7b imm6d imm9d imm5c s i ...). Three operands lie partly in the L slot (their table entry has no
;;;; field: binutils inserts them by hand): IMMU62 (break.x, nop.x, hint.x: imm20a and i in the X slot, imm41 the
;;;; whole L slot), IMMU64 (movl: imm7b imm9d imm5c ic i, and imm41) and TGT64 (brl: imm20b and i, and imm39 the
;;;; L slot's bits 40-2) [ITANIUM] Vol. 3, 4.7 (X1-X5).
;;;;
;;;; Names. An encoding is named by binutils' mnemonic, its completers included (ld8.s.nta), and, where two
;;;; encodings have one mnemonic, by the mnemonic, '/' and its operand kinds joined by '.' (add/r1.r2.r3,
;;;; add/r1.r2.r3.c1). An entry whose words all belong to another entry's (a PSEUDO entry of binutils, which is
;;;; another spelling: mov f1=f3 for fmerge.s f1=f3,f3; or one whose mask is a superset of the other's, which
;;;; fixes an operand: mov r1=r3 for adds r1=0,r3) is no encoding of its own: :also lists its syntax under the
;;;; general entry. The general entry of a key is the first in table order that is not a PSEUDO entry.
;;;;
;;;; Two encodings that overlap without one holding the other are an error, as is an operand the generator does
;;;; not name. The output depends only on the tables, so a rerun gives identical bytes.

(in-package :isagen)

;;; ---- C: comments, macros, enums, initializers and constant expressions (ia64-c-)
;;;
;;; A C source as the tables of binutils need it: its #define lines (object-like and function-like, with no #
;;; or ##), its enums, a braced initializer, and an integer constant expression over the two. Conditionals are
;;; not read: each #define counts, the last one of a name wins. A token is (:int . value), (:str . text),
;;; (:id . name), or a string for a punctuator.

(defun ia64-c-clean (text)
  "TEXT with its continued lines joined and each comment a space (its newlines kept)"
  (let* ((n (length text))
         (joined (with-output-to-string (o)
                   (let ((i 0))
                     (loop while (< i n)
                           do (let ((c (char text i)))
                                (if (and (char= c #\\) (< (1+ i) n) (char= (char text (1+ i)) #\Newline))
                                    (incf i 2)
                                    (progn (write-char c o) (incf i))))))))
         (n (length joined)))
    (with-output-to-string (o)
      (let ((i 0))
        (loop while (< i n)
              do (let ((c (char joined i)))
                   (cond ((and (char= c #\/) (< (1+ i) n) (char= (char joined (1+ i)) #\*))
                          (let ((e (or (search "*/" joined :start2 (+ i 2)) (die "an open comment"))))
                            (write-char #\Space o)
                            (loop for k from i below e do (when (char= (char joined k) #\Newline) (write-char #\Newline o)))
                            (setq i (+ e 2))))
                         ((and (char= c #\/) (< (1+ i) n) (char= (char joined (1+ i)) #\/))
                          (setq i (or (position #\Newline joined :start i) n)))
                         ((or (char= c #\") (char= c #\'))
                          (let ((j (1+ i)))
                            (loop while (and (< j n) (char/= (char joined j) c))
                                  do (when (char= (char joined j) #\\) (incf j)) (incf j))
                            (write-string (subseq joined i (min n (1+ j))) o)
                            (setq i (1+ j))))
                         (t (write-char c o) (incf i)))))))))

(defun ia64-c-ident-char-p (c) (or (alphanumericp c) (char= c #\_)))

(defparameter *ia64-c-puncts* '("<<=" ">>=" "..." "<<" ">>" "<=" ">=" "==" "!=" "&&" "||" "->" "++" "--" "##"
                              "+=" "-=" "*=" "/=" "|=" "&=" "^="))

(defun ia64-c-lex (text)
  "the tokens of TEXT (clean: no comments)"
  (let ((s (make-scan text)) (out nil) (n (length text)))
    (loop
      (scan-skip-space s)
      (let ((c (scan-peek s)) (p (scan-pos s)))
        (cond ((null c) (return (nreverse out)))
              ((char= c #\")
               (let ((o (make-string-output-stream)))
                 (incf (scan-pos s))
                 (loop (let ((d (scan-peek s)))
                         (unless d (die "an open string"))
                         (incf (scan-pos s))
                         (cond ((char= d #\") (return))
                               ((char= d #\\)
                                (let ((e (scan-peek s)))
                                  (incf (scan-pos s))
                                  (write-char (case e (#\n #\Newline) (#\t #\Tab) (t e)) o)))
                               (t (write-char d o)))))
                 (push (cons :str (get-output-stream-string o)) out)))
              ((char= c #\')
               (let ((d (char text (1+ p))))
                 (if (char= d #\\)
                     (let ((e (char text (+ p 2))))
                       (push (cons :int (char-code (case e (#\n #\Newline) (#\t #\Tab) (#\0 (code-char 0)) (t e)))) out)
                       (setf (scan-pos s) (+ p 4)))
                     (progn (push (cons :int (char-code d)) out) (setf (scan-pos s) (+ p 3))))))
              ((digit-char-p c)
               (let ((v (scan-c-integer s "a number")))
                 (loop while (and (scan-peek s) (find (scan-peek s) "uUlL")) do (incf (scan-pos s)))
                 (push (cons :int v) out)))
              ((ia64-c-ident-char-p c)
               (loop while (and (scan-peek s) (ia64-c-ident-char-p (scan-peek s))) do (incf (scan-pos s)))
               (push (cons :id (subseq text p (scan-pos s))) out))
              (t
               (let ((op (find-if (lambda (o) (and (<= (+ p (length o)) n) (string= o text :start2 p :end2 (+ p (length o)))))
                                  *ia64-c-puncts*)))
                 (let ((tok (or op (string c))))
                   (setf (scan-pos s) (+ p (length tok)))
                   (push tok out)))))))))

(defun ia64-c-id-p (tok &optional name)
  (and (consp tok) (eq (car tok) :id) (or (null name) (string= (cdr tok) name))))

(defstruct (ia64-c (:constructor %make-ia64-c))
  (defines (make-hash-table :test #'equal))
  (enums (make-hash-table :test #'equal))
  (tokens #() :type simple-vector)
  (cache (make-hash-table :test #'equal)))

(defun ia64-c-split-lines (text)
  "the preprocessor lines of TEXT, and TEXT with each of them empty"
  (let ((lines (split text (string #\Newline) :keep-empty t)) (pp nil))
    (values (progn (dolist (l lines) (when (prefixp "#" (string-left-trim '(#\Space #\Tab) l)) (push l pp)))
                   (nreverse pp))
            (with-output-to-string (o)
              (dolist (l lines)
                (unless (prefixp "#" (string-left-trim '(#\Space #\Tab) l)) (write-string l o))
                (terpri o))))))

(defun ia64-c-define (c line)
  "record the #define of LINE"
  (let* ((l (string-left-trim '(#\Space #\Tab) (subseq (string-left-trim '(#\Space #\Tab) line) 1))))
    (when (prefixp "define" l)
      (let* ((rest (string-left-trim '(#\Space #\Tab) (subseq l 6)))
             (end (or (position-if-not #'ia64-c-ident-char-p rest) (length rest)))
             (name (subseq rest 0 end)))
        (if (and (< end (length rest)) (char= (char rest end) #\())
            (let* ((close (or (position #\) rest :start end) (die "#define ~A: no ')'" name)))
                   (params (mapcar #'trim (split (subseq rest (1+ end) close) ","))))
              (setf (gethash name (ia64-c-defines c))
                    (list* :function params (ia64-c-lex (subseq rest (1+ close))))))
            (setf (gethash name (ia64-c-defines c)) (cons :object (ia64-c-lex (subseq rest end)))))))))

(defun ia64-c-read (paths)
  "the C files at PATHS (a path or a list of them, read in order as one text): their macros, enums and tokens"
  (let ((c (%make-ia64-c))
        (text (with-output-to-string (o)
                (dolist (p (if (listp paths) paths (list paths)))
                  (write-string (file-string p) o)
                  (terpri o)))))
    (multiple-value-bind (pp body) (ia64-c-split-lines (ia64-c-clean text))
      (dolist (l pp) (ia64-c-define c l))
      (setf (ia64-c-tokens c) (coerce (ia64-c-lex body) 'simple-vector)))
    (ia64-c-read-enums c)
    c))

(defun ia64-c-cond-value (c toks)
  "the value of the #if expression TOKS: defined X is 1 or 0, a name with no value 0"
  (let ((out nil))
    (loop while toks
          do (let ((tk (pop toks)))
               (if (ia64-c-id-p tk "defined")
                   (let* ((paren (equal (first toks) "("))
                          (name (progn (when paren (pop toks)) (cdr (pop toks)))))
                     (when paren (pop toks))
                     (push (cons :int (if (gethash name (ia64-c-defines c)) 1 0)) out))
                   (push tk out))))
    (ia64-c-eval c (mapcar (lambda (tk)
                            (if (and (ia64-c-id-p tk) (not (nth-value 1 (gethash (cdr tk) (ia64-c-enums c)))))
                                (cons :int 0)
                                tk))
                          (ia64-c-expand c (nreverse out))))))

(defun ia64-c-read-pp (paths &optional predefined)
  "the C files at PATHS read as the preprocessor reads them, in order: each #define and #undef where it stands,
   the conditionals obeyed, every other line's macros expanded with the macros of its place (#include is not
   read). PREDEFINED names macros defined first: a name (as 1) or (name . integer). The tokens are expanded:
   read an array with EXPAND NIL"
  (let ((c (%make-ia64-c)) (out nil) (pending nil) (stack nil) (live t))
    (dolist (d predefined)
      (setf (gethash (if (consp d) (car d) d) (ia64-c-defines c)) (list :object (cons :int (if (consp d) (cdr d) 1)))))
    (flet ((flush ()
             (when pending
               (dolist (tk (ia64-c-expand c (nreverse pending))) (push tk out))
               (setq pending nil))))
      (dolist (path (if (listp paths) paths (list paths)))
        (dolist (line (split (ia64-c-clean (file-string path)) (string #\Newline) :keep-empty t))
          (let ((l (string-left-trim '(#\Space #\Tab) line)))
            (if (prefixp "#" l)
                (let* ((d (string-left-trim '(#\Space #\Tab) (subseq l 1)))
                       (end (or (position-if-not #'ia64-c-ident-char-p d) (length d)))
                       (word (subseq d 0 end))
                       (rest (subseq d end)))
                  (flush)
                  (cond ((member word '("if" "ifdef" "ifndef") :test #'string=)
                         (push (cons live nil) stack)
                         (when live
                           (let ((v (cond ((string= word "if") (/= 0 (ia64-c-cond-value c (ia64-c-lex rest))))
                                          ((string= word "ifdef") (and (gethash (trim rest) (ia64-c-defines c)) t))
                                          (t (not (gethash (trim rest) (ia64-c-defines c)))))))
                             (setf (cdr (first stack)) v live v))))
                        ((string= word "elif")
                         (unless stack (die "#elif with no #if"))
                         (if (and (car (first stack)) (not (cdr (first stack))))
                             (let ((v (/= 0 (ia64-c-cond-value c (ia64-c-lex rest)))))
                               (setf (cdr (first stack)) v live v))
                             (setq live nil)))
                        ((string= word "else")
                         (unless stack (die "#else with no #if"))
                         (setq live (and (car (first stack)) (not (cdr (first stack)))))
                         (setf (cdr (first stack)) t))
                        ((string= word "endif")
                         (unless stack (die "#endif with no #if"))
                         (setq live (car (pop stack))))
                        ((not live))
                        ((string= word "define") (ia64-c-define c l))
                        ((string= word "undef") (remhash (trim rest) (ia64-c-defines c)))))
                (when live
                  (dolist (tk (ia64-c-lex line)) (push tk pending)))))))
      (flush))
    (when stack (die "an #if with no #endif"))
    (setf (ia64-c-tokens c) (coerce (nreverse out) 'simple-vector))
    (ia64-c-read-enums c)
    c))

(defun ia64-c-read-enums (c)
  "each enumerator of C's enums, with its value"
  (let* ((v (ia64-c-tokens c)) (n (length v)) (i 0))
    (loop while (< i n)
          do (if (and (ia64-c-id-p (aref v i) "enum")
                      (let ((j (if (and (< (1+ i) n) (ia64-c-id-p (aref v (1+ i)))) (+ i 2) (1+ i))))
                        (and (< j n) (equal (aref v j) "{") (setq i (1+ j)))))
                 (let ((next 0))
                   (loop
                     (when (equal (aref v i) "}") (return))
                     (let ((name (cdr (aref v i))) (expr nil) (depth 0))
                       (incf i)
                       (when (equal (aref v i) "=")
                         (incf i)
                         (loop (let ((tk (aref v i)))
                                 (when (and (zerop depth) (or (equal tk ",") (equal tk "}"))) (return))
                                 (when (equal tk "(") (incf depth))
                                 (when (equal tk ")") (decf depth))
                                 (push tk expr) (incf i)))
                         (setq next (ia64-c-eval c (nreverse expr))))
                       (setf (gethash name (ia64-c-enums c)) next)
                       (incf next)
                       (when (equal (aref v i) ",") (incf i)))))
                 (incf i)))))

(defun ia64-c-expand (c toks &optional hide)
  "TOKS with their macros expanded"
  (let ((out nil))
    (loop while toks
          do (let ((tk (pop toks)))
               (let ((d (and (ia64-c-id-p tk) (not (member (cdr tk) hide :test #'string=))
                             (gethash (cdr tk) (ia64-c-defines c)))))
                 (cond ((null d) (push tk out))
                       ((eq (car d) :object)
                        (dolist (x (ia64-c-expand c (cdr d) (cons (cdr tk) hide))) (push x out)))
                       ((not (equal (first toks) "(")) (push tk out))
                       (t
                        (pop toks)
                        (let ((args nil) (cur nil) (depth 0))
                          (loop (let ((x (pop toks)))
                                  (cond ((null x) (die "~A: no ')' for its arguments" (cdr tk)))
                                        ((and (equal x ")") (zerop depth)) (push (nreverse cur) args) (return))
                                        ((and (equal x ",") (zerop depth)) (push (nreverse cur) args) (setq cur nil))
                                        (t (when (equal x "(") (incf depth))
                                           (when (equal x ")") (decf depth))
                                           (push x cur)))))
                          (setq args (nreverse args))
                          (let ((params (second d)))
                            (when (and (null params) (equal args '(nil))) (setq args nil))
                            (unless (= (length args) (length params))
                              (die "~A: ~D arguments for ~D parameters" (cdr tk) (length args) (length params)))
                            (let* ((vals (mapcar (lambda (a) (ia64-c-expand c a hide)) args))
                                   (body (ia64-c-substitute (cddr d) params args vals)))
                              (dolist (x (ia64-c-expand c body (cons (cdr tk) hide))) (push x out))))))))))
    (nreverse out)))

(defun ia64-c-spell (tok)
  "the text of a token"
  (cond ((stringp tok) tok)
        ((eq (car tok) :str) (format nil "~S" (cdr tok)))
        ((eq (car tok) :int) (format nil "~D" (cdr tok)))
        (t (cdr tok))))

(defun ia64-c-substitute (body params args vals)
  "BODY with each parameter its argument: #P the argument's text as a string, P ## Q one token of both texts,
   else the expanded argument"
  (let ((out nil))
    (flet ((param (tk) (and (ia64-c-id-p tk) (position (cdr tk) params :test #'string=))))
      (loop while body
            do (let ((tk (pop body)))
                 (cond ((and (equal tk "#") body (param (first body)))
                        (push (cons :str (format nil "~{~A~^ ~}" (mapcar #'ia64-c-spell (nth (param (pop body)) args)))) out))
                       ((and (equal (first body) "##") (rest body))
                        (pop body)
                        (let* ((r (pop body))
                               (left (if (param tk) (nth (param tk) args) (list tk)))
                               (right (if (param r) (nth (param r) args) (list r))))
                          (dolist (x (ia64-c-lex (format nil "~{~A~}~{~A~}" (mapcar #'ia64-c-spell left) (mapcar #'ia64-c-spell right))))
                            (push x out))))
                       ((param tk) (dolist (x (nth (param tk) vals)) (push x out)))
                       (t (push tk out))))))
    (nreverse out)))

(defparameter *ia64-c-types* '("unsigned" "signed" "int" "long" "short" "char" "const" "uint64_t" "uint32_t"
                             "uint16_t" "uint8_t" "int64_t" "int32_t" "int16_t" "int8_t" "size_t" "bfd_vma"
                             "bfd_uint64_t" "bfd_int64_t" "ppc_cpu_t" "ia64_insn"))

(defun ia64-c-eval (c toks)
  "the value of the constant expression TOKS"
  (let* ((v (coerce (ia64-c-expand c toks) 'simple-vector)) (i 0) (n (length v)))
    (labels ((peek () (and (< i n) (aref v i)))
             (next () (prog1 (aref v i) (incf i)))
             (expect (x) (unless (equal (peek) x) (die "'~A' expected in ~S" x toks)) (incf i))
             (cast-p ()
               (and (equal (peek) "(") (< (1+ i) n) (ia64-c-id-p (aref v (1+ i)))
                    (let ((j (1+ i)))
                      (loop while (and (< j n) (ia64-c-id-p (aref v j))
                                       (member (cdr (aref v j)) *ia64-c-types* :test #'string=))
                            do (incf j))
                      (and (> j (1+ i)) (< j n) (equal (aref v j) ")") j))))
             (primary ()
               (let ((tk (peek)))
                 (cond ((null tk) (die "an expression ends early: ~S" toks))
                       ((let ((j (cast-p)))
                          (when j
                            (let ((ty (loop for k from (1+ i) below j collect (cdr (aref v k)))))
                              (setq i (1+ j))
                              (let ((x (unary)))
                                (cond ((or (member "uint64_t" ty :test #'string=) (member "long" ty :test #'string=)
                                           (member "ia64_insn" ty :test #'string=)) (ldb (byte 64 0) x))
                                      ((or (member "uint32_t" ty :test #'string=) (member "unsigned" ty :test #'string=))
                                       (ldb (byte 32 0) x))
                                      (t x)))))))
                       ((equal tk "(") (next) (prog1 (expr 0) (expect ")")))
                       ((and (consp tk) (eq (car tk) :int)) (next) (cdr tk))
                       ((ia64-c-id-p tk)
                        (next)
                        (multiple-value-bind (val found) (gethash (cdr tk) (ia64-c-enums c))
                          (unless found (die "~A has no value" (cdr tk)))
                          val))
                       (t (die "~S in an expression: ~S" tk toks)))))
             (unary ()
               (let ((tk (peek)))
                 (cond ((equal tk "-") (next) (- (unary)))
                       ((equal tk "+") (next) (unary))
                       ((equal tk "~") (next) (lognot (unary)))
                       ((equal tk "!") (next) (if (zerop (unary)) 1 0))
                       (t (primary)))))
             (prec (op)
               (cond ((member op '("*" "/" "%") :test #'equal) 11)
                     ((member op '("+" "-") :test #'equal) 10)
                     ((member op '("<<" ">>") :test #'equal) 9)
                     ((member op '("<" ">" "<=" ">=") :test #'equal) 8)
                     ((member op '("==" "!=") :test #'equal) 7)
                     ((equal op "&") 6) ((equal op "^") 5) ((equal op "|") 4)
                     ((equal op "&&") 3) ((equal op "||") 2) ((equal op "?") 1)
                     (t nil)))
             (apply-op (op a b)
               (cond ((equal op "*") (* a b)) ((equal op "/") (truncate a b)) ((equal op "%") (rem a b))
                     ((equal op "+") (+ a b)) ((equal op "-") (- a b))
                     ((equal op "<<") (ash a b)) ((equal op ">>") (ash a (- b)))
                     ((equal op "<") (if (< a b) 1 0)) ((equal op ">") (if (> a b) 1 0))
                     ((equal op "<=") (if (<= a b) 1 0)) ((equal op ">=") (if (>= a b) 1 0))
                     ((equal op "==") (if (= a b) 1 0)) ((equal op "!=") (if (/= a b) 1 0))
                     ((equal op "&") (logand a b)) ((equal op "^") (logxor a b)) ((equal op "|") (logior a b))
                     ((equal op "&&") (if (and (/= a 0) (/= b 0)) 1 0))
                     ((equal op "||") (if (or (/= a 0) (/= b 0)) 1 0))))
             (expr (min)
               (let ((a (unary)))
                 (loop
                   (let* ((op (peek)) (p (and (stringp op) (prec op))))
                     (unless (and p (>= p min)) (return a))
                     (next)
                     (if (equal op "?")
                         (let ((x (expr 0)))
                           (expect ":")
                           (let ((y (expr 1)))
                             (setq a (if (/= a 0) x y))))
                         (setq a (apply-op op a (expr (1+ p))))))))))
      (prog1 (expr 0)
        (when (< i n) (die "junk after an expression: ~S" toks))))))

(defun ia64-c-init-at (v i)
  "the braced initializer at token I of the vector V: a list of elements, each (:list ...) or a list of tokens;
   and the next I"
  (let ((out nil) (cur nil) (depth 0))
    (unless (equal (aref v i) "{") (die "'{' expected"))
    (incf i)
    (loop
      (let ((tk (aref v i)))
        (cond ((and (zerop depth) (equal tk "}"))
               (when cur (push (nreverse cur) out))
               (return (values (nreverse out) (1+ i))))
              ((and (zerop depth) (equal tk ","))
               (when cur (push (nreverse cur) out))
               (setq cur nil) (incf i))
              ((and (zerop depth) (equal tk "{"))
               (multiple-value-bind (sub j) (ia64-c-init-at v i)
                 (push (cons :list sub) out)
                 (setq cur nil i j)
                 (when (equal (aref v i) ",") (incf i))))
              (t (when (equal tk "(") (incf depth))
                 (when (equal tk ")") (decf depth))
                 (push tk cur) (incf i)))))))

(defun ia64-c-array (c name &optional (expand t))
  "the initializer of the array NAME, its macros expanded unless EXPAND is NIL: the list of its elements"
  (let* ((v (ia64-c-tokens c)) (n (length v)))
    (dotimes (i n (die "no array ~A" name))
      (when (and (ia64-c-id-p (aref v i) name) (< (1+ i) n) (equal (aref v (1+ i)) "["))
        (let ((j (position "=" v :start i :test #'equal)))
          (when (and j (< (1+ j) n) (equal (aref v (1+ j)) "{")
                     (not (find ";" v :start i :end j :test #'equal)))
            (let ((end (1+ j)) (depth 0))
              (loop (let ((tk (aref v end)))
                      (when (equal tk "{") (incf depth))
                      (when (equal tk "}") (decf depth))
                      (incf end)
                      (when (zerop depth) (return))))
              (let ((toks (coerce (subseq v (1+ j) end) 'list)))
                (return (values (ia64-c-init-at (coerce (if expand (ia64-c-expand c toks) toks) 'simple-vector)
                                               0)))))))))))

(defun ia64-c-value (c elt)
  "the integer value of an initializer element (each distinct element is evaluated once)"
  (when (eq (first elt) :list) (die "a list where a value is expected"))
  (multiple-value-bind (v found) (gethash elt (ia64-c-cache c))
    (if found v (setf (gethash elt (ia64-c-cache c)) (ia64-c-eval c elt)))))

(defun ia64-c-string (elt)
  "the string of an initializer element (adjacent strings joined), NIL for 0"
  (cond ((and elt (every (lambda (tk) (and (consp tk) (eq (car tk) :str))) elt))
         (format nil "~{~A~}" (mapcar #'cdr elt)))
        ((equal elt '((:int . 0))) nil)
        (t (die "not a string: ~S" elt))))

(defun ia64-c-name (elt)
  "the identifier of an initializer element, or 0"
  (cond ((and (= (length elt) 1) (ia64-c-id-p (first elt))) (cdr (first elt)))
        ((equal elt '((:int . 0))) 0)
        (t (die "not a name: ~S" elt))))

;;; ---- the tables

;; the kind names of the operands, in enum ia64_opnd order (include/opcode/ia64.h)
(defparameter *ia64-kind-names*
  #("nil" "ar.csd" "ar.ccv" "ar.pfs" "c1" "c8" "c16" "gr0" "ip" "pr" "pr.rot" "psr" "psr.l" "psr.um"
    "ar3" "b1" "b2" "cr3" "f1" "f2" "f3" "f4" "p1" "p2" "r1" "r2" "r3" "r3_2" "dahr3" "mr3"
    "cpuid_r3" "dbr_r3" "dtr_r3" "itr_r3" "ibr_r3" "msr_r3" "pkr_r3" "pmc_r3" "pmd_r3" "dahr_r3" "rr_r3"
    "ccnt5" "cnt2a" "cnt2b" "cnt2c" "cnt5" "cnt6" "cpos6a" "cpos6b" "cpos6c" "imm1" "immu2"
    "immu5b" "immu7a" "immu7b" "sof" "sol" "sor" "imm8" "imm8u4" "imm8m1" "imm8m1u4" "imm8m1u8"
    "immu9" "imm9a" "imm9b" "imm14" "immu16" "imm17" "immu19" "immu21" "imm22" "immu24" "imm44"
    "immu62" "immu64" "inc3" "len4" "len6" "mbtype4" "mhtype8" "pos6" "tag13" "tag13b" "tgt25"
    "tgt25b" "tgt25c" "tgt64" "ldxmov" "cnt6a" "strd5b"))

;; the names of each operand's pieces (elf64_ia64_operands[k].field[0..3], in that order), as [ITANIUM] Vol. 3,
;; 4.1 names the fields; an operand absent here has no field (a constant) or is refused
(defparameter *ia64-piece-names*
  '(("AR3" "ar3") ("B1" "b1") ("B2" "b2") ("CR3" "cr3") ("F1" "f1") ("F2" "f2") ("F3" "f3") ("F4" "f4")
    ("P1" "p1") ("P2" "p2") ("R1" "r1") ("R2" "r2") ("R3" "r3") ("R3_2" "r3") ("DAHR3" "dahr3")
    ("MR3" "r3") ("CPUID_R3" "r3") ("DBR_R3" "r3") ("DTR_R3" "r3") ("ITR_R3" "r3") ("IBR_R3" "r3")
    ("MSR_R3" "r3") ("PKR_R3" "r3") ("PMC_R3" "r3") ("PMD_R3" "r3") ("DAHR_R3" "r3") ("RR_R3" "r3")
    ("CCNT5" "ccount5c") ("CNT2a" "ct2d") ("CNT2b" "ct2d") ("CNT2c" "ct2d") ("CNT5" "count5b") ("CNT6" "count6d")
    ("CPOS6a" "cpos6c") ("CPOS6b" "cpos6b") ("CPOS6c" "cpos6d") ("IMM1" "s") ("IMMU2" "i2b") ("IMMU5b" "imm5b")
    ("IMMU7a" "amask7b") ("IMMU7b" "omask7c") ("SOF" "sof") ("SOL" "sol") ("SOR" "sor") ("IMM8" "imm7b" "s")
    ("IMM8U4" "imm7b" "s") ("IMM8M1" "imm7b" "s") ("IMM8M1U4" "imm7b" "s") ("IMM8M1U8" "imm7b" "s")
    ("IMMU9" "fc2" "fclass7c") ("IMM9a" "imm7a" "i" "s") ("IMM9b" "imm7b" "i" "s") ("IMM14" "imm7b" "imm6d" "s")
    ("IMMU16" "imm4a" "imm11a" "i") ("IMM17" "mask7a" "mask8c" "s") ("IMMU19" "imm4a" "imm14a" "i")
    ("IMMU21" "imm20a" "i") ("IMM22" "imm7b" "imm9d" "imm5c" "s") ("IMMU24" "imm21a" "i2d" "i")
    ("IMM44" "imm27a" "s") ("INC3" "inc3") ("LEN4" "len4d") ("LEN6" "len6d") ("MBTYPE4" "mbt4c")
    ("MHTYPE8" "mht8c") ("POS6" "pos6b") ("TAG13" "timm7a" "t2e") ("TAG13b" "timm9c") ("TGT25" "imm20a" "s")
    ("TGT25b" "imm7a" "imm13c" "s") ("TGT25c" "imm20b" "s") ("CNT6a" "cnt6a") ("STRD5b" "strd5b")))

;; the X-slot pieces (name bits shift) of the three operands that binutils inserts by hand, and their L-slot
;; field ([ITANIUM] Vol. 3, 4.7)
(defparameter *ia64-long-opnds*
  '(("IMMU62" (("imm20a" 20 6) ("i" 1 36)) "imm41" 41 0)
    ("IMMU64" (("imm7b" 7 13) ("imm9d" 9 27) ("imm5c" 5 22) ("ic" 1 21) ("i" 1 36)) "imm41" 41 0)
    ("TGT64" (("imm20b" 20 13) ("i" 1 36)) "imm39" 39 2)))

(defparameter *ia64-flags*
  '(("IA64_OPCODE_FIRST" . ":first") ("IA64_OPCODE_LAST" . ":last") ("IA64_OPCODE_PRIV" . ":priv")
    ("IA64_OPCODE_SLOT2" . ":slot2") ("IA64_OPCODE_NO_PRED" . ":no-pred") ("IA64_OPCODE_MOD_RRBS" . ":mod-rrbs")
    ("IA64_OPCODE_POSTINC" . ":postinc") ("IA64_OPCODE_X_IN_MLX" . ":x-in-mlx")))

(defstruct (ia64-entry (:constructor make-ia64-entry (index name type nout match mask operands flags)))
  index name type nout match mask operands flags
  (units 0) (enc "") (sig "") (syntax "") (lslot nil) (canon nil) (owner -1) (key-name ""))

(defun ia64-lisp-string (s)
  (with-output-to-string (o)
    (write-char #\" o)
    (loop for c across s do (when (find c "\"\\") (write-char #\\ o)) (write-char c o))
    (write-char #\" o)))

(defun ia64 ()
  (let* ((dir (need-setting "dir"))
         (version (need-setting "version"))
         (h (format nil "~A/include/opcode/ia64.h" dir))
         (oc (ia64-c-read-pp (list h (format nil "~A/bfd/cpu-ia64-opc.c" dir)) '(("NULL" . 0))))
         (enum (lambda (n) (multiple-value-bind (v found) (gethash n (ia64-c-enums oc))
                             (unless found (die "no enumerator ~A" n))
                             v)))
         (macro (lambda (n) (ia64-c-eval oc (list (cons :id n)))))
         (count (funcall enum "IA64_OPND_COUNT"))
         ;; each operand: (class str ((bits shift) ...))
         (operands (coerce (mapcar (lambda (elt)
                                     (let ((f (rest elt)))
                                       (list (ia64-c-value oc (first f)) (ia64-c-string (fourth f))
                                             (loop for p in (rest (fifth f))
                                                   collect (list (ia64-c-value oc (second p)) (ia64-c-value oc (third p)))))))
                                   (ia64-c-array oc "elf64_ia64_operands" nil))
                           'simple-vector))
         (cst (funcall enum "IA64_OPND_CLASS_CST")) (reg (funcall enum "IA64_OPND_CLASS_REG"))
         (ind (funcall enum "IA64_OPND_CLASS_IND"))
         (pieces (let ((v (make-array count :initial-element nil)))
                   (dolist (p *ia64-piece-names* v)
                     (setf (aref v (funcall enum (format nil "IA64_OPND_~A" (first p)))) (rest p)))))
         (longs (mapcar (lambda (l) (cons (funcall enum (format nil "IA64_OPND_~A" (first l))) (rest l)))
                        *ia64-long-opnds*))
         (mr3 (funcall enum "IA64_OPND_MR3")) (ldxmov (funcall enum "IA64_OPND_LDXMOV"))
         (types (mapcar (lambda (x) (cons (funcall enum (format nil "IA64_TYPE_~A" (car x))) (cdr x)))
                        '(("A" 3 ":a") ("I" 1 ":i") ("M" 2 ":m") ("F" 4 ":f") ("B" 8 ":b") ("X" 16 ":x"))))
         (pseudo (funcall macro "IA64_OPCODE_PSEUDO"))
         (flags (mapcar (lambda (f) (cons (funcall macro (car f)) (cdr f))) *ia64-flags*))
         (entries nil) (index 0))
    (unless (= count (length *ia64-kind-names*))
      (die "~D operand kinds in ia64.h, ~D named here" count (length *ia64-kind-names*)))
    (when (/= count (length operands)) (die "~D operands for ~D kinds" (length operands) count))
    ;; the instruction tables, each file with its own macros
    (dolist (u '("a" "i" "m" "b" "f" "x"))
      (let ((c (ia64-c-read-pp (list h (format nil "~A/opcodes/ia64-opc.h" dir) (format nil "~A/opcodes/ia64-opc-~A.c" dir u))
                               '(("NULL" . 0)))))
        (dolist (elt (ia64-c-array c (format nil "ia64_opcodes_~A" u) nil))
          (let* ((f (rest elt)) (name (ia64-c-string (first f))))
            (unless name (return))
            (push (make-ia64-entry index name (ia64-c-value c (second f)) (ia64-c-value c (third f))
                                   (ldb (byte 64 0) (ia64-c-value c (fourth f))) (ldb (byte 64 0) (ia64-c-value c (fifth f)))
                                   (loop for x in (rest (sixth f)) for k from 0
                                         for v = (ia64-c-value c x) while (and (< k 5) (/= v 0)) collect v)
                                   (ia64-c-value c (seventh f)))
                  entries)
            (incf index)))))
    (setq entries (coerce (nreverse entries) 'simple-vector))
    (labels ((kind (k) (aref *ia64-kind-names* k))
             (build (e)
               (let ((own (make-array 41 :initial-element nil)) (width (make-array 41 :initial-element 0))
                     (name (ia64-entry-name e)) (match (ia64-entry-match e)) (mask (ia64-entry-mask e))
                     (ty (or (assoc (ia64-entry-type e) types) (die "an entry of type ~D" (ia64-entry-type e)))))
                 (setf (ia64-entry-units e) (second ty))
                 (unless (zerop (logandc2 match mask)) (die "~A: opcode bits outside its mask" name))
                 (dotimes (b 41)
                   (when (logbitp b mask) (setf (aref own b) (if (logbitp b match) "1" "0"))))
                 (flet ((fixed-p (x) (or (equal x "0") (equal x "1"))))
                   ;; the operands' fields
                   (dolist (k (ia64-entry-operands e))
                     (let ((l (assoc k longs)) (o (aref operands k)) (pn (aref pieces k)))
                       (cond (l
                              (dolist (x (second l))
                                (destructuring-bind (xn w s) x
                                  (loop for b from s below (+ s w)
                                        do (when (aref own b) (die "~A: ~A over bit ~D" name xn b))
                                           (setf (aref own b) xn))
                                  (setf (aref width (+ s w -1)) w)))
                              (setf (ia64-entry-lslot e) (cddr l)))
                             ((or (= (first o) cst) (= k ldxmov)))
                             (t
                              (unless pn (die "~A: operand ~A has no field names" name (kind k)))
                              (loop for (w s) in (third o) for p from 0 while (and (< p 4) (> w 0))
                                    do (let ((pname (or (nth p pn) (die "~A: operand ~A piece ~D has no name" name (kind k) p))))
                                         (loop for b from s below (+ s w)
                                               do (when (and (aref own b) (not (and (not (fixed-p (aref own b)))
                                                                                    (string= (aref own b) pname))))
                                                    (die "~A: ~A over bit ~D (~A)" name pname b (aref own b)))
                                                  (setf (aref own b) pname))
                                         (setf (aref width (+ s w -1)) w)))))))
                   ;; the qualifying predicate: bits 5-0 when the mask and the operands leave them all
                   (when (loop for b below 6 never (aref own b))
                     (dotimes (b 6) (setf (aref own b) "qp"))
                     (setf (aref width 5) 6))
                   ;; a name twice in one word is an error (definsn's)
                   (dotimes (b 41)
                     (when (plusp (aref width b))
                       (loop for j from (1+ b) below 41
                             do (when (and (plusp (aref width j)) (equal (aref own b) (aref own j)))
                                  (die "~A: field ~A twice" name (aref own b))))))
                   ;; the word, MSB first
                   (setf (ia64-entry-enc e)
                         (with-output-to-string (s)
                           (write-string (case (second ty) (1 "000") (2 "001") (3 "00-") (4 "010") (8 "011") (16 "100")) s)
                           (let ((b 40))
                             (loop while (>= b 0)
                                   do (write-char #\Space s)
                                      (cond ((null (aref own b))
                                             (loop while (and (>= b 0) (null (aref own b))) do (write-char #\- s) (decf b)))
                                            ((fixed-p (aref own b))
                                             (loop while (and (>= b 0) (fixed-p (aref own b)))
                                                   do (write-string (aref own b) s) (decf b)))
                                            (t
                                             (when (zerop (aref width b))
                                               (die "~A: field ~A has no top bit at ~D" name (aref own b) b))
                                             (format s "~A:~D" (aref own b) (aref width b))
                                             (decf b (aref width b)))))))))
                 ;; the operand kinds and the syntax
                 (let ((nout (ia64-entry-nout e)))
                   (setf (ia64-entry-sig e) (format nil "~{~A~^.~}" (mapcar #'kind (ia64-entry-operands e)))
                         (ia64-entry-syntax e)
                         (with-output-to-string (s)
                           (write-string name s)
                           (loop for k in (ia64-entry-operands e) for i from 0
                                 do (write-string (cond ((= i 0) " ") ((= i nout) "=") (t ",")) s)
                                    (let ((o (aref operands k)) (pn (aref pieces k)))
                                      (write-string
                                       (cond ((= k mr3) "[r3]")
                                             ((= (first o) cst) (second o))
                                             ((= (first o) reg) (if pn (first pn) (kind k)))
                                             ((= (first o) ind) (format nil "~A[r3]" (second o)))
                                             (t (kind k)))
                                       s)))))))))
      (map nil #'build entries)
      (let* ((ne (length entries))
             (general (map 'simple-vector (lambda (e) (zerop (logand (ia64-entry-flags e) pseudo))) entries))
             (masks (remove-duplicates (map 'list #'ia64-entry-mask entries)))
             (by-key (let ((tab (make-hash-table :test #'equal)))
                       (loop for i from (1- ne) downto 0
                             do (let ((e (aref entries i)))
                                  (push i (gethash (cons (ia64-entry-mask e) (ia64-entry-match e)) tab))))
                       tab)))
        (labels ((within (a b)
                   ;; every word of A is a word of B
                   (and (zerop (logandc2 (ia64-entry-units a) (ia64-entry-units b)))
                        (zerop (logandc2 (ia64-entry-mask b) (ia64-entry-mask a)))
                        (= (logand (ia64-entry-match a) (ia64-entry-mask b)) (ia64-entry-match b))))
                 (holders (a)
                   ;; the entries B, in table order, whose mask and match hold the words of A (units unchecked)
                   (sort (loop for m in masks
                               when (zerop (logandc2 m (ia64-entry-mask a)))
                                 append (copy-list (gethash (cons m (logand (ia64-entry-match a) m)) by-key)))
                         #'<)))
          ;; canonical: a general entry whose words no earlier general entry holds, and that no other general
          ;; entry holds with fewer fixed bits
          (dotimes (i ne)
            (let ((e (aref entries i)))
              (setf (ia64-entry-canon e)
                    (and (aref general i)
                         (notany (lambda (j)
                                   (let ((f (aref entries j)))
                                     (and (/= j i) (aref general j) (within e f) (not (and (within f e) (> j i))))))
                                 (holders e))))))
          ;; the owner of each other entry: the canonical entry that holds it
          (dotimes (i ne)
            (let ((e (aref entries i)))
              (unless (ia64-entry-canon e)
                (setf (ia64-entry-owner e)
                      (or (find-if (lambda (j) (and (ia64-entry-canon (aref entries j)) (within e (aref entries j))))
                                   (holders e))
                          (die "~A (~A): no encoding holds its words" (ia64-entry-name e) (ia64-entry-sig e)))))))
          ;; no two encodings overlap: the pairs that share a unit and the major opcode (bits 40-37), and each
          ;; pair with an entry whose mask leaves those bits
          (let ((groups (make-hash-table :test #'equal)) (wild nil) (canon nil))
            (loop for i from (1- ne) downto 0
                  do (let ((e (aref entries i)))
                       (when (ia64-entry-canon e)
                         (push i canon)
                         (if (= (ldb (byte 4 37) (ia64-entry-mask e)) #xF)
                             (dolist (u '(1 2 4 8 16))
                               (when (/= 0 (logand u (ia64-entry-units e)))
                                 (push i (gethash (cons u (ldb (byte 4 37) (ia64-entry-match e))) groups))))
                             (push i wild)))))
            (flet ((check (i j)
                     (let ((a (aref entries i)) (b (aref entries j)))
                       (when (and (/= 0 (logand (ia64-entry-units a) (ia64-entry-units b)))
                                  (zerop (logand (logxor (ia64-entry-match a) (ia64-entry-match b))
                                                 (ia64-entry-mask a) (ia64-entry-mask b))))
                         (die "~A (~A) and ~A (~A) overlap" (ia64-entry-name a) (ia64-entry-sig a)
                              (ia64-entry-name b) (ia64-entry-sig b))))))
              (maphash (lambda (k g)
                         (declare (ignore k))
                         (loop for (i . rest) on g do (dolist (j rest) (check i j))))
                       groups)
              (dolist (i wild)
                (dolist (j canon) (when (and (/= i j) (not (and (member j wild) (< j i)))) (check (min i j) (max i j)))))))
          ;; names: the mnemonic, with the operand kinds where two encodings share it
          (let ((count (make-hash-table :test #'equal)) (names (make-hash-table :test #'equal)))
            (dotimes (i ne)
              (let ((e (aref entries i)))
                (when (ia64-entry-canon e) (incf (gethash (ia64-entry-name e) count 0)))))
            (dotimes (i ne)
              (let ((e (aref entries i)))
                (when (ia64-entry-canon e)
                  (let ((n (string-downcase (if (> (gethash (ia64-entry-name e) count) 1)
                                                (format nil "~A/~A" (ia64-entry-name e) (ia64-entry-sig e))
                                                (ia64-entry-name e)))))
                    (when (gethash n names) (die "two encodings named ~A" n))
                    (setf (gethash n names) t (ia64-entry-key-name e) n))))))
          (let ((also (make-array ne :initial-element nil)))
            (loop for j from (1- ne) downto 0
                  do (let ((o (ia64-entry-owner (aref entries j)))) (when (>= o 0) (push j (aref also o)))))
            (emit-line ";;;; opcodes.lisp - IA-64 instruction encodings (generated, do not edit).")
            (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
            (emit-line ";;;;")
            (emit ";;;; GENERATED by tools/isagen (ia64.lisp) from GNU binutils ~A, opcodes/ia64-opc-*.c~%" version)
            (emit-line ";;;; and bfd/cpu-ia64-opc.c (GPL-3.0-or-later) [BINUTILS]. Do not edit: build with")
            (emit-line ";;;; -DXSPE_REGEN=ON and run the target ia64-regen (src/isa/ia64/README.md). Each")
            (emit-line ";;;; line: the name, the 44-bit word MSB first (the unit, then the slot;")
            (emit-line ";;;; tools/isagen/ia64.lisp gives the field names), binutils' type, the operand")
            (emit-line ";;;; kinds, binutils' flags, the L slot's field, the syntax and the other")
            (emit-line ";;;; spellings of the same words.")
            (emit-line)
            (emit-line "(in-package :isa.ia64)")
            (emit-line)
            (dotimes (i ne)
              (let ((e (aref entries i)))
                (when (ia64-entry-canon e)
                  (emit "(defia64enc ~A \"~A\" :type ~A~%  :ops (~{:~A~^ ~})" (ia64-entry-key-name e) (ia64-entry-enc e)
                        (third (assoc (ia64-entry-type e) types)) (mapcar #'kind (ia64-entry-operands e)))
                  (let ((fl (loop for f in flags when (/= 0 (logand (car f) (ia64-entry-flags e))) collect (cdr f))))
                    (when fl (emit " :flags (~{~A~^ ~})" fl)))
                  (when (ia64-entry-lslot e)
                    (emit " :lslot (~{~A~^ ~})" (ia64-entry-lslot e)))
                  (emit "~%  :syntax ~A" (ia64-lisp-string (ia64-entry-syntax e)))
                  (when (aref also i)
                    (emit "~%  :also (~{~A~^ ~})"
                          (mapcar (lambda (j) (ia64-lisp-string (ia64-entry-syntax (aref entries j)))) (aref also i))))
                  (emit-line ")"))))))))))

(ia64)
