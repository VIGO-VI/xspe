;;;; alpha.lisp - the Alpha AXP opcode table of GNU binutils as src/isa/alpha/gen/opcodes.lisp (was tools/alphagen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: dir (a binutils source tree, GPL-3.0-or-later), version (its version), targets (NAME:EXT,EXT.../...:
;;;; one per CPU model of src/isa/alpha/model, with the extensions of its AMASK [AAH]: base, bwx, fix, cix, mvi).
;;;; It reads include/opcode/alpha.h and opcodes/alpha-opc.c (the macros, and the tables alpha_opcodes[] and
;;;; alpha_operands[]) and writes one
;;;;
;;;;   (defalphaenc addl.i "010000 ra:5 lit:8 1 0000000 rc:5" :in (:ev4 ...)
;;;;     :ext :base :syntax "addl Ra,#lit,Rc")
;;;;
;;;; per encoding of the targets. The encoding is the 32-bit instruction word MSB first, in the notation of
;;;; definsn (src/core/isa.lisp): runs of 0/1 for the bits of the entry's mask, name:width for an operand field,
;;;; '.' for a bit that is neither (the operate format's bits 15-13 in its register form, which the handbook
;;;; calls SBZ [AAH] 3.3.3).
;;;;
;;;; Fields, from alpha_operands[] (each operand's width and shift):
;;;;   ra rb rc    the integer registers at bits 25-21, 20-16, 4-0
;;;;   fa fb fc    the floating registers at the same places
;;;;   lit         the operate format's 8-bit literal, bits 20-13
;;;;   disp        the memory format's 16-bit displacement (bits 15-0) or the branch format's 21-bit one
;;;;               (bits 20-0)
;;;;   hint        JMP/JSR/RET/JSR_COROUTINE's 14-bit hint, bits 13-0
;;;;   palfn       CALL_PAL's 26-bit function, bits 25-0
;;;; A register operand that binutils writes as "must be R31/F31" (its fake operands ZA ZB ZC) is a field all
;;;; the same, named by its place: the decoder does not test it, the semantics read or ignore it as the handbook
;;;; says. Its class (r or f) is the class of the entry's other register operands: f when the entry has a
;;;; floating register.
;;;;
;;;; Names. An instruction is named by binutils' mnemonic, with .i for the literal form of an operate
;;;; instruction (addl, addl.i) and its qualifiers after '/' as binutils writes them (addt/sui, cvttq/svc). The
;;;; name of a key (an encoding: match and mask) is the mnemonic that binutils' disassembler prints for a general
;;;; word of it: the first entry in table order with no fake operand (or, when every entry has one, the first
;;;; entry). An entry whose words all belong to another key's general entry (sextl in addl, mov in or, halt in
;;;; call_pal, unop in ldq_u) is another spelling of that key: :also lists its syntax.
;;;;
;;;; Extensions. binutils tags its entries BASE, BWX, CIX and MAX (the handbook's MVI). Its CIX tag holds two
;;;; extensions of the handbook [AAH] 4.? *(unverified)*, AMASK bit 1 FIX (the floating-point extension: the
;;;; square roots and ITOFx of opcode 14, FTOIx of opcode 1C) and bit 2 CIX (the count extension: CTPOP CTLZ
;;;; CTTZ of opcode 1C); the generator splits it by the opcode and the function: an entry of opcode 14, or of
;;;; opcode 1C in the floating-point format, is fix, else cix. The EV4-, EV5- and EV6-specific entries
;;;; (binutils' EV4, EV5, EV6 tags: the PALcode instructions HW_MFPR, HW_LD, HW_REI ... of each chip) are left
;;;; out: those opcodes (19 1B 1D 1E 1F) are reserved for PALcode, and an instruction of them outside PAL mode
;;;; is an OPCDEC [AAH] 6.? *(unverified)*. The PALcode is the machine's (src/isa/alpha/README.md), so the
;;;; generic entries pal19 ... pal1f (binutils BASE) name them.
;;;;
;;;; An overlap of two encodings in one target is an error, as is an operand the generator does not read. The
;;;; output depends only on the table, so a rerun gives identical bytes.

(in-package :isagen)

;;; ---- C: comments, macros, enums, initializers and constant expressions (alpha-c-)
;;;
;;; A C source as the tables of binutils need it: its #define lines (object-like and function-like, with no #
;;; or ##), its enums, a braced initializer, and an integer constant expression over the two. Conditionals are
;;; not read: each #define counts, the last one of a name wins. A token is (:int . value), (:str . text),
;;; (:id . name), or a string for a punctuator.

(defun alpha-c-clean (text)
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

(defun alpha-c-ident-char-p (c) (or (alphanumericp c) (char= c #\_)))

(defparameter *alpha-c-puncts* '("<<=" ">>=" "..." "<<" ">>" "<=" ">=" "==" "!=" "&&" "||" "->" "++" "--" "##"
                              "+=" "-=" "*=" "/=" "|=" "&=" "^="))

(defun alpha-c-lex (text)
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
              ((alpha-c-ident-char-p c)
               (loop while (and (scan-peek s) (alpha-c-ident-char-p (scan-peek s))) do (incf (scan-pos s)))
               (push (cons :id (subseq text p (scan-pos s))) out))
              (t
               (let ((op (find-if (lambda (o) (and (<= (+ p (length o)) n) (string= o text :start2 p :end2 (+ p (length o)))))
                                  *alpha-c-puncts*)))
                 (let ((tok (or op (string c))))
                   (setf (scan-pos s) (+ p (length tok)))
                   (push tok out)))))))))

(defun alpha-c-id-p (tok &optional name)
  (and (consp tok) (eq (car tok) :id) (or (null name) (string= (cdr tok) name))))

(defstruct (alpha-c (:constructor %make-alpha-c))
  (defines (make-hash-table :test #'equal))
  (enums (make-hash-table :test #'equal))
  (tokens #() :type simple-vector)
  (cache (make-hash-table :test #'equal)))

(defun alpha-c-split-lines (text)
  "the preprocessor lines of TEXT, and TEXT with each of them empty"
  (let ((lines (split text (string #\Newline) :keep-empty t)) (pp nil))
    (values (progn (dolist (l lines) (when (prefixp "#" (string-left-trim '(#\Space #\Tab) l)) (push l pp)))
                   (nreverse pp))
            (with-output-to-string (o)
              (dolist (l lines)
                (unless (prefixp "#" (string-left-trim '(#\Space #\Tab) l)) (write-string l o))
                (terpri o))))))

(defun alpha-c-define (c line)
  "record the #define of LINE"
  (let* ((l (string-left-trim '(#\Space #\Tab) (subseq (string-left-trim '(#\Space #\Tab) line) 1))))
    (when (prefixp "define" l)
      (let* ((rest (string-left-trim '(#\Space #\Tab) (subseq l 6)))
             (end (or (position-if-not #'alpha-c-ident-char-p rest) (length rest)))
             (name (subseq rest 0 end)))
        (if (and (< end (length rest)) (char= (char rest end) #\())
            (let* ((close (or (position #\) rest :start end) (die "#define ~A: no ')'" name)))
                   (params (mapcar #'trim (split (subseq rest (1+ end) close) ","))))
              (setf (gethash name (alpha-c-defines c))
                    (list* :function params (alpha-c-lex (subseq rest (1+ close))))))
            (setf (gethash name (alpha-c-defines c)) (cons :object (alpha-c-lex (subseq rest end)))))))))

(defun alpha-c-read (paths)
  "the C files at PATHS (a path or a list of them, read in order as one text): their macros, enums and tokens"
  (let ((c (%make-alpha-c))
        (text (with-output-to-string (o)
                (dolist (p (if (listp paths) paths (list paths)))
                  (write-string (file-string p) o)
                  (terpri o)))))
    (multiple-value-bind (pp body) (alpha-c-split-lines (alpha-c-clean text))
      (dolist (l pp) (alpha-c-define c l))
      (setf (alpha-c-tokens c) (coerce (alpha-c-lex body) 'simple-vector)))
    (alpha-c-read-enums c)
    c))

(defun alpha-c-cond-value (c toks)
  "the value of the #if expression TOKS: defined X is 1 or 0, a name with no value 0"
  (let ((out nil))
    (loop while toks
          do (let ((tk (pop toks)))
               (if (alpha-c-id-p tk "defined")
                   (let* ((paren (equal (first toks) "("))
                          (name (progn (when paren (pop toks)) (cdr (pop toks)))))
                     (when paren (pop toks))
                     (push (cons :int (if (gethash name (alpha-c-defines c)) 1 0)) out))
                   (push tk out))))
    (alpha-c-eval c (mapcar (lambda (tk)
                            (if (and (alpha-c-id-p tk) (not (nth-value 1 (gethash (cdr tk) (alpha-c-enums c)))))
                                (cons :int 0)
                                tk))
                          (alpha-c-expand c (nreverse out))))))

(defun alpha-c-read-pp (paths &optional predefined)
  "the C files at PATHS read as the preprocessor reads them, in order: each #define and #undef where it stands,
   the conditionals obeyed, every other line's macros expanded with the macros of its place (#include is not
   read). PREDEFINED names macros defined first: a name (as 1) or (name . integer). The tokens are expanded:
   read an array with EXPAND NIL"
  (let ((c (%make-alpha-c)) (out nil) (pending nil) (stack nil) (live t))
    (dolist (d predefined)
      (setf (gethash (if (consp d) (car d) d) (alpha-c-defines c)) (list :object (cons :int (if (consp d) (cdr d) 1)))))
    (flet ((flush ()
             (when pending
               (dolist (tk (alpha-c-expand c (nreverse pending))) (push tk out))
               (setq pending nil))))
      (dolist (path (if (listp paths) paths (list paths)))
        (dolist (line (split (alpha-c-clean (file-string path)) (string #\Newline) :keep-empty t))
          (let ((l (string-left-trim '(#\Space #\Tab) line)))
            (if (prefixp "#" l)
                (let* ((d (string-left-trim '(#\Space #\Tab) (subseq l 1)))
                       (end (or (position-if-not #'alpha-c-ident-char-p d) (length d)))
                       (word (subseq d 0 end))
                       (rest (subseq d end)))
                  (flush)
                  (cond ((member word '("if" "ifdef" "ifndef") :test #'string=)
                         (push (cons live nil) stack)
                         (when live
                           (let ((v (cond ((string= word "if") (/= 0 (alpha-c-cond-value c (alpha-c-lex rest))))
                                          ((string= word "ifdef") (and (gethash (trim rest) (alpha-c-defines c)) t))
                                          (t (not (gethash (trim rest) (alpha-c-defines c)))))))
                             (setf (cdr (first stack)) v live v))))
                        ((string= word "elif")
                         (unless stack (die "#elif with no #if"))
                         (if (and (car (first stack)) (not (cdr (first stack))))
                             (let ((v (/= 0 (alpha-c-cond-value c (alpha-c-lex rest)))))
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
                        ((string= word "define") (alpha-c-define c l))
                        ((string= word "undef") (remhash (trim rest) (alpha-c-defines c)))))
                (when live
                  (dolist (tk (alpha-c-lex line)) (push tk pending)))))))
      (flush))
    (when stack (die "an #if with no #endif"))
    (setf (alpha-c-tokens c) (coerce (nreverse out) 'simple-vector))
    (alpha-c-read-enums c)
    c))

(defun alpha-c-read-enums (c)
  "each enumerator of C's enums, with its value"
  (let* ((v (alpha-c-tokens c)) (n (length v)) (i 0))
    (loop while (< i n)
          do (if (and (alpha-c-id-p (aref v i) "enum")
                      (let ((j (if (and (< (1+ i) n) (alpha-c-id-p (aref v (1+ i)))) (+ i 2) (1+ i))))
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
                         (setq next (alpha-c-eval c (nreverse expr))))
                       (setf (gethash name (alpha-c-enums c)) next)
                       (incf next)
                       (when (equal (aref v i) ",") (incf i)))))
                 (incf i)))))

(defun alpha-c-expand (c toks &optional hide)
  "TOKS with their macros expanded"
  (let ((out nil))
    (loop while toks
          do (let ((tk (pop toks)))
               (let ((d (and (alpha-c-id-p tk) (not (member (cdr tk) hide :test #'string=))
                             (gethash (cdr tk) (alpha-c-defines c)))))
                 (cond ((null d) (push tk out))
                       ((eq (car d) :object)
                        (dolist (x (alpha-c-expand c (cdr d) (cons (cdr tk) hide))) (push x out)))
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
                            (let* ((vals (mapcar (lambda (a) (alpha-c-expand c a hide)) args))
                                   (body (alpha-c-substitute (cddr d) params args vals)))
                              (dolist (x (alpha-c-expand c body (cons (cdr tk) hide))) (push x out))))))))))
    (nreverse out)))

(defun alpha-c-spell (tok)
  "the text of a token"
  (cond ((stringp tok) tok)
        ((eq (car tok) :str) (format nil "~S" (cdr tok)))
        ((eq (car tok) :int) (format nil "~D" (cdr tok)))
        (t (cdr tok))))

(defun alpha-c-substitute (body params args vals)
  "BODY with each parameter its argument: #P the argument's text as a string, P ## Q one token of both texts,
   else the expanded argument"
  (let ((out nil))
    (flet ((param (tk) (and (alpha-c-id-p tk) (position (cdr tk) params :test #'string=))))
      (loop while body
            do (let ((tk (pop body)))
                 (cond ((and (equal tk "#") body (param (first body)))
                        (push (cons :str (format nil "~{~A~^ ~}" (mapcar #'alpha-c-spell (nth (param (pop body)) args)))) out))
                       ((and (equal (first body) "##") (rest body))
                        (pop body)
                        (let* ((r (pop body))
                               (left (if (param tk) (nth (param tk) args) (list tk)))
                               (right (if (param r) (nth (param r) args) (list r))))
                          (dolist (x (alpha-c-lex (format nil "~{~A~}~{~A~}" (mapcar #'alpha-c-spell left) (mapcar #'alpha-c-spell right))))
                            (push x out))))
                       ((param tk) (dolist (x (nth (param tk) vals)) (push x out)))
                       (t (push tk out))))))
    (nreverse out)))

(defparameter *alpha-c-types* '("unsigned" "signed" "int" "long" "short" "char" "const" "uint64_t" "uint32_t"
                             "uint16_t" "uint8_t" "int64_t" "int32_t" "int16_t" "int8_t" "size_t" "bfd_vma"
                             "bfd_uint64_t" "bfd_int64_t" "ppc_cpu_t" "ia64_insn"))

(defun alpha-c-eval (c toks)
  "the value of the constant expression TOKS"
  (let* ((v (coerce (alpha-c-expand c toks) 'simple-vector)) (i 0) (n (length v)))
    (labels ((peek () (and (< i n) (aref v i)))
             (next () (prog1 (aref v i) (incf i)))
             (expect (x) (unless (equal (peek) x) (die "'~A' expected in ~S" x toks)) (incf i))
             (cast-p ()
               (and (equal (peek) "(") (< (1+ i) n) (alpha-c-id-p (aref v (1+ i)))
                    (let ((j (1+ i)))
                      (loop while (and (< j n) (alpha-c-id-p (aref v j))
                                       (member (cdr (aref v j)) *alpha-c-types* :test #'string=))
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
                       ((alpha-c-id-p tk)
                        (next)
                        (multiple-value-bind (val found) (gethash (cdr tk) (alpha-c-enums c))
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

(defun alpha-c-init-at (v i)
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
               (multiple-value-bind (sub j) (alpha-c-init-at v i)
                 (push (cons :list sub) out)
                 (setq cur nil i j)
                 (when (equal (aref v i) ",") (incf i))))
              (t (when (equal tk "(") (incf depth))
                 (when (equal tk ")") (decf depth))
                 (push tk cur) (incf i)))))))

(defun alpha-c-array (c name &optional (expand t))
  "the initializer of the array NAME, its macros expanded unless EXPAND is NIL: the list of its elements"
  (let* ((v (alpha-c-tokens c)) (n (length v)))
    (dotimes (i n (die "no array ~A" name))
      (when (and (alpha-c-id-p (aref v i) name) (< (1+ i) n) (equal (aref v (1+ i)) "["))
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
                (return (values (alpha-c-init-at (coerce (if expand (alpha-c-expand c toks) toks) 'simple-vector)
                                               0)))))))))))

(defun alpha-c-value (c elt)
  "the integer value of an initializer element (each distinct element is evaluated once)"
  (when (eq (first elt) :list) (die "a list where a value is expected"))
  (multiple-value-bind (v found) (gethash elt (alpha-c-cache c))
    (if found v (setf (gethash elt (alpha-c-cache c)) (alpha-c-eval c elt)))))

(defun alpha-c-string (elt)
  "the string of an initializer element (adjacent strings joined), NIL for 0"
  (cond ((and elt (every (lambda (tk) (and (consp tk) (eq (car tk) :str))) elt))
         (format nil "~{~A~}" (mapcar #'cdr elt)))
        ((equal elt '((:int . 0))) nil)
        (t (die "not a string: ~S" elt))))

(defun alpha-c-name (elt)
  "the identifier of an initializer element, or 0"
  (cond ((and (= (length elt) 1) (alpha-c-id-p (first elt))) (cdr (first elt)))
        ((equal elt '((:int . 0))) 0)
        (t (die "not a name: ~S" elt))))

;;; ---- the table

(defparameter *alpha-exts* '(("base" . 1) ("bwx" . 2) ("fix" . 4) ("cix" . 8) ("mvi" . 16)))

(defstruct (alpha-entry (:constructor make-alpha-entry (name opcode mask flags operands)))
  name opcode mask flags operands (match 0) (ext 0) (general t) (key-name "") (enc "") (syntax ""))

(defun alpha-macro (c name) (alpha-c-eval c (list (cons :id name))))

(defun alpha-ext-of (flags op)
  "the extension bit of a table entry, or 0 for one left out; FLAGS: binutils' BASE BWX CIX MAX"
  (destructuring-bind (base bwx cix max) flags
    (let ((f (alpha-entry-flags op)) (major (logand (ash (alpha-entry-opcode op) -26) #x3F)))
      (cond ((and (zerop (logand f base)) (zerop (logand f (logior bwx cix max))))
             0)                         ; an EV4/EV5/EV6 PALcode instruction
            ((/= 0 (logand f bwx)) 2)
            ((/= 0 (logand f max)) 16)
            ((/= 0 (logand f cix))
             ;; opcode 14; opcode 1C's floating-point format (FTOIT FTOIS): its mask holds the 11-bit function
             (if (or (= major #x14) (and (= major #x1C) (= (alpha-entry-mask op) #xFC00FFE0))) 4 8))
            (t 1)))))

(defun alpha ()
  (let* ((dir (need-setting "dir"))
         (version (need-setting "version"))
         (c (alpha-c-read (list (format nil "~A/include/opcode/alpha.h" dir) (format nil "~A/opcodes/alpha-opc.c" dir))))
         (targets (mapcar (lambda (tg)
                            (let ((colon (position #\: tg)) (exts 0))
                              (unless (and colon (plusp colon)) (die "bad target ~A (NAME:EXT,...)" tg))
                              (dolist (e (split (subseq tg (1+ colon)) ","))
                                (let ((x (assoc e *alpha-exts* :test #'string=)))
                                  (unless x (die "unknown extension ~A" e))
                                  (setq exts (logior exts (cdr x)))))
                              (cons (subseq tg 0 colon) exts)))
                          (split (need-setting "targets") "/")))
         ;; the operands: (bits shift flags), by index
         (operands (coerce (mapcar (lambda (o)
                                     (let ((f (rest o)))
                                       (list (alpha-c-value c (first f)) (alpha-c-value c (second f))
                                             (alpha-c-value c (fourth f)))))
                                   (alpha-c-array c "alpha_operands"))
                           'simple-vector))
         (flags (mapcar (lambda (n) (alpha-macro c n)) '("AXP_OPCODE_BASE" "AXP_OPCODE_BWX" "AXP_OPCODE_CIX" "AXP_OPCODE_MAX")))
         (fake (alpha-macro c "AXP_OPERAND_FAKE"))
         (fpr (alpha-macro c "AXP_OPERAND_FPR"))
         (o (let ((h (make-hash-table :test #'equal)))
              (dolist (n '("RA" "RB" "RC" "FA" "FB" "FC" "ZA" "ZB" "ZC" "PRB" "CPRB" "RBA" "RCA" "DRC1" "DRC2" "DFC1"
                           "DFC2" "LIT" "MDISP" "BDISP" "PALFN" "JMPHINT" "RETHINT") h)
                (setf (gethash n h) (alpha-macro c n)))))
         (nops (1+ (gethash "RETHINT" o)))
         (entries nil))
    (when (null targets) (die "no target"))
    (labels ((is (x n) (= x (gethash n o)))
             (is-fake (x) (/= 0 (logand (third (aref operands x)) fake)))
             (ops (e) (loop for x in (alpha-entry-operands e) for k from 0 while (and (< k 4) (/= x 0)) collect x))
             (field-name (e x)
               (let ((f (some (lambda (y) (/= 0 (logand (third (aref operands y)) fpr))) (ops e))))
                 (cond ((is x "RA") "ra")
                       ((or (is x "RB") (is x "PRB") (is x "CPRB")) "rb")
                       ((or (is x "RC") (is x "DRC1") (is x "DRC2")) "rc")
                       ((is x "FA") "fa") ((is x "FB") "fb")
                       ((or (is x "FC") (is x "DFC1") (is x "DFC2")) "fc")
                       ((is x "ZA") (if f "fa" "ra")) ((is x "ZB") (if f "fb" "rb")) ((is x "ZC") (if f "fc" "rc"))
                       ((is x "LIT") "lit")
                       ((or (is x "MDISP") (is x "BDISP")) "disp")
                       ((is x "PALFN") "palfn")
                       ((or (is x "JMPHINT") (is x "RETHINT")) "hint"))))
             (operand-syntax (x)
               (cond ((is x "RA") "Ra") ((is x "RB") "Rb")
                     ((or (is x "RC") (is x "DRC1") (is x "DRC2")) "Rc")
                     ((is x "FA") "Fa") ((is x "FB") "Fb")
                     ((or (is x "FC") (is x "DFC1") (is x "DFC2")) "Fc")
                     ((or (is x "PRB") (is x "CPRB")) "(Rb)")
                     ((is x "LIT") "#lit") ((is x "MDISP") "disp") ((is x "BDISP") "label") ((is x "PALFN") "palfn")
                     ((or (is x "JMPHINT") (is x "RETHINT")) "hint")))
             (build (e)
               (let ((owner (make-array 32 :initial-element nil)) (lit nil) (mask (alpha-entry-mask e)))
                 (setf (alpha-entry-match e) (logand (alpha-entry-opcode e) mask)
                       (alpha-entry-ext e) (alpha-ext-of flags e)
                       (alpha-entry-general e) (notany #'is-fake (ops e)))
                 (dolist (x (ops e))
                   (when (>= x nops) (die "~A: operand ~D not read" (alpha-entry-name e) x))
                   (unless (or (is x "RBA") (is x "RCA")) ; a copy of another field
                     (let ((f (or (field-name e x) (die "~A: operand ~D not read" (alpha-entry-name e) x)))
                           (d (aref operands x)))
                       (when (is x "LIT") (setq lit t))
                       (loop for b from (second d) below (+ (second d) (first d))
                             do (when (logbitp b mask) (die "~A: operand ~A over a fixed bit" (alpha-entry-name e) f))
                                (when (and (aref owner b) (string/= (aref owner b) f))
                                  (die "~A: operands ~A and ~A overlap" (alpha-entry-name e) (aref owner b) f))
                                (setf (aref owner b) f)))))
                 (setf (alpha-entry-enc e)
                       (let ((parts nil) (b 31) (match (alpha-entry-match e)))
                         (loop while (>= b 0)
                               do (cond ((logbitp b mask)
                                         (push (with-output-to-string (s)
                                                 (loop while (and (>= b 0) (logbitp b mask))
                                                       do (write-char (if (logbitp b match) #\1 #\0) s) (decf b)))
                                               parts))
                                        ((aref owner b)
                                         (let ((f (aref owner b)) (lo b))
                                           (loop while (and (> lo 0) (equal (aref owner (1- lo)) f)) do (decf lo))
                                           (push (format nil "~A:~D" f (1+ (- b lo))) parts)
                                           (setq b (1- lo))))
                                        (t
                                         (push (with-output-to-string (s)
                                                 (loop while (and (>= b 0) (not (logbitp b mask)) (not (aref owner b)))
                                                       do (write-char #\. s) (decf b)))
                                               parts))))
                         (format nil "~{~A~^ ~}" (nreverse parts))))
                 (setf (alpha-entry-key-name e) (format nil "~A~A" (alpha-entry-name e) (if lit ".i" "")))
                 (setf (alpha-entry-syntax e)
                       (let ((s (alpha-entry-name e)) (first t))
                         (dolist (x (ops e) s)
                           (let ((y (operand-syntax x)))
                             (when (and y (not (is-fake x)))
                               (setq s (if (is x "PRB") (format nil "~A~A" s y)
                                           (format nil "~A~A~A" s (if first " " ",") y))
                                     first nil)))))))))
      (dolist (elt (alpha-c-array c "alpha_opcodes"))
        (let* ((f (rest elt))
               (e (make-alpha-entry (alpha-c-string (first f)) (ldb (byte 32 0) (alpha-c-value c (second f)))
                                    (ldb (byte 32 0) (alpha-c-value c (third f))) (alpha-c-value c (fourth f))
                                    (mapcar (lambda (x) (alpha-c-value c x)) (rest (fifth f))))))
          (unless (zerop (alpha-ext-of flags e))
            (build e)
            (push e entries))))
      (let* ((entries (coerce (nreverse entries) 'simple-vector))
             (ne (length entries)) (nt (length targets))
             (tv (coerce targets 'simple-vector))
             (matches (map 'simple-vector #'alpha-entry-match entries))
             (masks (map 'simple-vector #'alpha-entry-mask entries))
             (general (map 'simple-vector #'alpha-entry-general entries))
             (exts (map 'simple-vector #'alpha-entry-ext entries))
             ;; the entries by mask, then by match: the keys that hold a word are found by a lookup per mask
             (distinct-masks (remove-duplicates (coerce masks 'list)))
             (by-key (let ((h (make-hash-table :test #'equal)))
                       (loop for i from (1- ne) downto 0
                             do (push i (gethash (cons (aref masks i) (aref matches i)) h)))
                       h))
             ;; for each distinct extension set, by its targets' exts: canon and the also lists
             (canon-of (make-hash-table))
             (also-of (make-hash-table)))
        (labels ((holders (i)
                   ;; the entries whose key holds every word of I, in table order
                   (sort (loop for m in distinct-masks
                               when (= (logand (aref masks i) m) m)
                                 append (copy-list (gethash (cons m (logand (aref matches i) m)) by-key)))
                         #'<))
                 (state (x)
                   ;; (canon . also) for the extension set X
                   (or (gethash x canon-of)
                       (let ((canon (make-array ne :initial-element nil))
                             (also (make-array ne :initial-element nil)))
                         (flet ((in (i) (/= 0 (logand (aref exts i) x))))
                           ;; the entry naming I's key, or -1 when I's words belong to another key's general entry
                           (flet ((key-owner (i)
                                    (if (some (lambda (j) (and (in j) (aref general j)
                                                               (not (and (= (aref masks j) (aref masks i))
                                                                         (= (aref matches j) (aref matches i))))))
                                              (holders i))
                                        -1
                                        (let ((same (remove-if-not #'in (gethash (cons (aref masks i) (aref matches i)) by-key))))
                                          (or (find-if (lambda (j) (aref general j)) same) (first same) -1)))))
                             (dotimes (i ne)
                               (when (and (in i) (= (key-owner i) i)) (setf (aref canon i) t)))
                             ;; the canonical entry whose key holds I's words, for each I not canonical
                             (dotimes (j ne)
                               (when (and (in j) (not (aref canon j)))
                                 (let ((o (find-if (lambda (k) (and (in k) (aref canon k))) (holders j))))
                                   (when o (push j (aref also o))))))))
                         (dotimes (i ne) (setf (aref also i) (nreverse (aref also i))))
                         (setf (gethash x also-of) also)
                         (setf (gethash x canon-of) canon))))
                 (canon-p (ti i) (aref (state (cdr (aref tv ti))) i)))
          ;; no two canonical encodings of a target overlap
          (let ((checked nil))
            (dotimes (ti nt)
              (let ((x (cdr (aref tv ti))))
                (unless (member x checked)
                  (push x checked)
                  (let ((cs (let ((canon (state x))) (loop for i below ne when (aref canon i) collect i))))
                    (loop for (i . rest) on cs
                          do (let ((ma (aref matches i)) (ka (aref masks i)))
                               (dolist (j rest)
                                 (when (zerop (logand (logxor ma (aref matches j)) ka (aref masks j)))
                                   (die "~A and ~A overlap in target ~A" (alpha-entry-key-name (aref entries i))
                                        (alpha-entry-key-name (aref entries j)) (car (aref tv ti))))))))))))
          ;; one name per key
          (let ((names (make-hash-table :test #'equal)))
            (dotimes (i ne)
              (when (loop for ti below nt thereis (canon-p ti i))
                (let* ((n (alpha-entry-key-name (aref entries i))) (k (gethash n names)))
                  (if (and k (not (and (= (aref masks k) (aref masks i)) (= (aref matches k) (aref matches i)))))
                      (die "two keys named ~A" n)
                      (unless k (setf (gethash n names) i)))))))
          (emit-line ";;;; opcodes.lisp - Alpha AXP instruction encodings (generated, do not edit).")
          (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
          (emit-line ";;;;")
          (emit ";;;; GENERATED by tools/isagen (alpha.lisp) from GNU binutils ~A, opcodes/alpha-opc.c~%" version)
          (emit ";;;; (GPL-3.0-or-later) [BINUTILS], for the targets~{ ~A~}.~%" (mapcar #'car targets))
          (emit-line ";;;; Do not edit: build with -DXSPE_REGEN=ON and run the target alpha-regen")
          (emit-line ";;;; (src/isa/alpha/README.md). Each line: the instruction word MSB first")
          (emit-line ";;;; (tools/isagen/alpha.lisp gives the field names), the models that have")
          (emit-line ";;;; the encoding, its extension, binutils' syntax, and the other spellings of")
          (emit-line ";;;; the same words.")
          (emit-line)
          (emit-line "(in-package :isa.alpha)")
          (emit-line)
          (dotimes (i ne)
            (when (loop for ti below nt thereis (canon-p ti i))
              (let ((e (aref entries i))
                    ;; the other spellings of these words in these targets
                    (also (sort (remove-duplicates
                                 (loop for ti below nt
                                       when (canon-p ti i) append (copy-list (aref (gethash (cdr (aref tv ti)) also-of) i))))
                                #'<)))
                (emit "(defalphaenc ~A \"~A\" :in (~{:~A~^ ~}) :ext :~A~%  :syntax \"~A\"" (alpha-entry-key-name e)
                      (alpha-entry-enc e) (loop for ti below nt when (canon-p ti i) collect (car (aref tv ti)))
                      (car (rassoc (alpha-entry-ext e) *alpha-exts*)) (alpha-entry-syntax e))
                (when also
                  (emit "~%  :also (~{\"~A\"~^ ~})" (mapcar (lambda (j) (alpha-entry-syntax (aref entries j))) also)))
                (emit-line ")")))))))))

(alpha)
