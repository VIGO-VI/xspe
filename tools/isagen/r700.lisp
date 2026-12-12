;;;; r700.lisp - AMD's R700 ISA guide as src/isa/r700/gen/enc.lisp (was tools/r7gen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: text (`pdftotext -layout` of "R700-Family Instruction Set Architecture", Revision 1.0a), sha256
;;;; (the PDF's SHA-256). It reads chapter 10, "Microcode Formats": each format's doubleword (CF_WORD0 ...
;;;; MEM_DSR_WORD2) with its fields (name, bits) and, under each enumerated field, its values (number, name, the
;;;; guide's description). It writes them:
;;;;   (defr7format cf_word1 :fields ((pop_count 0 3) (cf_const 3 5) ...))
;;;;   (defr7enum cf_word1 (cf_inst) 0 cf_inst_nop "perform no operation.")
;;;; with the fields whose rows the table prints together above the values (SRC0_SEL and SRC1_SEL share them).
;;;; Two fields that overlap stop the run. The bits of no field are printed as reserved. The errata below mend
;;;; the errors of a table (src/isa/r700/README.md, "Errata").
;;;;
;;;; The line readers copy the C sscanf patterns of tools/r7gen exactly, because the output must not change.

(in-package :isagen)

;;; errata: a value's name that the table misprints (as printed, as meant, why)
(defparameter *r7-name-errata*
  '(("OP3_INST_CMNDGT_INT" "OP3_INST_CNDGT_INT" "R-1: chapter 4's table of instructions (4.4) names it CNDGT_INT")))

(defstruct r7fld name lo w)
(defstruct r7fmt name (fields nil))
(defstruct r7enum field num name desc fmt)

(defun r7-upper-p (c) (and c (<= 65 (char-code c) 90)))
(defun r7-digit-p (c) (and c (<= 48 (char-code c) 57)))
(defun r7-word-p (c) (or (r7-upper-p c) (r7-digit-p c) (eql c #\_)))

(defun r7-at (l i)
  "the character I of L, or NIL past its end (C's terminating 0)"
  (and (< i (length l)) (char l i)))

(defun r7-skip (l i &optional (chars '(#\Space)))
  (loop while (member (r7-at l i) chars) do (incf i))
  i)

(defun r7-skip-ws (l i)
  (loop while (and (r7-at l i) (scan-space-p (r7-at l i))) do (incf i))
  i)

(defun r7-int (l i)
  "scanf's %d at I: spaces, a sign, digits. The value and the position after it, or NIL"
  (let* ((p (r7-skip-ws l i)) (neg nil))
    (when (member (r7-at l p) '(#\+ #\-))
      (setq neg (eql (r7-at l p) #\-))
      (incf p))
    (let ((start p))
      (loop while (r7-digit-p (r7-at l p)) do (incf p))
      (when (> p start)
        (let ((v (parse-integer l :start start :end p)))
          (values (if neg (- v) v) p))))))

(defun r7-lit (l i s)
  "the position after the literal S at I, or NIL"
  (and (<= (+ i (length s)) (length l)) (string= s l :start2 i :end2 (+ i (length s))) (+ i (length s))))

(defun r7-noise-p (l)
  "a page's header or footer: the copyright, the running title, \"(Cont.)\", a page number 10-N first or last"
  (when (or (search "Copyright" l) (search "A T I R 7" l) (search "AT I R 7" l) (search "(Cont.)" l))
    (return-from r7-noise-p t))
  (let* ((p (r7-skip l 0)) (e (length l)))
    (loop while (and (> e p) (char= (char l (1- e)) #\Space)) do (decf e))
    (let ((q (r7-lit l p "10-")))
      (when q
        (multiple-value-bind (v n) (r7-int l q)
          (when (and v (member (r7-at l n) '(#\Space nil)))
            (return-from r7-noise-p t)))))
    (loop while (and (> e p) (r7-digit-p (char l (1- e)))) do (decf e))
    (and (>= (- e p) 3) (string= "10-" l :start2 (- e 3) :end2 e)
         (>= (- e 4) 0) (char= (char l (- e 4)) #\Space))))

(defun r7-field-row (l)
  "a field row: NAME [(ABBR)] BITS [int(n)|enum(n)|Reserved], BITS [hi:lo], hi:lo or n. Its name, lo and width,
   or NIL"
  (let* ((p (r7-skip l 0)) (start p))
    (unless (and (<= 8 p 22) (r7-upper-p (r7-at l p))) (return-from r7-field-row nil))
    (loop while (and (r7-word-p (r7-at l p)) (< (- p start) 63)) do (incf p))
    (let ((name (subseq l start p)) hi low)
      (unless (and (>= (length name) 2) (eql (r7-at l p) #\Space)) (return-from r7-field-row nil))
      (setq p (r7-skip l p))
      (when (eql (r7-at l p) #\()
        (let ((c (position #\) l :start p)))
          (unless c (return-from r7-field-row nil))
          (setq p (r7-skip l (1+ c)))))
      (block bits
        ;; [hi:lo]
        (let ((q (r7-lit l p "[")))
          (when q
            (multiple-value-bind (h q) (r7-int l q)
              (when h
                (let ((q (r7-lit l q ":")))
                  (when q
                    (multiple-value-bind (lw q) (r7-int l q)
                      (when lw
                        (let ((q (r7-lit l q "]")))
                          (when q (setq hi h low lw p q) (return-from bits)))))))))))
        ;; hi:lo, or n
        (multiple-value-bind (h q) (r7-int l p)
          (unless h (return-from r7-field-row nil))
          (let ((q2 (r7-lit l q ":")))
            (multiple-value-bind (lw q3) (if q2 (r7-int l q2) nil)
              (if lw
                  (setq hi h low lw p q3)
                  (setq hi h low h p q))))))
      (unless (member (r7-at l p) '(#\Space nil)) (return-from r7-field-row nil))
      (let* ((s (r7-skip-ws l p))
             (e (or (position-if #'scan-space-p l :start s) (length l)))
             (tail (subseq l s (min e (+ s 63)))))
        (when (and (plusp (length tail)) (not (prefixp "int(" tail)) (not (prefixp "enum(" tail))
                   (string/= tail "Reserved"))
          (return-from r7-field-row nil)))
      (when (or (< hi low) (> hi 31)) (return-from r7-field-row nil))
      (values name low (1+ (- hi low))))))

(defun r7-trunc (s n) (if (> (length s) n) (subseq s 0 n) s))

(defun r7-instructions (l)
  "sscanf (l, \"Instructions %39s\"): the token, or NIL"
  (let ((p (r7-lit l 0 "Instructions")))
    (when p
      (let* ((s (r7-skip-ws l p))
             (e (or (position-if #'scan-space-p l :start s) (length l))))
        (when (> e s) (subseq l s (min e (+ s 39))))))))

(defun r7-value (l)
  "sscanf (l, \" %d %63[A-Za-z0-9_]%n\"): the number, the name and the position after it, or NIL"
  (multiple-value-bind (num p) (r7-int l 0)
    (when num
      (let* ((s (r7-skip-ws l p)) (q s))
        (loop while (and (< (- q s) 63) (r7-at l q) (or (alphanumericp (r7-at l q)) (eql (r7-at l q) #\_))
                         (< (char-code (r7-at l q)) 128))
              do (incf q))
        (when (> q s) (values num (subseq l s q) q))))))

(defun r7-format-alone-p (l)
  "sscanf (l, \" %15[a-z](%*d)%1s\", fmt, extra) == 1, with fmt int or enum"
  (let* ((s (r7-skip-ws l 0)) (q s))
    (loop while (and (< (- q s) 15) (r7-at l q) (<= 97 (char-code (r7-at l q)) 122)) do (incf q))
    (let ((fmt (subseq l s q)))
      (and (member fmt '("int" "enum") :test #'string=)
           ;; 2 conversions only when "(N)" follows, then a character that is not a space
           (not (let ((q (r7-lit l q "(")))
                  (and q
                       (multiple-value-bind (v q) (r7-int l q)
                         (and v
                              (let ((q (r7-lit l q ")")))
                                (and q (r7-at l (r7-skip-ws l q)))))))))))))

(defun r7700 ()
  (let* ((text (need-setting "text"))
         (sha (need-setting "sha256"))
         (fmts nil) (nfmts 0) (enums nil) (nenums 0) (notes (make-string-output-stream))
         (in-chapter nil) (nfields 0) (gfirst 0) (just-field nil)
         (cur nil) (last nil) (elast nil))
    (dolist (line (split (file-string text) (string #\Newline) :keep-empty t))
      (block line
        (unless in-chapter
          (when (and (search "Table 10.1" line) (search "Summary of Microcode Formats" line))
            (setq in-chapter t))
          (return-from line))
        (when (prefixp "Appendix A" line) (return))
        (when (r7-noise-p line) (return-from line))
        (let ((fname (r7-instructions line)))
          (when fname
            (when (= nfmts 48) (die "more than 48 formats"))
            (setq cur (make-r7fmt :name (string-downcase fname)))
            (push cur fmts)
            (incf nfmts)
            (setq gfirst 0 just-field nil last nil elast nil)
            (return-from line)))
        (unless cur (return-from line))
        (when (or (prefixp "Related" line) (prefixp "Description" line))
          (setq last nil elast nil)
          (return-from line))
        (let ((fields (r7fmt-fields cur)))
          (multiple-value-bind (name lo w) (r7-field-row line)
            (when name
              (when (string= name "Reserved") (return-from line))
              ;; a field's row printed again at the top of a page, under "(Cont.)": its values go on
              (let* ((lname (string-downcase (r7-trunc name 39)))
                     (again (position lname fields :key #'r7fld-name :test #'string= :from-end t)))
                (when again
                  (let ((a (nth again fields)))
                    (unless (and (= (r7fld-lo a) lo) (= (r7fld-w a) w))
                      (format notes ";;; ~A: ~A printed again as [~D:~D] on a later page; its first row's [~D:~D] kept~%"
                              (r7fmt-name cur) lname (+ lo w -1) lo (+ (r7fld-lo a) (r7fld-w a) -1) (r7fld-lo a)))
                    (setq last a elast nil gfirst again just-field t)
                    (return-from line)))
                (when (= (length fields) 40) (die "~A has more than 40 fields" (r7fmt-name cur)))
                (unless just-field (setq gfirst (length fields)))
                (setq last (make-r7fld :name lname :lo lo :w w))
                (setf (r7fmt-fields cur) (append fields (list last)))
                (setq elast nil just-field t)
                (incf nfields)
                (return-from line))))
          ;; a field name continued on the next line: '_MASK (UEM)', 'AM', 'ODE (WQM)'
          (when (and last (not elast))
            (let* ((p (r7-skip line 0)) (q p))
              (loop while (r7-word-p (r7-at line q)) do (incf q))
              (setq q (r7-skip line q))
              (when (eql (r7-at line q) #\()
                (let ((c (position #\) line :start q))) (when c (setq q (1+ c)))))
              (setq q (r7-skip line q))
              (when (and (> q p) (null (r7-at line q)) (or (r7-upper-p (r7-at line p)) (eql (r7-at line p) #\_)))
                (let ((e p))
                  (loop while (and (r7-word-p (r7-at line e)) (< (- e p) 39)) do (incf e))
                  (setf (r7fld-name last)
                        (r7-trunc (concatenate 'string (r7fld-name last) (string-downcase (subseq line p e))) 39)))
                (return-from line))))
          ;; a value of the last field: 'N  NAME: description' or 'N  NAME'
          (when last
            (multiple-value-bind (num name n) (r7-value line)
              (when (and num (r7-upper-p (char name 0)) (find #\_ name))
                (let ((group (format nil "~{~A~^ ~}"
                                     (loop for g from gfirst below (length fields)
                                           collect (r7fld-name (nth g fields)))))
                      (r (r7-skip line n '(#\: #\Space))))
                  (let ((err (assoc name *r7-name-errata* :test #'string=)))
                    (when err (setq name (second err))))
                  (setq elast (make-r7enum :field (r7-trunc group 199) :num num :name (string-downcase name)
                                           :desc (r7-trunc (subseq line r) 399) :fmt cur))
                  (push elast enums)
                  (incf nenums)
                  (setq just-field nil)
                  (return-from line)))))
          ;; a format alone on its line ("enum(3)", set off from its row): no break in a group
          (when (r7-format-alone-p line) (return-from line))
          (when (plusp (length line)) (setq just-field nil))
          ;; a value's description, continued
          (when (and elast (eql (r7-at line 0) #\Space))
            (let* ((s (subseq line (r7-skip line 0)))
                   (d (r7enum-desc elast))
                   (l (length d)))
              (when (and (plusp (length s)) (not (r7-digit-p (char s 0))) (< (+ l (length s) 2) 400))
                (setf (r7enum-desc elast) (r7-trunc (concatenate 'string d (if (plusp l) " " "") s) 399))))
            (return-from line)))))
    (when (zerop nfmts) (die "~A has no chapter 10 formats: not the R700 guide's text" text))
    (setq fmts (nreverse fmts) enums (nreverse enums))
    (emit-line ";;;; enc.lisp - the R700 family's microcode formats and their enumerations (generated, do not edit)")
    (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
    (emit-line ";;;;")
    (emit-line ";;;; GENERATED by tools/isagen (r700.lisp) from AMD's \"R700-Family Instruction Set Architecture\",")
    (emit ";;;; Revision 1.0a [R700ISA], chapter 10 (\"Microcode Formats\"), whose PDF's SHA-256 is~%;;;; ~A,~%" sha)
    (emit-line ";;;; with the errata of tools/isagen/r700.lisp (src/isa/r700/README.md, \"Errata\").")
    (emit-line ";;;; Do not edit: build with -DXSPE_REGEN=ON and run the target r700-regen.")
    (emit-line)
    (emit-line "(in-package :isa.r700)")
    (emit-line)
    (dolist (f fmts)
      (let ((covered 0) (j 0))
        (emit "(defr7format ~A~%  :fields (" (r7fmt-name f))
        (loop for fl in (r7fmt-fields f)
              do (let ((m (ash (1- (ash 1 (r7fld-w fl))) (r7fld-lo fl))))
                   (when (/= 0 (logand covered m))
                     (die "~A: field ~A [~D:~D] overlaps another" (r7fmt-name f) (r7fld-name fl)
                          (+ (r7fld-lo fl) (r7fld-w fl) -1) (r7fld-lo fl)))
                   (setq covered (logior covered m))
                   (emit "~A(~A ~D ~D)" (if (plusp j) " " "") (r7fld-name fl) (r7fld-lo fl) (r7fld-w fl))
                   (incf j)))
        (emit "))~%")
        (unless (= covered #xFFFFFFFF)
          (emit ";;; ~A: bits #x~(~X~) are no field's (reserved)~%" (r7fmt-name f) (logand #xFFFFFFFF (lognot covered))))))
    (emit "~A~%" (get-output-stream-string notes))
    (dolist (e enums)
      (emit "(defr7enum ~A (~A) ~D ~A ~A)~%" (r7fmt-name (r7enum-fmt e)) (r7enum-field e) (r7enum-num e)
            (r7enum-name e) (r7-quote (r7enum-desc e))))
    (emit "~%;;; ~D formats, ~D fields, ~D enumerated values~%" nfmts nfields nenums)))

(defun r7-quote (s)
  (with-output-to-string (o)
    (write-char #\" o)
    (loop for c across s
          do (when (find c "\"\\") (write-char #\\ o))
             (write-char c o))
    (write-char #\" o)))

(r7700)
