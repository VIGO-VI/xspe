;;;; agx.lisp - the AGX description's tables as src/isa/agx/gen/{isa,cmds}.lisp, from Mesa's Asahi driver (was tools/agxgen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: mesa (a checkout of the Mesa fork that docs/refs.md names, [MESAAGX]), commit (its commit, named
;;;; in the output's headers), part (isa or cmds). It reads
;;;;
;;;;   src/asahi/isa/AGX2.xml        the shader ISA: its operand encodings, enumerations and instructions (the
;;;;                                 file Mesa's own isa.py, gen-disasm.py and the compiler's packer read)
;;;;   src/asahi/genxml/cmdbuf.xml   the command structures: the control streams' words (CDM, VDM, PPP), the
;;;;                                 USC words of a pipeline, textures, samplers, the ZLS control
;;;;
;;;; and writes
;;;;
;;;;   part isa:  isa.lisp, DEFAGX-ENUM, DEFAGX-ENCODING and DEFAGX-INSN forms (src/isa/agx/defagx.lisp)
;;;;   part cmds: cmds.lisp, DEFAGX-CENUM and DEFAGX-STRUCT forms (src/isa/agx/defcmd.lisp)
;;;;
;;;; The rules are isa.py's ([MESAAGX] src/asahi/isa/isa.py), made again here:
;;;; - a bit list "a:b c -d:-e" is a field's bits from its low end up; a negative bit of a <define>d operand
;;;;   counts from the end of the instruction's longest form (isa.py's specialize: the bit modulo the length in
;;;;   bits);
;;;; - an instruction of two lengths has the length modifier, the <define> "length" (bit 15), unless it names its
;;;;   own; an <ins> of a <group> takes the group's parts, its attributes replacing a name in an <exact> text
;;;;   (isa.py's substitutions);
;;;; - an <encoding> with <case>s is each case joined with the encoding's own parts (the encoding's modifiers
;;;;   first, its properties over the case's).
;;;; A fixed bit may be a part's too: it pins that bit of the part (ldimm16's and ldimm32's bit 8 is their
;;;; destination's size bit). Two parts may share a bit: both read it (icsel's bit 8 is the size bit of its
;;;; destination and of both its selected sources); the form's :shared lists such bits, and an encoder must give
;;;; them one value. Checks: a bit past the longest form, an <exact> text of the wrong length, a length bit past
;;;; the shortest form (the decoder reads it first, then the word as long as the form it gives: a fixed bit past
;;;; the short form, funop's opcode bits 32 and 33, is 0 there), an unknown element or attribute (stops with the
;;;; file, the line and the name).

(in-package :isagen)

;;; ---- a small XML reader: elements, attributes, text and the five predefined entities. Comments, processing
;;; instructions and the document type are skipped.

(defstruct agxx tag text attrs kids)       ; TAG NIL for a text node; ATTRS ((name . value) ...)

(defun agx-xml-decode (text start end)
  (let ((amp (position #\& text :start start :end end)))
    (if (null amp)
        (subseq text start end)
        (with-output-to-string (o)
          (let ((i start))
            (loop while (< i end)
                  do (let ((c (char text i)))
                       (if (char/= c #\&)
                           (progn (write-char c o) (incf i))
                           (let ((e (find-if (lambda (e) (let ((m (length (car e))))
                                                           (and (<= (+ i m) end)
                                                                (string= (car e) text :start2 i :end2 (+ i m)))))
                                             '(("&lt;" . #\<) ("&gt;" . #\>) ("&amp;" . #\&) ("&quot;" . #\")
                                               ("&apos;" . #\')))))
                             (unless e (die "agx: an unknown entity"))
                             (write-char (cdr e) o)
                             (incf i (length (car e))))))))))))

(defun agx-xml-at (s str)
  (let ((text (scan-text s)) (p (scan-pos s)))
    (and (<= (+ p (length str)) (length text)) (string= str text :start2 p :end2 (+ p (length str))))))

(defun agx-xml-skip-past (s str)
  (let ((at (search str (scan-text s) :start2 (scan-pos s))))
    (unless at (die "agx: an unterminated construct"))
    (setf (scan-pos s) (+ at (length str)))))

(defun agx-xml-name (s)
  (let* ((text (scan-text s)) (start (scan-pos s))
         (end (or (position-if-not (lambda (c) (or (and (< (char-code c) 128) (alphanumericp c)) (find c "_-:.")))
                                   text :start start)
                  (length text))))
    (when (= end start) (die "agx: a name expected at ~A" (scan-near s)))
    (setf (scan-pos s) end)
    (subseq text start end)))

(defun agx-xml-elem (s)
  "at the '<' of a start tag: the element and all that it holds"
  (let ((text (scan-text s)) (x (make-agxx)) (attrs nil) (kids nil))
    (incf (scan-pos s))
    (setf (agxx-tag x) (agx-xml-name s))
    (loop
      (scan-skip-space s)
      (when (agx-xml-at s "/>")
        (incf (scan-pos s) 2)
        (setf (agxx-attrs x) (nreverse attrs))
        (return-from agx-xml-elem x))
      (when (agx-xml-at s ">")
        (incf (scan-pos s))
        (return))
      (let ((n (agx-xml-name s)))
        (scan-skip-space s)
        (unless (agx-xml-at s "=") (die "agx: = expected"))
        (incf (scan-pos s))
        (scan-skip-space s)
        (let ((q (scan-peek s)))
          (unless (member q '(#\" #\')) (die "agx: a quote expected"))
          (let* ((start (1+ (scan-pos s)))
                 (end (or (position q text :start start) (length text))))
            (push (cons n (agx-xml-decode text start end)) attrs)
            (setf (scan-pos s) (min (length text) (1+ end)))))))
    (setf (agxx-attrs x) (nreverse attrs))
    (loop
      (when (>= (scan-pos s) (length text)) (die "agx: an unterminated element"))
      (cond ((agx-xml-at s "<!--") (agx-xml-skip-past s "-->"))
            ((agx-xml-at s "</")
             (incf (scan-pos s) 2)
             (agx-xml-name s)
             (scan-skip-space s)
             (incf (scan-pos s))
             (setf (agxx-kids x) (nreverse kids))
             (return x))
            ((agx-xml-at s "<") (push (agx-xml-elem s) kids))
            (t (let* ((start (scan-pos s))
                      (end (or (position #\< text :start start) (length text))))
                 (setf (scan-pos s) end)
                 (push (make-agxx :text (agx-xml-decode text start end)) kids)))))))

(defun agx-xml-parse (text)
  (let ((s (make-scan text)))
    (loop
      (scan-skip-space s)
      (cond ((agx-xml-at s "<?") (agx-xml-skip-past s "?>"))
            ((agx-xml-at s "<!--") (agx-xml-skip-past s "-->"))
            ((agx-xml-at s "<!") (agx-xml-skip-past s ">"))
            ((agx-xml-at s "<") (return (agx-xml-elem s)))
            (t (die "agx: an element expected"))))))

(defun agx-attr (x name) (cdr (assoc name (agxx-attrs x) :test #'string=)))
(defun agx-is (x tag) (and x (agxx-tag x) (string= (agxx-tag x) tag)))
(defun agx-child (x tag) (and x (find-if (lambda (k) (agx-is k tag)) (agxx-kids x))))

(defun agx-elems (x) (remove-if-not #'agxx-tag (agxx-kids x)))

(defun agx-strtol (s &optional (radix 10))
  "S as strtol reads its start (RADIX 0: C's prefixes): the value and the index after it, NIL when no digits"
  (let ((p 0) (n (length s)) (neg nil))
    (loop while (and (< p n) (find (char s p) '(#\Space #\Tab #\Newline))) do (incf p))
    (when (and (< p n) (find (char s p) "+-")) (setq neg (char= (char s p) #\-)) (incf p))
    (when (and (member radix '(0 16)) (< (+ p 2) n) (char= (char s p) #\0) (char-equal (char s (1+ p)) #\x)
               (digit-char-p (char s (+ p 2)) 16))
      (setq radix 16 p (+ p 2)))
    (when (zerop radix) (setq radix (if (and (< p n) (char= (char s p) #\0)) 8 10)))
    (let ((start p))
      (loop while (and (< p n) (digit-char-p (char s p) radix)) do (incf p))
      (if (= p start)
          (values nil 0)
          (let ((v (parse-integer s :start start :end p :radix radix)))
            (values (if neg (- v) v) p))))))

(defun agx-lstr (s)
  "S as a Lisp string"
  (with-output-to-string (o)
    (write-char #\" o)
    (loop for c across s do (when (find c "\"\\") (write-char #\\ o)) (write-char c o))
    (write-char #\" o)))

(defun agx-hex (v) (format nil "#x~X" v))

;;; ---- bit lists: ((lo hi) ...)

(defun agx-parse-bits (spec)
  (let ((p 0) (n (length spec)) (out nil))
    (loop
      (loop while (and (< p n) (char= (char spec p) #\Space)) do (incf p))
      (when (>= p n) (return))
      (when (= (length out) 8) (die "more than 8 ranges in \"~A\"" spec))
      (multiple-value-bind (lo e) (agx-strtol (subseq spec p))
        (unless lo (die "bad bit list \"~A\"" spec))
        (incf p e)
        (let ((hi lo))
          (when (and (< p n) (char= (char spec p) #\:))
            (incf p)
            (multiple-value-bind (h e2) (agx-strtol (subseq spec p))
              (unless h (die "bad bit list \"~A\"" spec))
              (setq hi h)
              (incf p e2)))
          (when (> lo hi) (die "range ~D:~D runs down in \"~A\"" lo hi spec))
          (push (list lo hi) out))))
    (unless out (die "empty bit list"))
    (nreverse out)))

(defun agx-specialize (bits length)
  "isa.py's specialize: each bit modulo LENGTH bits (Python's modulo: a negative bit from the end)"
  (mapcar (lambda (r) (list (mod (first r) length) (mod (second r) length))) bits))

(defun agx-negative-p (bits) (some (lambda (r) (or (minusp (first r)) (minusp (second r)))) bits))

(defun agx-mask (bits)
  (let ((m 0))
    (dolist (r bits m)
      (loop for k from (first r) to (second r)
            do (unless (< -1 k 128) (die "bit ~D outside 0..127" k))
               (when (logbitp k m) (die "bit ~D twice in one list" k))
               (setq m (logior m (ash 1 k)))))))

(defun agx-bits-string (bits)
  (format nil "(~{~A~^ ~})" (mapcar (lambda (r) (format nil "(~D ~D)" (first r) (second r))) bits)))

(defun agx-check-attrs (x file known)
  (dolist (a (agxx-attrs x))
    (unless (member (car a) known :test #'string=)
      (die "~A: <~A> has an attribute ~A the generator does not know" file (agxx-tag x) (car a)))))

(defun agx-text-of (x)
  "the first text node of X, or \"\""
  (let ((k (find-if-not #'agxx-tag (agxx-kids x)))) (if k (agxx-text k) "")))

(defun agx-trimmed (s) (string-trim '(#\Space #\Newline #\Tab #\Return) s))

;;; ---- AGX2.xml
;;; a part: (role name kind shift bits x): role #\d a destination, #\s a source, #\m a modifier, #\i an immediate

(defparameter *agx-isa-file* "src/asahi/isa/AGX2.xml")
(defparameter *agx-exact-attrs* '("bit"))
(defparameter *agx-mod-attrs* '("name" "bit" "kind" "display" "label"))
(defparameter *agx-imm-attrs* '("name" "bit" "kind" "shift" "label"))
(defparameter *agx-operand-attrs* '("kind" "bit" "label" "name"))

(defvar *agx-defs*)
(defvar *agx-counts*)                   ; (nencodings ncases ninsns ngroups nshared)

(defun agx-deposit (mask text)
  "the value of an <exact>'s bit string TEXT (its first character the field's highest bit, as isa.py's
   parse_bitstring reverses it) deposited at MASK's bits from the lowest up"
  (let ((n (logcount mask)) (v 0) (i 0))
    (unless (= (length text) n) (die "~A: <exact> \"~A\" of ~D bits on ~D bits" *agx-isa-file* text (length text) n))
    (dotimes (k 128 v)
      (when (logbitp k mask)
        (let ((c (char text (- n 1 i))))
          (unless (find c "01") (die "~A: <exact> \"~A\" is not a bit string" *agx-isa-file* text))
          (when (char= c #\1) (setq v (logior v (ash 1 k))))
          (incf i))))))

(defun agx-attr-or (x name default) (or (agx-attr x name) default))

(defun agx-imm-part (k)
  (list #\i (agx-attr k "name") (agx-attr-or k "kind" "int")
        (if (agx-attr k "shift") (or (agx-strtol (agx-attr k "shift")) 0) 0)
        (agx-parse-bits (agx-attr k "bit")) k))

(defun agx-mod-part (k)
  (list #\m (agx-attr k "name") (agx-attr-or k "kind" "int") 0 (agx-parse-bits (agx-attr k "bit")) k))

(defun agx-write-enum (e)
  (agx-check-attrs e *agx-isa-file* '("kind" "name"))
  (emit "(defagx-enum ~A ~A~%  (" (agx-lstr (agx-attr e "kind")) (agx-lstr (agx-attr e "name")))
  (let ((first t))
    (dolist (v (agx-elems e))
      (unless (agx-is v "value") (die "~A: <~A> in an <enum>" *agx-isa-file* (agxx-tag v)))
      (agx-check-attrs v *agx-isa-file* '("value" "default" "label" "display"))
      (emit "~A(~A ~A" (if first "" (format nil "~%   ")) (agx-attr v "value") (agx-lstr (agx-trimmed (agx-text-of v))))
      (when (agx-attr v "default") (emit " :default t"))
      (when (agx-attr v "display") (emit " :display ~A" (agx-lstr (agx-attr v "display"))))
      (emit ")")
      (setq first nil)))
  (emit "))~%~%"))

;;; a case: (emask evalue imm mods props), imm a part or NIL, props ((name . value) ...)

(defun agx-read-case (x)
  (let ((emask 0) (evalue 0) (imm nil) (mods nil) (props nil))
    (dolist (k (agx-elems x))
      (cond ((agx-is k "case"))
            ((or (agx-is k "exact") (agx-is k "zero"))
             (agx-check-attrs k *agx-isa-file* *agx-exact-attrs*)
             (let ((m (agx-mask (agx-parse-bits (agx-attr k "bit")))))
               (unless (zerop (logand m emask)) (die "~A: an encoding's fixed bits twice" *agx-isa-file*))
               (setq evalue (logior evalue (if (agx-is k "exact") (agx-deposit m (agx-trimmed (agx-text-of k))) 0))
                     emask (logior emask m))))
            ((agx-is k "immediate")
             (agx-check-attrs k *agx-isa-file* *agx-imm-attrs*)
             (when imm (die "~A: two immediates in one case" *agx-isa-file*))
             (setq imm (agx-imm-part k)))
            ((agx-is k "modifier")
             (agx-check-attrs k *agx-isa-file* *agx-mod-attrs*)
             (when (= (length mods) 8) (die "~A: too many modifiers" *agx-isa-file*))
             (setq mods (append mods (list (agx-mod-part k)))))
            ((agx-is k "property")
             (agx-check-attrs k *agx-isa-file* '("name"))
             (when (= (length props) 8) (die "~A: too many properties" *agx-isa-file*))
             (let ((tx (agx-trimmed (agx-text-of k))))
               ;; isa.py: ch.text or '1'
               (setq props (append props (list (cons (agx-attr k "name") (if (string= tx "") "1" tx)))))))
            (t (die "~A: <~A> in an <encoding> or <case>" *agx-isa-file* (agxx-tag k)))))
    (list emask evalue imm mods props)))

(defun agx-print-case (c)
  (destructuring-bind (emask evalue imm mods props) c
    (emit "~%  (:exact (~A . ~A)" (agx-hex emask) (agx-hex evalue))
    (when imm
      (emit " :imm (~A ~A ~D ~A)" (agx-lstr (second imm)) (agx-lstr (third imm)) (fourth imm) (agx-bits-string (fifth imm))))
    (when mods
      (emit " :mods (~{~A~^ ~})"
            (mapcar (lambda (m) (format nil "(~A ~A ~A)" (agx-lstr (second m)) (agx-lstr (third m)) (agx-bits-string (fifth m))))
                    mods)))
    (when props
      (emit " :props (~{~A~^ ~})" (mapcar (lambda (p) (format nil "(~A ~A)" (agx-lstr (car p)) (cdr p))) props)))
    (emit ")")))

(defun agx-write-encoding (e)
  (agx-check-attrs e *agx-isa-file* '("name"))
  (let ((base (agx-read-case e)) (any nil))
    (emit "(defagx-encoding ~A" (agx-lstr (agx-attr e "name")))
    (dolist (k (agx-elems e))
      (when (agx-is k "case")
        (when (agxx-attrs k) (die "~A: a <case> with attributes" *agx-isa-file*))
        (destructuring-bind (emask evalue imm mods props) (agx-read-case k)
          (destructuring-bind (bmask bvalue bimm bmods bprops) base
            ;; isa.py's union: the encoding's fixed bits joined, its modifiers first, its properties over the case's
            (unless (zerop (logand emask bmask)) (die "~A: a case's fixed bits are the encoding's" *agx-isa-file*))
            (let ((umods (append bmods mods)) (uprops (copy-list props)))
              (when (> (length umods) 8) (die "~A: too many modifiers" *agx-isa-file*))
              (dolist (p bprops)
                (let ((found nil))
                  (setq uprops (mapcar (lambda (q) (if (string= (car q) (car p)) (progn (setq found t) (cons (car q) (cdr p))) q))
                                       uprops))
                  (unless found (setq uprops (append uprops (list p))))))
              (when (and bimm imm) (die "~A: an immediate in the case and in its encoding" *agx-isa-file*))
              (agx-print-case (list (logior emask bmask) (logior evalue bvalue) (or bimm imm) umods uprops)))))
        (setq any t)
        (incf (second *agx-counts*))))
    (unless any
      (agx-print-case base)
      (incf (second *agx-counts*)))
    (emit ")~%~%")
    (incf (first *agx-counts*))))

(defun agx-add-define (d)
  (agx-check-attrs d *agx-isa-file* '("src" "dest" "modifier" "immediate" "kind" "bit" "display"))
  (when (>= (hash-table-count *agx-defs*) 64) (die "~A: too many <define>s" *agx-isa-file*))
  (let ((bits (agx-parse-bits (agx-attr d "bit"))) role name kind)
    ;; an operand <define>'s name is the element that uses it
    (cond ((setq name (agx-attr d "src")) (setq role #\s kind (agx-attr d "kind")))
          ((setq name (agx-attr d "dest")) (setq role #\d kind (agx-attr d "kind")))
          ((setq name (agx-attr d "modifier")) (setq role #\m kind (agx-attr-or d "kind" "int")))
          ((setq name (agx-attr d "immediate")) (setq role #\i kind (agx-attr-or d "kind" "int")))
          (t (die "~A: a <define> of nothing" *agx-isa-file*)))
    (when (and (member role '(#\s #\d)) (not kind)) (die "~A: an operand <define> with no kind" *agx-isa-file*))
    (unless (nth-value 1 (gethash name *agx-defs*))
      (setf (gethash name *agx-defs*) (list role name kind 0 bits d)))))

(defun agx-write-insn (body ins group)
  (let* ((ls (or (agx-attr body "length") (die "~A: an instruction with no length" *agx-isa-file*)))
         (lengths (let ((p 0) (out nil))
                    (loop while (< p (length ls))
                          do (multiple-value-bind (v e) (agx-strtol (subseq ls p))
                               (when (or (null v) (= (length out) 4) (<= v 0) (> v 16)) (die "~A: bad length \"~A\"" *agx-isa-file* ls))
                               (push v out)
                               (incf p e)
                               (when (and (< p (length ls)) (char= (char ls p) #\/)) (incf p))))
                    (nreverse out)))
         (nl (length lengths))
         (longest (* 8 (car (last lengths))))
         (shortest (* 8 (first lengths)))
         (name (if ins (agx-attr ins "name") (agx-attr body "name")))
         (display (if (and ins (agx-attr ins "display")) (agx-attr ins "display") (and (not ins) (agx-attr body "display"))))
         (label (if (and ins (agx-attr ins "label")) (agx-attr ins "label") (and (not ins) (agx-attr body "label"))))
         (alias (equal (agx-attr body "alias") "true"))
         (emask 0) (evalue 0) (used 0) (shared 0) (parts nil) (has-length nil) (length-bit -1))
    (dolist (k (agx-elems body))
      (unless (agx-is k "ins")
        (let ((p nil))
          (cond ((or (agx-is k "exact") (agx-is k "zero"))
                 (agx-check-attrs k *agx-isa-file* *agx-exact-attrs*)
                 (let ((m (agx-mask (agx-parse-bits (agx-attr k "bit")))))
                   (unless (zerop (logand m emask)) (die "~A: ~A: fixed bits given twice" *agx-isa-file* name))
                   (when (agx-is k "exact")
                     ;; the substitution of an <exact> text: the <ins>'s attribute of that name, or the text itself
                     (let* ((tx (agx-trimmed (agx-text-of k)))
                            (tx (or (and ins (agx-attr ins tx)) tx)))
                       (setq evalue (logior evalue (agx-deposit m tx)))))
                   (setq emask (logior emask m))))
                ((agx-is k "immediate")
                 (agx-check-attrs k *agx-isa-file* *agx-imm-attrs*)
                 (setq p (agx-imm-part k)))
                ((or (agx-is k "src") (agx-is k "dest"))
                 (agx-check-attrs k *agx-isa-file* *agx-operand-attrs*)
                 (setq p (list (if (agx-is k "src") #\s #\d) (agx-attr-or k "name" "") (agx-attr k "kind") 0
                               (agx-parse-bits (agx-attr k "bit")) k)))
                ((agx-is k "modifier")
                 (agx-check-attrs k *agx-isa-file* *agx-mod-attrs*)
                 (setq p (agx-mod-part k)))
                (t
                 (let ((d (or (gethash (agxx-tag k) *agx-defs*)
                              (die "~A: <~A> is no element and no <define>" *agx-isa-file* (agxx-tag k)))))
                   (when (agxx-attrs k) (die "~A: a <define>d <~A> with attributes" *agx-isa-file* (agxx-tag k)))
                   (setq p (copy-list d))
                   ;; isa.py specializes only the operands of defines
                   (cond ((member (first p) '(#\s #\d)) (setf (fifth p) (agx-specialize (fifth p) longest)))
                         ((agx-negative-p (fifth p))
                          (die "~A: a modifier or immediate <define> with negative bits" *agx-isa-file*))))))
          (when p
            (when (agx-negative-p (fifth p)) (die "~A: ~A: negative bits outside a <define>" *agx-isa-file* name))
            (when (and (char= (first p) #\m) (string= (second p) "length")) (setq has-length t))
            (when (= (length parts) 32) (die "~A: too many parts" *agx-isa-file*))
            (push p parts)))))
    (when (and (> nl 1) (not has-length))
      (push (or (gethash "length" *agx-defs*) (die "no <define> of the length modifier")) parts))
    (setq parts (nreverse parts))
    (dolist (p parts)
      (let ((m (agx-mask (fifth p))))
        (setq shared (logior shared (logand m used)) used (logior used m))
        (when (>= (integer-length m) (1+ longest))
          (die "~A: ~A: bit ~D past its longest form (~D bits)" *agx-isa-file* name (1- (integer-length m)) longest))
        (when (and (char= (first p) #\m) (string= (second p) "length"))
          (setq length-bit (first (first (fifth p)))))))
    (when (> (integer-length emask) longest) (die "~A: ~A: a fixed bit past its longest form" *agx-isa-file* name))
    (when (and (> nl 1) (>= length-bit shortest))
      (die "~A: ~A: its length bit ~D past its shortest form" *agx-isa-file* name length-bit))
    (emit "(defagx-insn ~A" (agx-lstr name))
    (when group (emit " :group ~A" (agx-lstr group)))
    (when display (emit " :display ~A" (agx-lstr display)))
    (when label (emit " :label ~A" (agx-lstr label)))
    (when alias (emit " :alias t"))
    (emit "~%  :lengths (~{~D~^ ~}) :length-bit ~D :exact (~A . ~A)" lengths length-bit (agx-hex emask) (agx-hex evalue))
    (unless (zerop shared)
      (emit " :shared ~A" (agx-hex shared))
      (incf (fifth *agx-counts*)))
    (dolist (g '((#\d "dests") (#\s "srcs") (#\m "mods") (#\i "imms")))
      (let ((any nil))
        (dolist (p parts)
          (when (char= (first p) (first g))
            (if any (emit "~%    ") (emit "~%  :~A (" (second g)))
            (emit "(")
            (if (member (first p) '(#\d #\s))
                (emit "~A" (agx-lstr (third p)))
                (progn
                  (emit "~A ~A" (agx-lstr (second p)) (agx-lstr (third p)))
                  (when (char= (first p) #\i) (emit " ~D" (fourth p)))))
            (emit " ~A" (agx-bits-string (fifth p)))
            (when (and (member (first p) '(#\d #\s)) (agx-is (sixth p) "src") (agx-attr (sixth p) "name"))
              (emit " :name ~A" (agx-lstr (agx-attr (sixth p) "name"))))
            (emit ")")
            (setq any t)))
        (when any (emit ")"))))
    (emit ")~%~%")
    (incf (third *agx-counts*))))

(defun agx-header (file what src commit)
  (emit ";;;; ~A - ~A (generated by tools/isagen (agx.lisp), do not edit).~%" file what)
  (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
  (emit-line ";;;;")
  (emit ";;;; From the Mesa fork [MESAAGX] (docs/refs.md) at commit ~A, ~A.~%" commit src)
  (emit-line ";;;; Its data (names, bit positions, values), not its code; the source file's own lines:"))

(defun agx-write-isa (mesa commit)
  (let ((root (agx-xml-parse (file-string (format nil "~A/~A" mesa *agx-isa-file*))))
        (nenums 0))
    (setq *agx-defs* (make-hash-table :test #'equal) *agx-counts* (list 0 0 0 0 0))
    (unless (agx-is root "isa") (die "~A: the document element is <~A>, not <isa>" *agx-isa-file* (agxx-tag root)))
    (agx-header "isa.lisp" "the AGX shader ISA: operand encodings, enumerations, instructions" *agx-isa-file* commit)
    (emit-line ";;;;   Copyright 2025 Valve Corporation")
    (emit-line ";;;;   SPDX-License-Identifier: MIT")
    (emit-line)
    (emit-line "(in-package :isa.agx)")
    (emit-line)
    (dolist (c (agx-elems root))
      (cond ((agx-is c "define") (agx-add-define c))
            ((agx-is c "encoding") (agx-write-encoding c))
            ((agx-is c "enum") (agx-write-enum c) (incf nenums))
            ((agx-is c "ins")
             ;; Mesa's file spells one attribute "lavel" (mfsr): known, and not read
             (agx-check-attrs c *agx-isa-file* '("name" "length" "display" "label" "lavel" "alias"))
             (agx-write-insn c nil nil))
            ((agx-is c "group")
             (agx-check-attrs c *agx-isa-file* '("name" "length" "alias" "label"))
             (let ((any nil))
               (dolist (k (agx-elems c))
                 (when (agx-is k "ins")
                   (agx-write-insn c k (agx-attr c "name"))
                   (setq any t)))
               (unless any (die "~A: no instructions in group ~A" *agx-isa-file* (agx-attr c "name"))))
             (incf (fourth *agx-counts*)))
            (t (die "~A: <~A> at the top of <isa>" *agx-isa-file* (agxx-tag c)))))
    (destructuring-bind (nenc ncases ninsns ngroups nshared) *agx-counts*
      (emit ";;;; ~D enumerations, ~D encodings (~D cases), ~D instructions (~D groups), ~D with shared bits~%"
            nenums nenc ncases ninsns ngroups nshared))))

;;; ---- cmdbuf.xml

(defparameter *agx-cmd-file* "src/asahi/genxml/cmdbuf.xml")

(defun agx-write-cmds (mesa commit)
  (let ((root (agx-xml-parse (file-string (format nil "~A/~A" mesa *agx-cmd-file*))))
        (enums (make-hash-table :test #'equal)) (nenums 0) (nstructs 0) (nfields 0) (f *agx-cmd-file*))
    (unless (agx-is root "genxml") (die "~A: the document element is <~A>, not <genxml>" f (agxx-tag root)))
    (agx-header "cmds.lisp" "the AGX command structures: control stream words, USC words, descriptors" f commit)
    (emit-line ";;;;   Copyright 2021-2025 Alyssa Rosenzweig")
    (emit-line ";;;;   Copyright 2023-2025 Valve Corporation")
    (emit-line ";;;;   SPDX-License-Identifier: MIT")
    (emit-line)
    (emit-line "(in-package :isa.agx)")
    (emit-line)
    (flet ((enum-value (type value)
             ;; the value VALUE (any case) of the enum TYPE; NIL when TYPE is no enum
             (let ((e (gethash type enums)))
               (when e
                 (let ((v (find-if (lambda (v) (string-equal (agx-attr v "name") value)) (agx-elems e))))
                   (unless v (die "~A: the enum ~A has no value ~A" f type value))
                   (values (agx-strtol (agx-attr v "value") 0)))))))
      (dolist (c (agx-elems root))
        (cond
          ((agx-is c "enum")
           (agx-check-attrs c f '("name"))
           (when (= nenums 128) (die "too many enums"))
           (unless (gethash (agx-attr c "name") enums) (setf (gethash (agx-attr c "name") enums) c))
           (incf nenums)
           (emit "(defagx-cenum ~A~%  (" (agx-lstr (agx-attr c "name")))
           (let ((first t))
             (dolist (v (agx-elems c))
               (unless (agx-is v "value") (die "~A: <~A> in an <enum>" f (agxx-tag v)))
               (agx-check-attrs v f '("name" "value"))
               (emit "~A(~A ~D)" (if first "" (format nil "~%   ")) (agx-lstr (agx-attr v "name"))
                     (or (agx-strtol (agx-attr v "value") 0) 0))
               (setq first nil)))
           (emit "))~%~%"))
          ((agx-is c "struct")
           (agx-check-attrs c f '("name" "size" "align"))
           (emit "(defagx-struct ~A :size ~A" (agx-lstr (agx-attr c "name")) (agx-attr-or c "size" "nil"))
           (when (agx-attr c "align") (emit " :align ~A" (agx-attr c "align")))
           (emit "~%  (")
           (let ((first t))
             (dolist (fd (agx-elems c))
               (unless (agx-is fd "field") (die "~A: <~A> in a <struct>" f (agxx-tag fd)))
               (agx-check-attrs fd f '("name" "size" "start" "type" "modifier" "exact"))
               (let* ((st (agx-attr fd "start"))
                      (colon (position #\: st))
                      (start (if colon
                                 (+ (* 32 (or (agx-strtol st) 0)) (or (agx-strtol (subseq st (1+ colon))) 0))
                                 (or (agx-strtol st) 0)))
                      (size (or (agx-strtol (agx-attr fd "size")) 0))
                      (type (agx-attr fd "type"))
                      (m (agx-attr fd "modifier"))
                      (ex (agx-attr fd "exact")))
                 (when (and (string= type "bool") (/= size 1)) (die "~A: a bool of ~D bits" f size))
                 (when (and (agx-attr c "size") (> (+ start size) (* 8 (or (agx-strtol (agx-attr c "size")) 0))))
                   (die "~A: a field past its struct's ~A bytes" f (agx-attr c "size")))
                 (emit "~A(~A ~D ~D ~A" (if first "" (format nil "~%   ")) (agx-lstr (agx-attr fd "name")) start size
                       (agx-lstr type))
                 (when m
                   (if (string= m "log2")
                       (emit " :modifier (:log2)")
                       ;; sscanf "%31[a-z](%ld)"
                       (let* ((e (or (position-if-not (lambda (ch) (and (char<= #\a ch) (char<= ch #\z))) m) (length m)))
                              (mod (subseq m 0 e))
                              (arg (and (> e 0) (< e (length m)) (char= (char m e) #\() (agx-strtol (subseq m (1+ e))))))
                         (unless (and arg (member mod '("shr" "groups" "minus" "align") :test #'string=))
                           (die "~A: an unknown modifier ~A" f m))
                         (emit " :modifier (:~A ~D)" mod arg))))
                 (when ex
                   (emit " :exact ~D"
                         (cond ((string= ex "true") 1)
                               ((string= ex "false") 0)
                               ((let ((v (enum-value type ex))) (and v (>= v 0) v)))
                               (t (multiple-value-bind (v e) (agx-strtol ex 0)
                                    (unless (and v (= e (length ex))) (die "~A: an exact value ~A of no number" f ex))
                                    v)))))
                 (emit ")")
                 (setq first nil)
                 (incf nfields))))
           (emit "))~%~%")
           (incf nstructs))
          (t (die "~A: <~A> at the top of <genxml>" f (agxx-tag c))))))
    (emit ";;;; ~D enumerations, ~D structs, ~D fields~%" nenums nstructs nfields)))

(defun agx ()
  (let ((mesa (need-setting "mesa")) (commit (need-setting "commit")) (part (need-setting "part")))
    (cond ((string= part "isa") (agx-write-isa mesa commit))
          ((string= part "cmds") (agx-write-cmds mesa commit))
          (t (die "part ~A is not isa or cmds" part)))))

(agx)
