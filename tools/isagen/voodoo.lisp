;;;; voodoo.lisp - 3dfx's SST-1 and Voodoo2 specifications as src/isa/voodoo/gen/<model>.lisp (was tools/vdgen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: text (`pdftotext -layout` of the specification's PDF), sha256 (the PDF's SHA-256), model (sst1 or
;;;; voodoo2). For sst1 the PDF is "SST-1 (a.k.a. Voodoo Graphics) High Performance Graphics Engine for 3D Game
;;;; Acceleration", Revision 1.61 [SST1]; for voodoo2 "Voodoo2 Graphics High Performance Graphics Engine for 3D
;;;; Game Acceleration", Revision 1.16 [V2SPEC]. It reads two parts of section 5 ("Memory Mapped Register Set"):
;;;;
;;;; - the register table (the first one): one row each, its columns two or more spaces apart: name, address
;;;;   "0xHHH(D)", bits, chip, R/W, sync or pipelined / FIFO, description. A row that continues on the next lines
;;;;   gives the end of a range ("to" then "0xHHH(D)"), other bits ("or" then "26:0") or more description:
;;;;     (vd-register-table <model> ("status" #x000 #x000 "31:0" "FBI" "R/W" "No / Yes" "SST-1 Status") ...)
;;;; - each bit table of the section (a line "Bit  Description" or "Bit  Name  Description", then rows that start
;;;;   with a bit or a range "hi:lo"), with its section and the line before its header when that line names the
;;;;   registers:
;;;;     (vd-bit-table <model> "5.16" "fbzColorPath Register" "" ((1 0 "RGB Select (0=Iterated RGB, ...") ...))
;;;;   The text of a row is its first 72 characters, with the spaces squeezed.
;;;;
;;;; It skips the page headers and footers, and it mends nothing: tests/isa/voodoo checks the fields of
;;;; src/isa/voodoo/fields.lisp against these rows.

(in-package :isagen)

(defconstant +vd-maxl+ 399 "the longest column, as tools/vdgen kept it")

(defun vd-at (s i) (and (< i (length s)) (char s i)))
(defun vd-digit-p (c) (and c (<= 48 (char-code c) 57)))
(defun vd-trunc (s n) (if (> (length s) n) (subseq s 0 n) s))

(defun vd-lines (path)
  "the lines of PATH, as fgets reads them: no end of line, a form feed a space"
  (let* ((text (file-string path))
         (lines (split text (string #\Newline) :keep-empty t)))
    (when (and (plusp (length text)) (char= (char text (1- (length text))) #\Newline))
      (setq lines (butlast lines)))
    (coerce (mapcar (lambda (l)
                      (let ((k (length l)))
                        (loop while (and (> k 0) (member (char l (1- k)) (list #\Return (code-char 12)))) do (decf k))
                        (substitute #\Space (code-char 12) (subseq l 0 k))))
                    lines)
            'vector)))

(defun vd-skip-line-p (s)
  "a page header or footer, or nothing"
  (let ((t0 (position-if-not (lambda (c) (char= c #\Space)) s)))
    (cond ((null t0) t)
          ((or (prefixp "Copyright" (subseq s t0)) (prefixp "Proprietary" (subseq s t0))) t)
          ((and (prefixp "SST-1 Graphics Engine for 3D Game Acceleration" (subseq s t0)) (> t0 0)) t)
          ((and (string= (subseq s t0) "Voodoo2 Graphics") (> t0 0)) t)
          (t nil))))

(defun vd-columns (s max)
  "the columns of S: runs of text apart by two or more spaces"
  (let ((p (or (position-if-not (lambda (c) (char= c #\Space)) s) (length s))) (n (length s)) (out nil) (k 0))
    (loop while (and (< p n) (< k max))
          do (let ((start p))
               (loop while (and (< p n)
                                (not (and (char= (char s p) #\Space)
                                          (or (= (1+ p) n) (char= (char s (1+ p)) #\Space)))))
                     do (incf p))
               (push (vd-trunc (subseq s start p) +vd-maxl+) out)
               (incf k)
               (loop while (and (< p n) (char= (char s p) #\Space)) do (incf p))))
    (nreverse out)))

(defun vd-digits (s p radix)
  "the digits of RADIX at P: the value and the position after them, or NIL"
  (let ((q p))
    (loop while (and (vd-at s q) (digit-char-p (vd-at s q) radix)) do (incf q))
    (when (> q p) (values (parse-integer s :start p :end q :radix radix) q))))

(defun vd-addr (c)
  "\"0xHHH(D)\" with HHH equal to D: the address, or NIL"
  (when (prefixp "0x" c)
    (multiple-value-bind (x p) (vd-digits c 2 16)
      (when (and x (eql (vd-at c p) #\())
        (multiple-value-bind (d q) (vd-digits c (1+ p) 10)
          (when (and d (eql (vd-at c q) #\)) (= x d))
            x))))))

(defun vd-dec (s p)
  "scanf's %d at P without its spaces: an optional sign and digits. The value and the position after it, or NIL"
  (let ((q p) (neg nil))
    (when (member (vd-at s q) '(#\+ #\-))
      (setq neg (eql (vd-at s q) #\-))
      (incf q))
    (multiple-value-bind (v e) (vd-digits s q 10)
      (when v (values (if neg (- v) v) e)))))

(defun vd-bits-p (c)
  (or (string= c "n/a")
      (multiple-value-bind (hi p) (vd-dec c 0)
        (and hi
             (or (= p (length c))
                 (and (eql (vd-at c p) #\:)
                      (multiple-value-bind (lo q) (vd-dec c (1+ p))
                        (and lo (= q (length c))))))))))

(defun vd-string (s)
  "S as a Lisp string: \" and \\ escaped, a byte past #x7F a ?"
  (with-output-to-string (o)
    (write-char #\" o)
    (loop for c across s
          do (when (find c "\"\\") (write-char #\\ o))
             (write-char (if (>= (char-code c) #x80) #\? c) o))
    (write-char #\" o)))

(defun vd-squeeze (s max)
  "S with no leading spaces and each run of spaces one, MAX-1 characters at most"
  (let ((d (make-string-output-stream)) (k 0) (sp nil) (i (or (position-if-not (lambda (c) (char= c #\Space)) s) (length s))))
    (loop while (and (< i (length s)) (< (1+ k) max))
          do (let ((c (char s i)))
               (if (char= c #\Space)
                   (setq sp t)
                   (progn
                     (when (and sp (> k 0)) (write-char #\Space d) (incf k))
                     (setq sp nil)
                     (when (< (1+ k) max) (write-char c d) (incf k)))))
             (incf i))
    (get-output-stream-string d)))

(defstruct vdreg (name "") (bits "") (alt "") (chip "") (rw "") (sync "") (desc "") (addr 0) (end 0))

(defun vd-registers (lines model)
  (let ((i 0) (n (length lines)) (regs nil) (cur nil))
    (loop while (and (< i n) (not (prefixp "5. Memory Mapped Register Set" (aref lines i)))) do (incf i))
    (loop while (and (< i n) (not (prefixp "Register Name" (aref lines i)))
                     (not (prefixp " Register Name" (aref lines i))))
          do (incf i))
    (when (>= i n) (die "no register table in section 5"))
    (loop for j from (1+ i) below n
          do (let ((s (aref lines j)))
               (when (search "When fbiinit3(0)=1" s) (return))
               (unless (vd-skip-line-p s)
                 (let* ((c (vd-columns s 10)) (k (length c)) (a (and (>= k 3) (vd-addr (second c)))))
                   (cond ((and (char/= (char s 0) #\Space) a)
                          (when (= (length regs) 512) (die "too many registers"))
                          (setq cur (make-vdreg :name (vd-trunc (first c) 63) :addr a :end a
                                                :bits (vd-trunc (third c) 15)))
                          (when (> k 3) (setf (vdreg-chip cur) (vd-trunc (nth 3 c) 31)))
                          (when (> k 4) (setf (vdreg-rw cur) (vd-trunc (nth 4 c) 15)))
                          (when (> k 5) (setf (vdreg-sync cur) (vd-trunc (nth 5 c) 31)))
                          (when (> k 6) (setf (vdreg-desc cur) (vd-trunc (nth 6 c) +vd-maxl+)))
                          (push cur regs))
                         ;; the header's second lines: "/Fifo?", "lined?"
                         ((or (null cur) (char/= (char s 0) #\Space)))
                         (t
                          (loop for col in c for jj from 0
                                do (cond ((member col '("to" "or") :test #'string=))
                                         ((vd-addr col) (setf (vdreg-end cur) (vd-addr col)))
                                         ((and (vd-bits-p col) (string= (vdreg-alt cur) "") (< jj 2))
                                          (setf (vdreg-alt cur) (vd-trunc col 15)))
                                         ((member col '("/Fifo?" "/FIFO?" "lined?") :test #'string=))
                                         (t
                                          (let ((d (vdreg-desc cur)))
                                            (setf (vdreg-desc cur)
                                                  (vd-trunc (concatenate 'string d (if (plusp (length d)) " " "") col)
                                                            +vd-maxl+))))))))))))
    (unless regs (die "an empty register table"))
    (setq regs (nreverse regs))
    (emit "(vd-register-table ~A~%" model)
    (emit-line "  ;; (name first-address last-address bits chip r/w sync-or-pipelined/fifo description [other-bits])")
    (loop for g in regs for r from 1
          do (emit "  (~A #x~3,'0X #x~3,'0X ~A ~A ~A ~A ~A" (vd-string (vdreg-name g)) (vdreg-addr g) (vdreg-end g)
                   (vd-string (vdreg-bits g)) (vd-string (vdreg-chip g)) (vd-string (vdreg-rw g))
                   (vd-string (vdreg-sync g)) (vd-string (vdreg-desc g)))
             (when (plusp (length (vdreg-alt g))) (emit " ~A" (vd-string (vdreg-alt g))))
             (emit ")~A~%" (if (= r (length regs)) ")" "")))
    (length regs)))

(defun vd-section (s)
  "a section header \"5.16 fbzColorPath Register\": its number and title, or NIL"
  (when (and (eql (vd-at s 0) #\5) (eql (vd-at s 1) #\.))
    (let ((k 0))
      (loop while (and (vd-at s k) (or (vd-digit-p (vd-at s k)) (eql (vd-at s k) #\.))) do (incf k))
      (when (and (eql (vd-at s k) #\Space) (>= k 3))
        (values (vd-trunc (subseq s 0 k) 15) (vd-squeeze (subseq s k) 120))))))

(defun vd-bit-tables (lines model)
  (let ((i 0) (n (length lines)) (tables 0) (num "") (title ""))
    (loop while (and (< i n) (not (prefixp "5.1 " (aref lines i)))) do (incf i))
    (loop while (< i n)
          do (let ((s (aref lines i)))
               (when (prefixp "6. PCI Configuration" s) (return))
               (multiple-value-bind (n2 t2) (vd-section s)
                 (cond (n2
                        ;; a subsection (5.18.1) keeps its register's section
                        (unless (find #\. n2 :start 2) (setq num n2 title t2)))
                       ((and (prefixp "Bit " s) (search "Description" s))
                        ;; the label: the line before, when it names registers and says nothing
                        (let ((label ""))
                          (loop for j from (1- i) above 0
                                do (unless (vd-skip-line-p (aref lines j))
                                     (let ((sq (vd-squeeze (aref lines j) 200)))
                                       (when (and (not (find #\. sq)) (not (find #\( sq)) (< (length sq) 120)
                                                  (char/= (char (aref lines j) 0) #\Space))
                                         (setq label sq))
                                       (return))))
                          (emit "(vd-bit-table ~A ~A ~A ~A~%  (" model (vd-string num) (vd-string title)
                                (vd-string label)))
                        (let ((rows 0))
                          (incf i)
                          (loop while (< i n)
                                do (let ((r (aref lines i)))
                                     (unless (or (vd-skip-line-p r) (char= (char r 0) #\Space))
                                       (unless (vd-digit-p (char r 0))
                                         (decf i)
                                         (return))
                                       (multiple-value-bind (hi p) (vd-dec r 0)
                                         (let ((lo hi))
                                           (when (eql (vd-at r p) #\:)
                                             (multiple-value-bind (l q) (vd-dec r (1+ p))
                                               (when l (setq lo l p q))))
                                           (unless (eql (vd-at r p) #\Space)
                                             (decf i)
                                             (return))
                                           (emit "~A(~D ~D ~A)" (if (plusp rows) (format nil "~%   ") "") hi lo
                                                 (vd-string (vd-squeeze (subseq r p) 73)))
                                           (incf rows))))
                                     (incf i))))
                        (emit "))~%")
                        (incf tables)))))
             (incf i))
    tables))

(defun voodoo ()
  (let* ((text (need-setting "text"))
         (sha (need-setting "sha256"))
         (model (need-setting "model"))
         (doc (cond ((string= model "sst1")
                     (format nil "3dfx Interactive, \"SST-1 (a.k.a. Voodoo Graphics) High Performance Graphics Engine for 3D Game~%;;;; Acceleration\", Revision 1.61, December 1, 1999 [SST1]"))
                    ((string= model "voodoo2")
                     (format nil "3dfx Interactive, \"Voodoo2 Graphics High Performance Graphics Engine for 3D Game~%;;;; Acceleration\", Revision 1.16, December 1, 1999 [V2SPEC]"))
                    (t (die "unknown model ~A" model))))
         (lines (vd-lines text)))
    (emit ";;;; ~A.lisp - the ~A's registers and bit tables, from its specification~%" model model)
    (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
    (emit-line ";;;;")
    (emit ";;;; GENERATED by tools/isagen (voodoo.lisp) from ~A,~%" doc)
    (emit ";;;; section 5 (\"Memory Mapped Register Set\"), whose PDF's SHA-256 is~%;;;; ~A.~%" sha)
    (emit-line ";;;; Do not edit: build with -DXSPE_REGEN=ON and run the target vd-regen.")
    (emit-line)
    (emit-line "(in-package :isa.voodoo)")
    (emit-line)
    (vd-registers lines model)
    (emit-line)
    (vd-bit-tables lines model)))

(voodoo)
