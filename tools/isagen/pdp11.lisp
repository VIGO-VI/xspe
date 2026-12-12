;;;; pdp11.lisp - the PDP-11 opcode table of GNU binutils as src/isa/pdp11/gen/opcodes.lisp (was tools/pdp11gen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: in (binutils' opcodes/pdp11-opc.c, GPL-3.0-or-later), version (the binutils version), targets
;;;; (NAME:EXT,EXT.../NAME:EXT... : the models of src/isa/pdp11/model, each with binutils' extension names, apart
;;;; by '/'). It reads the tables pdp11_opcodes[] and pdp11_aliases[] (the entries' type and extension by their
;;;; names, PDP11_OPCODE_* and PDP11_*, of include/opcode/pdp11.h) and writes one
;;;;
;;;;   (defpdp11enc mov "0001 ss:6 dd:6" :in (:lsi11 ...) :ext :basic
;;;;     :syntax "mov src,dst")
;;;;
;;;; per instruction of the targets. The encoding is the 16-bit instruction word MSB first, in the notation of
;;;; definsn (src/core/isa.lisp): runs of 0/1 for the bits of the entry's mask, name:width for an operand field.
;;;; The fields, from binutils' operand types (PDP11_OPCODE_*), each at the bits the type leaves free in the
;;;; mask, low to high as the disassembler opcodes/pdp11-dis.c reads them:
;;;;
;;;;   dd:6         OP, and the destination of OP_OP, REG_OP, AC_OP: a general operand, the mode in bits 5-3
;;;;                and the register in 2-0
;;;;   ss:6         the source of OP_OP (bits 11-6), REG_OP_REV and OP_AC (bits 5-0)
;;;;   fdd:6 fss:6  a floating-point operand: FOP, AC_FOP; FOP_AC (mode 0 is an accumulator, not a general
;;;;                register)
;;;;   r:3          REG (bits 2-0); the register of REG_OP, REG_OP_REV and REG_DISPL (bits 8-6)
;;;;   ac:2         an FPP accumulator AC0-AC3 (bits 7-6)
;;;;   off:8 off:6  DISPL's signed word offset, REG_DISPL's (SOB) unsigned one
;;;;   n:8 n:6 n:3  IMM8 (EMT, TRAP), IMM6 (MARK, XFC), IMM3 (SPL)
;;;;
;;;; The name of an instruction is binutils' mnemonic ('_' written '-': binutils' cl_3 is cl-3, a CLx of several
;;;; flags). An alias of pdp11_aliases[] with the same word (bhis for bcc, trap for sys, the double-precision
;;;; spellings of the FPP) is listed in :also. An entry is in a target when its extension is one of the
;;;; target's. The table's PDP11_NONE entries (the reserved words 000210-000227 and the catch-all) are left out:
;;;; a word outside every instruction is the semantics' reserved instruction.
;;;;
;;;; The output depends only on the table, so a rerun gives identical bytes.

(in-package :isagen)

;;; ---- a C initializer: tokens, and braces as nested lists

(defun pdp11-strip-comments (text)
  "TEXT with each C comment a space"
  (with-output-to-string (o)
    (let ((i 0) (n (length text)))
      (loop while (< i n)
            do (let ((c (char text i)))
                 (cond ((and (char= c #\/) (< (1+ i) n) (char= (char text (1+ i)) #\*))
                        (let ((e (search "*/" text :start2 (+ i 2))))
                          (unless e (die "an open comment"))
                          (write-char #\Space o)
                          (setq i (+ e 2))))
                       ((and (char= c #\/) (< (1+ i) n) (char= (char text (1+ i)) #\/))
                        (setq i (or (position #\Newline text :start i) n)))
                       ((char= c #\")
                        (let ((j (1+ i)))
                          (loop while (and (< j n) (char/= (char text j) #\"))
                                do (when (char= (char text j) #\\) (incf j)) (incf j))
                          (write-string (subseq text i (min n (1+ j))) o)
                          (setq i (1+ j))))
                       (t (write-char c o) (incf i))))))))

(defun pdp11-ident-char-p (c) (or (alphanumericp c) (char= c #\_)))

(defun pdp11-token (s)
  "the next token at the cursor: (:str . text), (:int . value), (:id . name), or a character; NIL at the end"
  (scan-skip-space s)
  (let ((c (scan-peek s)) (text (scan-text s)))
    (cond ((null c) nil)
          ((char= c #\")
           (let ((out (make-string-output-stream)))
             (incf (scan-pos s))
             (loop (let ((d (scan-peek s)))
                     (unless d (die "an open string"))
                     (incf (scan-pos s))
                     (cond ((char= d #\") (return))
                           ((char= d #\\) (write-char (scan-peek s) out) (incf (scan-pos s)))
                           (t (write-char d out)))))
             (cons :str (get-output-stream-string out))))
          ((digit-char-p c)
           (let ((v (scan-c-integer s "a number")))
             (loop while (and (scan-peek s) (find (scan-peek s) "uUlL")) do (incf (scan-pos s)))
             (cons :int v)))
          ((pdp11-ident-char-p c)
           (let ((start (scan-pos s)))
             (loop while (and (scan-peek s) (pdp11-ident-char-p (scan-peek s))) do (incf (scan-pos s)))
             (cons :id (subseq text start (scan-pos s)))))
          (t (incf (scan-pos s)) c))))

(defun pdp11-init (s)
  "the braced initializer at the cursor: a list of elements, each a nested list or a list of tokens"
  (let ((tok (pdp11-token s)))
    (unless (eql tok #\{) (die "'{' expected at \"~A\"" (scan-near s))))
  (let ((out nil) (cur nil))
    (loop
      (let ((save (scan-pos s)) (tok (pdp11-token s)))
        (cond ((null tok) (die "an open initializer"))
              ((eql tok #\}) (when cur (push (nreverse cur) out)) (return (nreverse out)))
              ((eql tok #\,) (when cur (push (nreverse cur) out)) (setq cur nil))
              ((eql tok #\{) (setf (scan-pos s) save) (setq cur (pdp11-init s)) (push cur out) (setq cur nil)
               ;; a nested list is one whole element: the comma after it is eaten above
               (let ((save2 (scan-pos s)) (next (pdp11-token s)))
                 (unless (eql next #\,) (setf (scan-pos s) save2))))
              (t (push tok cur)))))))

(defun pdp11-array (text name)
  "the initializer of the array NAME[] in TEXT"
  (let ((s (make-scan text)))
    (scan-find s (format nil "~A[] =" name) (format nil "the table ~A[]" name))
    (pdp11-init s)))

;;; ---- the table

(defparameter *pdp11-exts* '("none" "basic" "csm" "cis" "eis" "fis" "fpp" "leis" "mfpt" "mproc" "mxps" "spl" "ucode"))

(defun pdp11-entry (e)
  "an element of the table as (name pattern mask type ext): TYPE and EXT their names, less the prefixes"
  (flet ((one (x what)
           (unless (and (consp x) (= (length x) 1) (consp (first x))) (die "~A: not one token" what))
           (cdr (first x))))
    (unless (= (length e) 5) (die "an entry of ~D fields" (length e)))
    (let ((type (one (fourth e) "a type")) (ext (one (fifth e) "an extension")))
      (unless (prefixp "PDP11_OPCODE_" type) (die "a type ~A" type))
      (unless (prefixp "PDP11_" ext) (die "an extension ~A" ext))
      (let ((x (string-downcase (subseq ext 6))))
        (unless (member x *pdp11-exts* :test #'string=) (die "an extension ~A" ext))
        (list (one (first e) "a name") (one (second e) "a pattern") (one (third e) "a mask")
              (subseq type 13) x)))))

(defun pdp11-type-fields (type)
  "the fields of an operand type, MSB first, and the assembler's operand text; NIL for a type not read"
  (let ((x (assoc type '(("NO_OPS" "" "") ("REG" "r:3" "r") ("OP" "dd:6" "dst") ("REG_OP" "r:3 dd:6" "r,dst")
                         ("REG_OP_REV" "r:3 ss:6" "src,r") ("AC_FOP" "ac:2 fdd:6" "ac,fdst")
                         ("OP_OP" "ss:6 dd:6" "src,dst") ("DISPL" "off:8" "label") ("REG_DISPL" "r:3 off:6" "r,label")
                         ("IMM8" "n:8" "#n") ("IMM6" "n:6" "#n") ("IMM3" "n:3" "#n") ("FOP_AC" "ac:2 fss:6" "fsrc,ac")
                         ("FOP" "fdd:6" "fdst") ("AC_OP" "ac:2 dd:6" "ac,dst") ("OP_AC" "ac:2 ss:6" "src,ac"))
                  :test #'string=)))
    (values (second x) (third x))))

(defun pdp11-field-bits (fields)
  (let ((bits 0))
    (dolist (f (split fields " ") bits)
      (incf bits (parse-integer f :start (1+ (position #\: f)))))))

(defun pdp11-encoding (op)
  "the encoding of OP and its syntax"
  (destructuring-bind (name opcode mask type ext) op
    (declare (ignore ext))
    (multiple-value-bind (fields syntax) (pdp11-type-fields type)
      (unless fields (die "~A: operand type ~A" name type))
      (let* ((nf (pdp11-field-bits fields))
             (free (or (loop for b from 0 below 16 when (logbitp b mask) return b) 16)))
        (unless (and (= free nf) (= mask (logand #xFFFF (lognot (1- (ash 1 free))))) (zerop (logandc2 opcode mask)))
          (die "~A: mask ~4,'0x does not leave its ~D field bits free" name mask nf))
        (values (with-output-to-string (o)
                  (loop for b from 15 downto free
                        do (write-char (if (logbitp b opcode) #\1 #\0) o)
                           (when (and (zerop (mod b 4)) (> b free)) (write-char #\Space o)))
                  (when (plusp nf) (format o " ~A" fields)))
                syntax)))))

(defun pdp11-lisp-string (s)
  (with-output-to-string (o)
    (write-char #\" o)
    (loop for c across s do (when (find c "\"\\") (write-char #\\ o)) (write-char c o))
    (write-char #\" o)))

(defun pdp11-targets (spec)
  "the targets: ((name ext...) ...)"
  (mapcar (lambda (tg)
            (let ((colon (position #\: tg)))
              (unless (and colon (plusp colon)) (die "bad target ~A (NAME:EXT,...)" tg))
              (cons (subseq tg 0 colon)
                    (mapcar (lambda (e)
                              (unless (member e (rest *pdp11-exts*) :test #'string=)
                                (die "unknown extension ~A in ~A" e tg))
                              e)
                            (split (subseq tg (1+ colon)) ",")))))
          (split spec "/")))

(defun pdp11 ()
  (let* ((text (pdp11-strip-comments (file-string (need-setting "in"))))
         (version (need-setting "version"))
         (targets (pdp11-targets (need-setting "targets")))
         (ops (mapcar #'pdp11-entry (pdp11-array text "pdp11_opcodes")))
         (aliases (mapcar #'pdp11-entry (pdp11-array text "pdp11_aliases"))))
    (when (null targets) (die "no target"))
    ;; two entries with one word are an error: the table has one per key
    (loop for (a . rest) on (remove "none" ops :key #'fifth :test #'string=)
          do (dolist (b rest)
               (when (and (= (second a) (second b)) (= (third a) (third b)))
                 (die "~A and ~A: one word" (first b) (first a)))))
    (emit-line ";;;; opcodes.lisp - PDP-11 instruction encodings (generated, do not edit).")
    (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
    (emit-line ";;;;")
    (emit ";;;; GENERATED by tools/isagen (pdp11.lisp) from GNU binutils ~A, opcodes/pdp11-opc.c~%" version)
    (emit ";;;; (GPL-3.0-or-later) [BINUTILS], for the targets~{ ~A~}.~%" (mapcar #'first targets))
    (emit-line ";;;; Do not edit: build with -DXSPE_REGEN=ON and run the target pdp11-regen")
    (emit-line ";;;; (src/isa/pdp11/README.md). Each line: the instruction word MSB first")
    (emit-line ";;;; (tools/isagen/pdp11.lisp gives the field names), the models that have")
    (emit-line ";;;; the encoding, binutils' extension, its syntax and its aliases.")
    (emit-line)
    (emit-line "(in-package :isa.pdp11)")
    (emit-line)
    (dolist (op ops)
      (let* ((ext (fifth op))
             (in (and (string/= ext "none")
                      (loop for tg in targets when (member ext (rest tg) :test #'string=) collect (first tg)))))
        (when in
          (multiple-value-bind (enc syntax) (pdp11-encoding op)
            (emit "(defpdp11enc ~A \"~A\" :in (~{:~A~^ ~}) :ext :~A~%  :syntax ~A"
                  (substitute #\- #\_ (first op)) enc in ext
                  (pdp11-lisp-string (if (plusp (length syntax)) (format nil "~A ~A" (first op) syntax) (first op))))
            (let ((also (loop for a in aliases
                              when (and (= (second a) (second op)) (= (third a) (third op))) collect a)))
              (when also
                (emit " :also (~{~A~^ ~})" (mapcar (lambda (a) (pdp11-lisp-string (first a))) also)))
              (emit-line ")"))))))))

(pdp11)
