;;;; vax.lisp - the VAX opcode table of GNU binutils as src/isa/vax/gen/opcodes.lisp (was tools/vaxgen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: in (binutils' include/opcode/vax.h, GPL-3.0-or-later), version (the binutils version). It reads
;;;; the table votstrs[] ({ "name", { "args", code } }, ...) and writes one
;;;;
;;;;   (defvaxenc addl2 "11000000 ........" :op #xC0 :args "rlml" :names ("addl2"))
;;;;
;;;; per opcode, in the order of the opcode bytes. The encoding is the first two bytes of the instruction
;;;; stream, the first byte MSB first, in the notation of definsn (src/core/isa.lisp): a one-byte opcode's
;;;; second byte is all '.' (it is the first operand specifier, which the semantics read); a two-byte opcode
;;;; (first byte FD or FF) fixes both. :op is the opcode as the VAX Architecture Reference Manual writes it:
;;;; the byte, or the 16-bit little-endian word of a two-byte opcode (FD 32 is #x32FD) [VAXARM].
;;;;
;;;; :args is binutils' operand string: one pair of letters per operand, the access type then the data type
;;;; [VAXARM], "Operand Specifiers" *(unverified)*:
;;;;   access  r read, m modify, w write, a address, v bit field base,
;;;;           b branch displacement (in the stream, not a specifier)
;;;;   type    b byte, w word, l longword, q quadword, o octaword,
;;;;           f d g h the floating formats
;;;; :names lists every mnemonic of the opcode, the first the name of the instruction (the one the semantics
;;;; define): binutils gives several to some opcodes (bneq and bnequ; clrd, clrg and clrq; moval and movaf).
;;;; Every name of an opcode must have the same access types and operand sizes; the run stops otherwise.
;;;;
;;;; Errata. A line of binutils' table that the VAX Architecture Reference Manual contradicts is corrected here,
;;;; as the table is read (*VAX-ERRATA*). The run stops when the input no longer has the wrong line (a newer
;;;; binutils fixed it, or the table changed): the entry then goes.
;;;;   cvtgf  "rgwh" -> "rgwf": CVTGF converts G_floating to F_floating [VAXARM], "CVT" *(unverified)*.
;;;;
;;;; The output depends only on the table, so a rerun gives identical bytes.

(in-package :isagen)

(defparameter *vax-errata* '(("cvtgf" "rgwh" "rgwf")))

(defun vax-skip (s)
  "the cursor past spaces and C comments"
  (loop
    (scan-skip-space s)
    (let ((text (scan-text s)) (p (scan-pos s)))
      (if (and (< (1+ p) (length text)) (char= (char text p) #\/) (char= (char text (1+ p)) #\*))
          (scan-find s "*/" "the end of a comment")
          (return)))))

(defun vax-string (s what)
  "the C string at the cursor (no escapes in this table)"
  (vax-skip s)
  (scan-expect s #\" what)
  (let* ((start (scan-pos s)) (end (or (position #\" (scan-text s) :start start) (die "~A: an open string" what))))
    (setf (scan-pos s) (1+ end))
    (subseq (scan-text s) start end)))

(defun vax-table (path)
  "votstrs[] as a list of (name args code), the sentinel left out, the errata applied"
  (let ((s (make-scan (file-string path))) (out nil) (fixed nil))
    (scan-find s "votstrs[] =" "the table votstrs[]")
    (scan-expect s #\{ "votstrs")
    (loop
      (vax-skip s)
      (when (eql (scan-peek s) #\}) (return))
      (scan-expect s #\{ "votstrs")
      (let* ((name (vax-string s "a name"))
             (args (progn (scan-expect s #\, name) (scan-expect s #\{ name) (vax-string s name)))
             (code (progn (scan-expect s #\, name) (scan-c-integer s name)))
             (fix (assoc name *vax-errata* :test #'string=)))
        (scan-expect s #\} name)
        (scan-expect s #\} name)
        (vax-skip s)
        (when (eql (scan-peek s) #\,) (incf (scan-pos s)))
        (when fix
          (unless (string= args (second fix))
            (die "the erratum of ~A no longer applies (binutils fixed it?): ~S" name args))
          (push name fixed)
          (setq args (third fix)))
        (unless (zerop (length name))
          (push (list name args code) out))))
    (dolist (e *vax-errata*)
      (unless (member (first e) fixed :test #'string=)
        (die "erratum of an instruction the table lacks: ~A" (first e))))
    (nreverse out)))

(defun vax-size (c)
  (case c (#\b 1) (#\w 2) ((#\l #\f) 4) ((#\q #\d #\g) 8) ((#\o #\h) 16)
    (t (die "unknown data type in the table: ~C" c))))

(defun vax-valid-args-p (a)
  (and (evenp (length a))
       (loop for k from 0 below (length a) by 2
             always (and (find (char a k) "rmwavb") (find (char a (1+ k)) "bwlqofdgh")))))

(defun vax-same-shape-p (a b)
  (and (= (length a) (length b))
       (loop for k from 0 below (length a) by 2
             always (and (char= (char a k) (char b k))
                         (= (vax-size (char a (1+ k))) (vax-size (char b (1+ k))))))))

(defun vax-key (code)
  "the opcode in stream order: the first byte in bits 15-8"
  (if (> code #xFF) (logior (ash (logand code #xFF) 8) (ash code -8)) (ash code 8)))

(defun vax ()
  (let* ((path (need-setting "in"))
         (version (need-setting "version"))
         (table (vax-table path)))
    (dolist (e table)
      (unless (vax-valid-args-p (second e)) (die "bad operand string of ~A" (first e))))
    (setq table (stable-sort table #'< :key (lambda (e) (vax-key (third e)))))
    (emit-line ";;;; opcodes.lisp - VAX instruction encodings (generated, do not edit).")
    (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
    (emit-line ";;;;")
    (emit ";;;; GENERATED by tools/isagen (vax.lisp) from GNU binutils ~A, include/opcode/vax.h~%" version)
    (emit-line ";;;; (GPL-3.0-or-later) [BINUTILS], with vax.lisp's errata [VAXARM].")
    (emit-line ";;;; Do not edit: build with -DXSPE_REGEN=ON and run the target vax-regen")
    (emit-line ";;;; (src/isa/vax/README.md). Each line: the first two bytes of the stream MSB")
    (emit-line ";;;; first, the opcode as the manual writes it, binutils' operand string (access")
    (emit-line ";;;; and data type of each operand) and every mnemonic of the opcode.")
    (emit-line)
    (emit-line "(in-package :isa.vax)")
    (emit-line)
    (loop while table
          do (let* ((first (first table)) (code (third first)) (key (vax-key code))
                    (group (loop for e in table while (= (vax-key (third e)) key) collect e)))
               (dolist (e (rest group))
                 (unless (vax-same-shape-p (second first) (second e))
                   (die "names of one opcode with different operands: ~A" (first e))))
               (emit "(defvaxenc ~A \"~8,'0B " (first first) (ash key -8))
               (if (> code #xFF) (emit "~8,'0B" (logand key #xFF)) (emit "........"))
               (emit "\" :op #x~2,'0X :args \"~A\"~%  :names (~{\"~A\"~^ ~}))~%"
                     code (second first) (mapcar #'first group))
               (setq table (nthcdr (length group) table))))))

(vax)
