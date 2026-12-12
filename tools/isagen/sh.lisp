;;;; sh.lisp - the SuperH opcode table of GNU binutils as src/isa/sh/gen/opcodes.lisp (was tools/shgen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: in (binutils' opcodes/sh-opc.h, GPL-3.0-or-later), version (the binutils version), targets
;;;; (NAME:ARCH/NAME:ARCH...). It reads the header's macros and enums and the table sh_table[], and writes one
;;;;
;;;;   (defshenc add.i.n "0111 n:4 i:8" :in (:sh1 :sh2 :sh3 :sh4)
;;;;     :syntax "add #imm,Rn")
;;;;
;;;; per encoding of the targets. The encoding is the 16-bit instruction word MSB first, in the notation of
;;;; definsn (src/core/isa.lisp): runs of 0/1 for the fixed nibbles, name:width for an operand field. The fields,
;;;; from binutils' nibble kinds (sh_nibble_type, and the disassembler opcodes/sh-dis.c for where each kind sits):
;;;;
;;;;   n:4 m:4   REG_N, REG_M: a general register (or an FPU register: the instruction says which); binutils
;;;;             names the first register nibble n, also where the manual calls it m (LDC Rm,SR)
;;;;   dn:3      REG_N_D, the nibble nnn0: a double register DR(2 dn)
;;;;   vn:2 vm:2 REG_NM, the nibble nnmm: the vectors FV(4 vn), FV(4 vm)
;;;;   vn:2      REG_N_B01, the nibble nn01 of FTRV: FV(4 vn)
;;;;   b:3       REG_B, the nibble 1bbb: the banked register Rb_BANK
;;;;   i:8       IMM0_8S, IMM0_8U, IMM1_8: an 8-bit immediate (the semantics say whether it is signed)
;;;;   d:4 d:8 d:12   a displacement: IMM0_4, IMM1_4 and their BY2 and BY4 forms, IMM0_8BY2/BY4,
;;;;             PCRELIMM_8BY2/BY4, BRANCH_8, BRANCH_12 (the semantics scale it and say whether it is signed)
;;;;
;;;; The name of an instruction is binutils' mnemonic ('/' written '-': cmp-eq, bt-s) with a tag for each
;;;; operand, joined by '.': i (#imm), n m (Rn Rm), r0, d (a branch target), atn atm (@Rn @Rm), pin pim (@Rn+
;;;; @Rm+), pdn pdm (@-Rn @-Rm), dispn dispm (@(disp,Rn)), r0n r0m (@(R0,Rn)), dispgbr (@(disp,GBR)), r0gbr
;;;; (@(R0,GBR)), disppc (@(disp,PC)), bank (Rn_BANK), the control registers by name (sr gbr vbr ssr spc sgr dbr
;;;; mach macl pr), frn frm drn drm xdn xdm fvn fvm xmtrx fr0 fpul fpscr for the FPU. Two keys that would get
;;;; one name get -2, -3 ... in table order.
;;;;
;;;; Targets. NAME is a model (src/isa/sh/model), ARCH one of binutils' arch sets (sh1 sh2 sh2e sh-dsp sh3
;;;; sh3-nommu sh3e sh4 sh4-nofpu sh4a ...). An entry is in a target when binutils' own test,
;;;; SH_MERGE_ARCH_SET_VALID, holds for the entry's arch and the target's: a base architecture, an MMU kind and
;;;; a coprocessor kind in common. The 32-bit SH-2A entries (arch_op32) are left out.
;;;;
;;;; One encoding per key (match, mask) and target: the first entry of the table in the target names it. The
;;;; other entries of the key in the target are its other spellings, which FPSCR.PR or FPSCR.SZ choose at run
;;;; time (fadd FRm,FRn and fadd DRm,DRn) or which are aliases (bt.s, bt/s): :also lists them. A key whose
;;;; targets choose different first entries is written once per entry, each with its targets in :in.
;;;;
;;;; The output depends only on the table, so a rerun gives identical bytes.

(in-package :isagen)

;;; ---- C: comments, macros, enums, initializers and constant expressions (sh-c-)
;;;
;;; A C source as the tables of binutils need it: its #define lines (object-like and function-like, with no #
;;; or ##), its enums, a braced initializer, and an integer constant expression over the two. Conditionals are
;;; not read: each #define counts, the last one of a name wins. A token is (:int . value), (:str . text),
;;; (:id . name), or a string for a punctuator.

(defun sh-c-clean (text)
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

(defun sh-c-ident-char-p (c) (or (alphanumericp c) (char= c #\_)))

(defparameter *sh-c-puncts* '("<<=" ">>=" "..." "<<" ">>" "<=" ">=" "==" "!=" "&&" "||" "->" "++" "--" "##"
                              "+=" "-=" "*=" "/=" "|=" "&=" "^="))

(defun sh-c-lex (text)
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
              ((sh-c-ident-char-p c)
               (loop while (and (scan-peek s) (sh-c-ident-char-p (scan-peek s))) do (incf (scan-pos s)))
               (push (cons :id (subseq text p (scan-pos s))) out))
              (t
               (let ((op (find-if (lambda (o) (and (<= (+ p (length o)) n) (string= o text :start2 p :end2 (+ p (length o)))))
                                  *sh-c-puncts*)))
                 (let ((tok (or op (string c))))
                   (setf (scan-pos s) (+ p (length tok)))
                   (push tok out)))))))))

(defun sh-c-id-p (tok &optional name)
  (and (consp tok) (eq (car tok) :id) (or (null name) (string= (cdr tok) name))))

(defstruct (sh-c (:constructor %make-sh-c))
  (defines (make-hash-table :test #'equal))
  (enums (make-hash-table :test #'equal))
  (tokens #() :type simple-vector)
  (cache (make-hash-table :test #'equal)))

(defun sh-c-split-lines (text)
  "the preprocessor lines of TEXT, and TEXT with each of them empty"
  (let ((lines (split text (string #\Newline) :keep-empty t)) (pp nil))
    (values (progn (dolist (l lines) (when (prefixp "#" (string-left-trim '(#\Space #\Tab) l)) (push l pp)))
                   (nreverse pp))
            (with-output-to-string (o)
              (dolist (l lines)
                (unless (prefixp "#" (string-left-trim '(#\Space #\Tab) l)) (write-string l o))
                (terpri o))))))

(defun sh-c-define (c line)
  "record the #define of LINE"
  (let* ((l (string-left-trim '(#\Space #\Tab) (subseq (string-left-trim '(#\Space #\Tab) line) 1))))
    (when (prefixp "define" l)
      (let* ((rest (string-left-trim '(#\Space #\Tab) (subseq l 6)))
             (end (or (position-if-not #'sh-c-ident-char-p rest) (length rest)))
             (name (subseq rest 0 end)))
        (if (and (< end (length rest)) (char= (char rest end) #\())
            (let* ((close (or (position #\) rest :start end) (die "#define ~A: no ')'" name)))
                   (params (mapcar #'trim (split (subseq rest (1+ end) close) ","))))
              (setf (gethash name (sh-c-defines c))
                    (list* :function params (sh-c-lex (subseq rest (1+ close))))))
            (setf (gethash name (sh-c-defines c)) (cons :object (sh-c-lex (subseq rest end)))))))))

(defun sh-c-read (paths)
  "the C files at PATHS (a path or a list of them, read in order as one text): their macros, enums and tokens"
  (let ((c (%make-sh-c))
        (text (with-output-to-string (o)
                (dolist (p (if (listp paths) paths (list paths)))
                  (write-string (file-string p) o)
                  (terpri o)))))
    (multiple-value-bind (pp body) (sh-c-split-lines (sh-c-clean text))
      (dolist (l pp) (sh-c-define c l))
      (setf (sh-c-tokens c) (coerce (sh-c-lex body) 'simple-vector)))
    (sh-c-read-enums c)
    c))

(defun sh-c-cond-value (c toks)
  "the value of the #if expression TOKS: defined X is 1 or 0, a name with no value 0"
  (let ((out nil))
    (loop while toks
          do (let ((tk (pop toks)))
               (if (sh-c-id-p tk "defined")
                   (let* ((paren (equal (first toks) "("))
                          (name (progn (when paren (pop toks)) (cdr (pop toks)))))
                     (when paren (pop toks))
                     (push (cons :int (if (gethash name (sh-c-defines c)) 1 0)) out))
                   (push tk out))))
    (sh-c-eval c (mapcar (lambda (tk)
                            (if (and (sh-c-id-p tk) (not (nth-value 1 (gethash (cdr tk) (sh-c-enums c)))))
                                (cons :int 0)
                                tk))
                          (sh-c-expand c (nreverse out))))))

(defun sh-c-read-pp (paths &optional predefined)
  "the C files at PATHS read as the preprocessor reads them, in order: each #define and #undef where it stands,
   the conditionals obeyed, every other line's macros expanded with the macros of its place (#include is not
   read). PREDEFINED names macros defined first: a name (as 1) or (name . integer). The tokens are expanded:
   read an array with EXPAND NIL"
  (let ((c (%make-sh-c)) (out nil) (pending nil) (stack nil) (live t))
    (dolist (d predefined)
      (setf (gethash (if (consp d) (car d) d) (sh-c-defines c)) (list :object (cons :int (if (consp d) (cdr d) 1)))))
    (flet ((flush ()
             (when pending
               (dolist (tk (sh-c-expand c (nreverse pending))) (push tk out))
               (setq pending nil))))
      (dolist (path (if (listp paths) paths (list paths)))
        (dolist (line (split (sh-c-clean (file-string path)) (string #\Newline) :keep-empty t))
          (let ((l (string-left-trim '(#\Space #\Tab) line)))
            (if (prefixp "#" l)
                (let* ((d (string-left-trim '(#\Space #\Tab) (subseq l 1)))
                       (end (or (position-if-not #'sh-c-ident-char-p d) (length d)))
                       (word (subseq d 0 end))
                       (rest (subseq d end)))
                  (flush)
                  (cond ((member word '("if" "ifdef" "ifndef") :test #'string=)
                         (push (cons live nil) stack)
                         (when live
                           (let ((v (cond ((string= word "if") (/= 0 (sh-c-cond-value c (sh-c-lex rest))))
                                          ((string= word "ifdef") (and (gethash (trim rest) (sh-c-defines c)) t))
                                          (t (not (gethash (trim rest) (sh-c-defines c)))))))
                             (setf (cdr (first stack)) v live v))))
                        ((string= word "elif")
                         (unless stack (die "#elif with no #if"))
                         (if (and (car (first stack)) (not (cdr (first stack))))
                             (let ((v (/= 0 (sh-c-cond-value c (sh-c-lex rest)))))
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
                        ((string= word "define") (sh-c-define c l))
                        ((string= word "undef") (remhash (trim rest) (sh-c-defines c)))))
                (when live
                  (dolist (tk (sh-c-lex line)) (push tk pending)))))))
      (flush))
    (when stack (die "an #if with no #endif"))
    (setf (sh-c-tokens c) (coerce (nreverse out) 'simple-vector))
    (sh-c-read-enums c)
    c))

(defun sh-c-read-enums (c)
  "each enumerator of C's enums, with its value"
  (let* ((v (sh-c-tokens c)) (n (length v)) (i 0))
    (loop while (< i n)
          do (if (and (sh-c-id-p (aref v i) "enum")
                      (let ((j (if (and (< (1+ i) n) (sh-c-id-p (aref v (1+ i)))) (+ i 2) (1+ i))))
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
                         (setq next (sh-c-eval c (nreverse expr))))
                       (setf (gethash name (sh-c-enums c)) next)
                       (incf next)
                       (when (equal (aref v i) ",") (incf i)))))
                 (incf i)))))

(defun sh-c-expand (c toks &optional hide)
  "TOKS with their macros expanded"
  (let ((out nil))
    (loop while toks
          do (let ((tk (pop toks)))
               (let ((d (and (sh-c-id-p tk) (not (member (cdr tk) hide :test #'string=))
                             (gethash (cdr tk) (sh-c-defines c)))))
                 (cond ((null d) (push tk out))
                       ((eq (car d) :object)
                        (dolist (x (sh-c-expand c (cdr d) (cons (cdr tk) hide))) (push x out)))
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
                            (let* ((vals (mapcar (lambda (a) (sh-c-expand c a hide)) args))
                                   (body (sh-c-substitute (cddr d) params args vals)))
                              (dolist (x (sh-c-expand c body (cons (cdr tk) hide))) (push x out))))))))))
    (nreverse out)))

(defun sh-c-spell (tok)
  "the text of a token"
  (cond ((stringp tok) tok)
        ((eq (car tok) :str) (format nil "~S" (cdr tok)))
        ((eq (car tok) :int) (format nil "~D" (cdr tok)))
        (t (cdr tok))))

(defun sh-c-substitute (body params args vals)
  "BODY with each parameter its argument: #P the argument's text as a string, P ## Q one token of both texts,
   else the expanded argument"
  (let ((out nil))
    (flet ((param (tk) (and (sh-c-id-p tk) (position (cdr tk) params :test #'string=))))
      (loop while body
            do (let ((tk (pop body)))
                 (cond ((and (equal tk "#") body (param (first body)))
                        (push (cons :str (format nil "~{~A~^ ~}" (mapcar #'sh-c-spell (nth (param (pop body)) args)))) out))
                       ((and (equal (first body) "##") (rest body))
                        (pop body)
                        (let* ((r (pop body))
                               (left (if (param tk) (nth (param tk) args) (list tk)))
                               (right (if (param r) (nth (param r) args) (list r))))
                          (dolist (x (sh-c-lex (format nil "~{~A~}~{~A~}" (mapcar #'sh-c-spell left) (mapcar #'sh-c-spell right))))
                            (push x out))))
                       ((param tk) (dolist (x (nth (param tk) vals)) (push x out)))
                       (t (push tk out))))))
    (nreverse out)))

(defparameter *sh-c-types* '("unsigned" "signed" "int" "long" "short" "char" "const" "uint64_t" "uint32_t"
                             "uint16_t" "uint8_t" "int64_t" "int32_t" "int16_t" "int8_t" "size_t" "bfd_vma"
                             "bfd_uint64_t" "bfd_int64_t" "ppc_cpu_t" "ia64_insn"))

(defun sh-c-eval (c toks)
  "the value of the constant expression TOKS"
  (let* ((v (coerce (sh-c-expand c toks) 'simple-vector)) (i 0) (n (length v)))
    (labels ((peek () (and (< i n) (aref v i)))
             (next () (prog1 (aref v i) (incf i)))
             (expect (x) (unless (equal (peek) x) (die "'~A' expected in ~S" x toks)) (incf i))
             (cast-p ()
               (and (equal (peek) "(") (< (1+ i) n) (sh-c-id-p (aref v (1+ i)))
                    (let ((j (1+ i)))
                      (loop while (and (< j n) (sh-c-id-p (aref v j))
                                       (member (cdr (aref v j)) *sh-c-types* :test #'string=))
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
                       ((sh-c-id-p tk)
                        (next)
                        (multiple-value-bind (val found) (gethash (cdr tk) (sh-c-enums c))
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

(defun sh-c-init-at (v i)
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
               (multiple-value-bind (sub j) (sh-c-init-at v i)
                 (push (cons :list sub) out)
                 (setq cur nil i j)
                 (when (equal (aref v i) ",") (incf i))))
              (t (when (equal tk "(") (incf depth))
                 (when (equal tk ")") (decf depth))
                 (push tk cur) (incf i)))))))

(defun sh-c-array (c name &optional (expand t))
  "the initializer of the array NAME, its macros expanded unless EXPAND is NIL: the list of its elements"
  (let* ((v (sh-c-tokens c)) (n (length v)))
    (dotimes (i n (die "no array ~A" name))
      (when (and (sh-c-id-p (aref v i) name) (< (1+ i) n) (equal (aref v (1+ i)) "["))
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
                (return (values (sh-c-init-at (coerce (if expand (sh-c-expand c toks) toks) 'simple-vector)
                                               0)))))))))))

(defun sh-c-value (c elt)
  "the integer value of an initializer element (each distinct element is evaluated once)"
  (when (eq (first elt) :list) (die "a list where a value is expected"))
  (multiple-value-bind (v found) (gethash elt (sh-c-cache c))
    (if found v (setf (gethash elt (sh-c-cache c)) (sh-c-eval c elt)))))

(defun sh-c-string (elt)
  "the string of an initializer element (adjacent strings joined), NIL for 0"
  (cond ((and elt (every (lambda (tk) (and (consp tk) (eq (car tk) :str))) elt))
         (format nil "~{~A~}" (mapcar #'cdr elt)))
        ((equal elt '((:int . 0))) nil)
        (t (die "not a string: ~S" elt))))

(defun sh-c-name (elt)
  "the identifier of an initializer element, or 0"
  (cond ((and (= (length elt) 1) (sh-c-id-p (first elt))) (cdr (first elt)))
        ((equal elt '((:int . 0))) 0)
        (t (die "not a name: ~S" elt))))

;;; ---- the table

(defparameter *sh-archs* '("sh1" "sh2" "sh2e" "sh-dsp" "sh2a" "sh2a-nofpu" "sh3-nommu" "sh3" "sh3e" "sh3-dsp" "sh4"
                           "sh4-nofpu" "sh4-nommu-nofpu" "sh4a" "sh4a-nofpu" "sh4al-dsp"))

(defun sh-nibble-field (k)
  "the field text and width in nibbles of a nibble kind; NIL when it is not one of a 16-bit CPU instruction"
  (cond ((string= k "REG_N") (values "n:4" 1))
        ((string= k "REG_M") (values "m:4" 1))
        ((string= k "REG_N_D") (values "dn:3 0" 1))
        ((string= k "REG_NM") (values "vn:2 vm:2" 1))
        ((string= k "REG_N_B01") (values "vn:2 01" 1))
        ((string= k "REG_B") (values "1 b:3" 1))
        ((member k '("IMM0_4" "IMM0_4BY2" "IMM0_4BY4" "IMM1_4" "IMM1_4BY2" "IMM1_4BY4") :test #'string=) (values "d:4" 1))
        ((member k '("IMM0_8S" "IMM0_8U" "IMM1_8") :test #'string=) (values "i:8" 2))
        ((member k '("IMM0_8BY2" "IMM0_8BY4" "IMM1_8BY2" "IMM1_8BY4" "PCRELIMM_8BY2" "PCRELIMM_8BY4" "BRANCH_8")
                 :test #'string=)
         (values "d:8" 2))
        ((string= k "BRANCH_12") (values "d:12" 3))
        (t nil)))

(defparameter *sh-arg-tags*
  '(("A_IMM" "i" "#imm") ("A_REG_N" "n" "Rn") ("A_REG_M" "m" "Rm") ("A_R0" "r0" "R0") ("A_BDISP12" "d" "label")
    ("A_BDISP8" "d" "label") ("A_IND_N" "atn" "@Rn") ("A_IND_M" "atm" "@Rm") ("A_INC_N" "pin" "@Rn+")
    ("A_INC_M" "pim" "@Rm+") ("A_DEC_N" "pdn" "@-Rn") ("A_DEC_M" "pdm" "@-Rm") ("A_DISP_REG_N" "dispn" "@(disp,Rn)")
    ("A_DISP_REG_M" "dispm" "@(disp,Rm)") ("A_IND_R0_REG_N" "r0n" "@(R0,Rn)") ("A_IND_R0_REG_M" "r0m" "@(R0,Rm)")
    ("A_DISP_GBR" "dispgbr" "@(disp,GBR)") ("A_R0_GBR" "r0gbr" "@(R0,GBR)") ("A_DISP_PC" "disppc" "@(disp,PC)")
    ("A_REG_B" "bank" "Rb_BANK") ("A_SR" "sr" "SR") ("A_GBR" "gbr" "GBR") ("A_VBR" "vbr" "VBR") ("A_SSR" "ssr" "SSR")
    ("A_SPC" "spc" "SPC") ("A_SGR" "sgr" "SGR") ("A_DBR" "dbr" "DBR") ("A_MACH" "mach" "MACH") ("A_MACL" "macl" "MACL")
    ("A_PR" "pr" "PR") ("F_REG_N" "frn" "FRn") ("F_REG_M" "frm" "FRm") ("D_REG_N" "drn" "DRn") ("D_REG_M" "drm" "DRm")
    ("DX_REG_N" "xdn" "XDn") ("DX_REG_M" "xdm" "XDm") ("V_REG_N" "fvn" "FVn") ("V_REG_M" "fvm" "FVm")
    ("XMTRX_M4" "xmtrx" "XMTRX") ("F_FR0" "fr0" "FR0") ("FPUL_N" "fpul" "FPUL") ("FPUL_M" "fpul" "FPUL")
    ("FPSCR_N" "fpscr" "FPSCR") ("FPSCR_M" "fpscr" "FPSCR")))

;; an entry: (name args nibbles arch) from the table; built: match mask enc tags syntax
(defstruct (sh-entry (:constructor make-sh-entry (index name args nibbles arch)))
  index name args nibbles arch (match 0) (mask 0) (enc "") (tags "") (syntax ""))

(defun sh-build (c e op32)
  "fill E's encoding and text: T when E is a 16-bit instruction this generator reads"
  (unless (zerop (logand (sh-entry-arch e) op32))
    (return-from sh-build nil))
  (let ((pos 16) (match 0) (mask 0) (enc nil) (hexf (gethash "HEX_F" (sh-c-enums c))))
    (loop for k from 0 below 9 while (> pos 0)
          do (let* ((tn (or (nth k (sh-entry-nibbles e)) 0))
                    (tv (if (eql tn 0) 0 (gethash tn (sh-c-enums c)))))
               (if (<= tv hexf)
                   (progn (decf pos 4)
                          (setq match (logior match (ash tv pos)) mask (logior mask (ash #xF pos)))
                          (push (format nil "~4,'0B" tv) enc))
                   (multiple-value-bind (f nibs) (sh-nibble-field tn)
                     (unless f (return-from sh-build nil))
                     (decf pos (* 4 nibs))
                     (cond ((string= tn "REG_N_D") (setq mask (logior mask (ash 1 pos))))
                           ((string= tn "REG_N_B01") (setq mask (logior mask (ash 3 pos)) match (logior match (ash 1 pos))))
                           ((string= tn "REG_B") (setq mask (logior mask (ash 8 pos)) match (logior match (ash 8 pos)))))
                     (push f enc)))))
    (unless (zerop pos) (die "~A: ~D bits" (sh-entry-name e) (- 16 pos)))
    (let ((tags nil) (syntax (sh-entry-name e)) (a 0))
      (loop for arg in (sh-entry-args e) while (and (< a 4) (not (eql arg 0)) (string/= arg "A_END"))
            do (let ((x (assoc arg *sh-arg-tags* :test #'string=)))
                 (unless x (return-from sh-build nil))
                 (push (second x) tags)
                 (setq syntax (format nil "~A~A~A" syntax (if (zerop a) " " ",") (third x)))
                 (incf a)))
      (setf (sh-entry-match e) match (sh-entry-mask e) mask
            (sh-entry-enc e) (format nil "~{~A~^ ~}" (reverse enc))
            (sh-entry-tags e) (format nil "~{~A~^.~}" (reverse tags))
            (sh-entry-syntax e) syntax)
      t)))

(defun sh-lisp-string (s)
  (with-output-to-string (o)
    (write-char #\" o)
    (loop for c across s do (when (find c "\"\\") (write-char #\\ o)) (write-char c o))
    (write-char #\" o)))

(defun sh ()
  (let* ((c (sh-c-read (need-setting "in")))
         (version (need-setting "version"))
         (targets (mapcar (lambda (tg)
                            (let ((colon (position #\: tg)))
                              (unless (and colon (plusp colon)) (die "bad target ~A (NAME:ARCH)" tg))
                              (let ((arch (subseq tg (1+ colon))))
                                (unless (member arch *sh-archs* :test #'string=) (die "unknown arch ~A" arch))
                                (cons (subseq tg 0 colon)
                                      (sh-c-eval c (list (cons :id (format nil "arch_~A" (substitute #\_ #\- arch)))))))))
                          (split (need-setting "targets") "/")))
         (op32 (sh-c-eval c (list (cons :id "arch_op32"))))
         (valid (make-hash-table :test #'equal))
         (table (loop for elt in (sh-c-array c "sh_table") for i from 0
                      for f = (rest elt)
                      while (sh-c-string (first f))
                      collect (make-sh-entry i (sh-c-string (first f))
                                             (mapcar #'sh-c-name (rest (second f)))
                                             (mapcar #'sh-c-name (rest (third f)))
                                             (ldb (byte 32 0) (sh-c-value c (fourth f))))))
         (entries nil))
    (when (null targets) (die "no target"))
    (labels ((in-target (e tg)
               (let ((key (cons (sh-entry-arch e) (cdr tg))))
                 (multiple-value-bind (v found) (gethash key valid)
                   (if found v
                       (setf (gethash key valid)
                             (/= 0 (sh-c-eval c (list (cons :id "SH_MERGE_ARCH_SET_VALID") "("
                                                      (cons :int (car key)) "," (cons :int (cdr key)) ")"))))))))
             (same-key (a b) (and (= (sh-entry-match a) (sh-entry-match b)) (= (sh-entry-mask a) (sh-entry-mask b)))))
      (dolist (e table)
        (when (and (sh-build c e op32) (some (lambda (tg) (in-target e tg)) targets))
          (push e entries)))
      (setq entries (coerce (nreverse entries) 'simple-vector))
      ;; an entry of a target that the generator cannot read is an error
      (dolist (e table)
        (when (zerop (logand (sh-entry-arch e) op32))
          (dolist (tg targets)
            (when (and (in-target e tg) (not (sh-build c e op32)))
              (die "~A (table entry ~D) in target ~A: an operand sh.lisp does not read"
                   (sh-entry-name e) (sh-entry-index e) (car tg))))))
      (let* ((ne (length entries)) (nt (length targets))
             (chosen (let ((v (make-array nt))) (dotimes (k nt v) (setf (aref v k) (make-array ne :initial-element nil)))))
             (done (make-array ne :initial-element nil))
             (names nil))
        ;; each target's entry for each key: the first in table order
        (loop for tg in targets for ti from 0
              do (dotimes (i ne)
                   (when (and (in-target (aref entries i) tg)
                              (loop for j from 0 below i
                                    never (and (same-key (aref entries j) (aref entries i))
                                               (in-target (aref entries j) tg))))
                     (setf (aref (aref chosen ti) i) t))))
        (emit-line ";;;; opcodes.lisp - SuperH instruction encodings (generated, do not edit).")
        (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
        (emit-line ";;;;")
        (emit ";;;; GENERATED by tools/isagen (sh.lisp) from GNU binutils ~A, opcodes/sh-opc.h~%" version)
        (emit ";;;; (GPL-3.0-or-later) [BINUTILS], for the targets~{ ~A~}.~%" (mapcar #'car targets))
        (emit-line ";;;; Do not edit: build with -DXSPE_REGEN=ON and run the target sh-regen")
        (emit-line ";;;; (src/isa/sh/README.md). Each line: the instruction word MSB first")
        (emit-line ";;;; (tools/isagen/sh.lisp gives the field names), the models that have the")
        (emit-line ";;;; encoding, binutils' syntax, and the other spellings of the same word.")
        (emit-line)
        (emit-line "(in-package :isa.sh)")
        (emit-line)
        (dotimes (i ne)
          (unless (aref done i)
            (let ((ei (aref entries i)) (seen nil))
              (loop for j from i below ne do (when (same-key (aref entries j) ei) (setf (aref done j) t)))
              (flet ((first-of (ti)
                       (loop for j from i below ne
                             when (and (aref (aref chosen ti) j) (same-key (aref entries j) ei)) return j)))
                ;; the distinct first entries of this key, in target order
                (dotimes (ti nt)
                  (let ((cj (first-of ti)))
                    (when (and cj (not (member cj seen))) (setq seen (append seen (list cj))))))
                (dolist (sj seen)
                  (let* ((e (aref entries sj))
                         (base (format nil "~A~A~A" (substitute #\- #\/ (sh-entry-name e))
                                       (if (plusp (length (sh-entry-tags e))) "." "") (sh-entry-tags e)))
                         (name (loop for dup from 1
                                     for cand = (if (= dup 1) base (format nil "~A-~D" base dup))
                                     unless (find-if (lambda (x) (and (string= (car x) cand) (/= (cdr x) sj))) names)
                                       return cand))
                         (also nil))
                    (setq names (append names (list (cons name sj))))
                    (emit "(defshenc ~A \"~A\" :in (~{:~A~^ ~})~%  :syntax ~A" name (sh-entry-enc e)
                          (loop for tg in targets for ti from 0 when (eql (first-of ti) sj) collect (car tg))
                          (sh-lisp-string (sh-entry-syntax e)))
                    ;; the other spellings of the key in these targets
                    (dotimes (j ne)
                      (let ((x (aref entries j)))
                        (when (and (/= j sj) (same-key x e)
                                   (loop for tg in targets for ti from 0
                                         thereis (and (eql (first-of ti) sj) (in-target x tg))))
                          (emit (if also " " "~%  :also ("))
                          (emit "~A" (sh-lisp-string (sh-entry-syntax x)))
                          (setq also t))))
                    (emit-line (if also "))" ")"))))))))))))

(sh)
