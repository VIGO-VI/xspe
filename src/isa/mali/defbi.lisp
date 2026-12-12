;;;; defbi.lisp - the Bifrost shader ISA as Lisp: DEFBI-INS and its lookups, the decoder, encoder and disassembler at compile time.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; gen/bifrost.lisp (tools/isagen/mali.lisp, from Mesa's bifrost/ISA.xml [MESABI]) holds every instruction as
;;;; bifrost_isa.py's parse_instructions normalizes it:
;;;;
;;;;   (defbi-ins "*FADD.f32" :unit :fma [:last t :table t :unused t :dests n :staging "rw" :staging-count "1"
;;;;     :message "load"] :srcs ((start mask) ...) :mods ((name start size default (option ...)) ...)
;;;;     [:imms ((name start size) ...)] [:swaps (((a b) condition ((mod (from to) ...) ...)) ...)]
;;;;     :states ((:mask m :exact e [:test C] [:derived ((start size (C ...)) ...)] [:copy ((mod start) ...)]) ...))
;;;;
;;;; A Bifrost instruction is a 23-bit FMA word or a 20-bit ADD word (a tuple holds one of each: bifrost.lisp).
;;;; A state is an instruction with one of its encodings (expand_states: "NAME.k" when it has several). The
;;;; meaning, after Mesa's gen_disasm.py and bi_packer.c.py:
;;;;
;;;; - A word is the first state of its unit, in the order of the masks from the largest number down (equal
;;;;   masks in the file's order), whose exact bits it has and none of whose deriveds holds a reserved value
;;;;   (gen_disasm.py's decode_op). BI-STATES numbers the states in that order: the decoder's answer.
;;;; - A modifier with a start is read from its bits. One without (and one whose value the encoding's test
;;;;   names) is given by the deriveds: the values of every modifier a condition names (the keys), tried in
;;;;   every combination, give each derived the first of its conditions that holds; the deriveds' bits,
;;;;   concatenated in order, index a table of the keys' values (build_lut). When a condition names
;;;;   "ordering", there are two tables: the first source field's 3 bits above the second's ("gt") or not
;;;;   ("lt"). Two combinations on one index: the later one stays (invert_lut's check never fires).
;;;; - A condition under :alias holds for the encoder only; nil (reserved) never holds.
;;;; - The encoder (bi_packer.c.py) takes the modifiers' values, runs the swaps (exchanging the two sources
;;;;   and their numbered modifiers, then rewriting the named modifier), picks the first state whose test
;;;;   holds ("ordering" is the two source fields compared: gt, lt or eq), and sets each derived to the first
;;;;   of its conditions that holds.
;;;;
;;;; At compile time, on a Bifrost model (BI-ARCH: v6 or v7; a Valhall model is refused, naming why):
;;;;   (bi-states :fma) (bi-states :add)  the states in the decoder's order
;;;;   (bi-state "*FADD.f32") (bi-state "+LD_VAR.0")   a state by its name; (bi-ins-states "*ARSHIFT.v4i8")
;;;;   (bs-name s) (bs-ins s) (bs-unit s) (bs-mask s) (bs-exact s) (bs-index s) (bs-mods s) (bs-srcs s) ...
;;;;   (bi-decode-ct :fma word)            the state's index, -1 when none
;;;;   (bi-fields-ct state word)           (:srcs (v ...) :mods ((name value) ...) :imms ((name v) ...))
;;;;   (bi-encode-ct "*FADD.f32" :srcs '(0 1) :mods '(("round" "rtz")) :imms '(("index" 3)))  the word
;;;;   (bi-disasm-ct :fma word src-name dest staging-register)   Mesa's bi_disasm_fma text for the word (the
;;;;                                       caller names each 3-bit source and the destination, which the clause
;;;;                                       gives)

(in-package :isa.mali)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *bi-all-ins* nil "((name . plist) ...), the last defined first")
  (defvar *bi-cache* nil "(fma-states add-states all-states), made once"))

(defmacro defbi-ins (name &rest plist)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (push '(,name ,@plist) *bi-all-ins*)
     (setq *bi-cache* nil)
     ,name))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun bi-model-p ()
    "does the model have the Bifrost ISA (v6, v7)?"
    (<= 6 (mali-arch) 7))

  (defun bi-arch ()
    "the model's architecture, when its shader ISA is Bifrost's"
    (let ((a (mali-arch)))
      (unless (<= 6 a 7)
        (error "the model ~(~A~) is v~D: its shader ISA is ~:[Midgard's, which src/isa/mali does not describe~;~
                Valhall's (defva.lisp), not Bifrost's~]" (mali-model) a (>= a 9)))
      a))

  (defstruct (bi-state (:conc-name bs-))
    name ins unit mask exact (test t) derived mods srcs imms swaps plist index lut)

  (defun bi-make-states ()
    (let ((all nil))
      (dolist (ins (reverse *bi-all-ins*) (nreverse all))
        (let* ((p (cdr ins)) (sts (getf p :states)) (n (length sts)))
          (loop for s in sts for k from 0
                do (let ((copy (getf s :copy)))
                     (push (make-bi-state
                            :name (if (> n 1) (format nil "~A.~D" (car ins) k) (car ins))
                            :ins (car ins) :unit (getf p :unit) :mask (getf s :mask) :exact (getf s :exact)
                            :test (getf s :test t) :derived (getf s :derived)
                            :mods (mapcar (lambda (m)
                                            (let ((c (assoc (first m) copy :test #'string=)))
                                              (if c (list* (first m) (second c) (cddr m)) m)))
                                          (getf p :mods))
                            :srcs (getf p :srcs) :imms (getf p :imms) :swaps (getf p :swaps) :plist p)
                           all)))))))

  (defun bi-split ()
    (or *bi-cache*
        (let* ((all (bi-make-states))
               (order (lambda (unit)
                        (let ((l (stable-sort (remove-if-not (lambda (s) (eq (bs-unit s) unit)) (copy-list all))
                                              #'> :key #'bs-mask)))
                          (loop for s in l for k from 0 do (setf (bs-index s) k))
                          l))))
          (setq *bi-cache* (list (funcall order :fma) (funcall order :add) all)))))

  (defun bi-states (unit)
    (bi-arch)
    (ecase unit (:fma (first (bi-split))) (:add (second (bi-split)))))

  (defun bi-ins-states (name)
    (bi-arch)
    (or (remove-if-not (lambda (s) (string= (bs-ins s) name)) (third (bi-split)))
        (error "no Bifrost instruction ~A (gen/bifrost.lisp; FMA ones begin with *, ADD ones with +)" name)))

  (defun bi-state (name)
    "the state NAME (NAME.k when the instruction has several), or the one state of instruction NAME"
    (if (bi-state-p name)
        name
        (or (find name (third (bi-split)) :key #'bs-name :test #'string=)
            (let ((l (bi-ins-states name)))
              (if (cdr l)
                  (error "~A has ~D states (~{~A~^ ~}): name one" name (length l) (mapcar #'bs-name l))
                  (first l))))))

  (defun bi-prop (s key) (getf (bs-plist s) key))
  (defun bi-word-bits (unit) (if (eq unit :fma) 23 20))

  (defun bi-mod-of (s name)
    (or (find name (bs-mods s) :key #'first :test #'string=)
        (error "~A has no modifier ~A (its modifiers: ~{~A~^ ~})" (bs-name s) name (mapcar #'first (bs-mods s)))))

  ;; conditions
  (defun bi-operand (x env ordering)
    (cond ((char= (char x 0) #\#) (subseq x 1))
          ((string= x "ordering") ordering)
          (t (let ((v (assoc x env :test #'string=)))
               (unless v (error "a Bifrost condition names ~A, which has no value here" x))
               (cdr v)))))

  (defun bi-cond (c env ordering &optional encode)
    "does condition C hold for ENV ((modifier . value) ...)? ENCODE: an :alias holds as its condition does"
    (cond ((eq c t) t)
          ((null c) nil)
          (t (ecase (first c)
               (:alias (and encode (bi-cond (second c) env ordering encode)))
               (:and (every (lambda (x) (bi-cond x env ordering encode)) (rest c)))
               (:or (some (lambda (x) (bi-cond x env ordering encode)) (rest c)))
               (:eq (equal (bi-operand (second c) env ordering) (bi-operand (third c) env ordering)))
               (:neq (not (equal (bi-operand (second c) env ordering) (bi-operand (third c) env ordering))))))))

  (defun bi-cond-keys (c)
    (cond ((or (eq c t) (null c)) nil)
          ((member (first c) '(:eq :neq))
           (remove-if (lambda (x) (char= (char x 0) #\#)) (list (second c) (third c))))
          ((eq (first c) :alias) (bi-cond-keys (second c)))
          (t (let ((out nil))
               (dolist (x (rest c) out)
                 (dolist (k (bi-cond-keys x)) (pushnew k out :test #'string=)))))))

  (defun bi-product (domains fn &optional acc)
    "FN on each combination of DOMAINS' values, the last one changing fastest (itertools.product)"
    (if (null domains)
        (funcall fn (reverse acc))
        (dolist (x (first domains))
          (bi-product (rest domains) fn (cons x acc)))))

  (defun bi-lut (s)
    "(keys ordered tables) of state S: each table (one; two, lt then gt, when ORDERED) maps the deriveds' bits to
     the keys' values"
    (or (bs-lut s)
        (setf (bs-lut s)
              (let ((keys0 (bi-cond-keys (bs-test s))))
                (dolist (d (bs-derived s))
                  (dolist (c (third d))
                    (dolist (k (bi-cond-keys c)) (pushnew k keys0 :test #'string=))))
                (let* ((ordered (and (member "ordering" keys0 :test #'string=) t))
                       (keys (sort (remove "ordering" keys0 :test #'string=) #'string<))
                       (domains (mapcar (lambda (k) (fifth (bi-mod-of s k))) keys))
                       (size (ash 1 (reduce #'+ (mapcar #'second (bs-derived s))))))
                  (list keys ordered
                        (loop for order in (if ordered '("lt" "gt") '(nil))
                              collect (let ((v (make-array size :initial-element nil)))
                                        (bi-product
                                         domains
                                         (lambda (ctx)
                                           (let ((env (mapcar #'cons keys ctx)) (idx 0) (shift 0) (ok t))
                                             (when (bi-cond (bs-test s) env order)
                                               (dolist (d (bs-derived s))
                                                 (let ((j (position-if (lambda (c) (bi-cond c env order)) (third d))))
                                                   (if j (setq idx (logior idx (ash j shift))) (setq ok nil)))
                                                 (incf shift (second d)))
                                               (when ok (setf (aref v idx) ctx))))))
                                        v))))))))

  ;; decoding
  (defun bi-reserved-p (s word)
    "does a derived of S hold a reserved value in WORD?"
    (some (lambda (d) (null (nth (ldb (byte (second d) (first d)) word) (third d)))) (bs-derived s)))

  (defun bi-matches-p (s word)
    (and (= (logand word (bs-mask s)) (bs-exact s)) (not (bi-reserved-p s word))))

  (defun bi-decode-ct (unit word)
    (or (position-if (lambda (s) (bi-matches-p s word)) (bi-states unit)) -1))

  (defun bi-ordering (s word)
    (let ((a (first (bs-srcs s))) (b (second (bs-srcs s))))
      (if (> (ldb (byte 3 (first a)) word) (ldb (byte 3 (first b)) word)) "gt" "lt")))

  (defun bi-derived-index (s word)
    (let ((idx 0) (shift 0))
      (dolist (d (bs-derived s) idx)
        (setq idx (logior idx (ash (ldb (byte (second d) (first d)) word) shift)))
        (incf shift (second d)))))

  (defun bi-mod-value (s m word)
    "the value (an option's name) of modifier M of state S in WORD"
    (destructuring-bind (name start size default opts) m
      (declare (ignore default))
      (if start
          (nth (ldb (byte size start) word) opts)
          (destructuring-bind (keys ordered tables) (bi-lut s)
            (let ((j (position name keys :test #'string=)))
              (unless j (error "~A's modifier ~A has no bits and no derived names it" (bs-name s) name))
              (let ((ctx (aref (if (and ordered (string= (bi-ordering s word) "gt")) (second tables) (first tables))
                               (bi-derived-index s word))))
                (if ctx (nth j ctx) "reserved")))))))

  (defun bi-fields-ct (s word)
    (let ((s (bi-state s)))
      (list :srcs (mapcar (lambda (x) (ldb (byte 3 (first x)) word)) (bs-srcs s))
            :mods (mapcar (lambda (m) (list (first m) (bi-mod-value s m word))) (bs-mods s))
            :imms (mapcar (lambda (i) (list (first i) (ldb (byte (third i) (second i)) word))) (bs-imms s)))))

  ;; encoding
  (defun bi-swaps-fire-p (name mods)
    "does a swap of instruction NAME exchange its sources for MODS ((modifier value) ...)?"
    (let* ((s0 (first (bi-ins-states name)))
           (env (mapcar (lambda (m) (cons (first m) (or (second (assoc (first m) mods :test #'string=)) (fourth m))))
                        (bs-mods s0))))
      (some (lambda (sw) (some (lambda (o) (bi-cond (second sw) env o t)) '("gt" "lt" "eq"))) (bs-swaps s0))))

  (defun bi-src-ordering (srcs)
    "the encoder's \"ordering\": the first two source fields compared"
    (and (cdr srcs) (cond ((> (first srcs) (second srcs)) "gt") ((< (first srcs) (second srcs)) "lt") (t "eq"))))

  (defun bi-encode-ct (name &key srcs mods imms (check t) soft)
    "the word of instruction NAME: SRCS its 3-bit source fields, MODS ((modifier value) ...) (the others at their
     default), IMMS ((immediate n) ...). CHECK nil: a source outside its instruction's allowed fields is taken.
     SOFT: nil, not an error, when the values have no encoding"
    (block encode
      (flet ((fail (fmt &rest args) (if soft (return-from encode nil) (apply #'error fmt args))))
        (let* ((states (bi-ins-states name)) (s0 (first states))
               (srcs (copy-list srcs))
               (env (mapcar (lambda (m)
                              (let ((g (assoc (first m) mods :test #'string=)))
                                (cons (first m)
                                      (cond (g (unless (member (second g) (fifth m) :test #'string=)
                                                 (fail "~A's modifier ~A has no value ~A (~{~A~^ ~})" name (first m)
                                                        (second g) (remove "reserved" (fifth m) :test #'string=)))
                                               (second g))
                                            ((fourth m))
                                            (t (fail "~A: give its modifier ~A, which has no default" name (first m)))))))
                            (bs-mods s0))))
          (dolist (g mods) (bi-mod-of s0 (first g)))
          (unless (= (length srcs) (length (bs-srcs s0)))
            (fail "~A has ~D sources, not ~D" name (length (bs-srcs s0)) (length srcs)))
          (loop for v in srcs for (nil mask) in (bs-srcs s0) for i from 0
                unless (and (<= 0 v 7) (or (not check) (logbitp v mask)))
                  do (fail "~A's source ~D cannot be ~D (allowed: mask #x~X)" name i v mask))
          ;; the swaps, then the state
          (dolist (sw (bs-swaps s0))
            (destructuring-bind ((a b) c rewrites) sw
              (when (bi-cond c env (bi-src-ordering srcs) t)
                (rotatef (nth a srcs) (nth b srcs))
                (let ((sa (format nil "~D" a)) (sb (format nil "~D" b)))
                  (dolist (m (bs-mods s0))
                    (let ((n (first m)))
                      (when (and (> (length n) 1) (string= sa (subseq n (1- (length n)))))
                        (let* ((base (subseq n 0 (1- (length n))))
                               (pa (assoc n env :test #'string=))
                               (pb (assoc (concatenate 'string base sb) env :test #'string=)))
                          (when pb (rotatef (cdr pa) (cdr pb))))))))
                (dolist (r rewrites)
                  (let* ((p (assoc (first r) env :test #'string=)) (to (assoc (cdr p) (rest r) :test #'string=)))
                    (when to (setf (cdr p) (second to))))))))
              (let* ((ordering (bi-src-ordering srcs))
                 (s (if (cdr states)
                        (or (find-if (lambda (s) (bi-cond (bs-test s) env ordering t)) states)
                            (fail "~A: no encoding has ~S" name env))
                        s0))
                 (word (bs-exact s)))
            (loop for v in srcs for (start) in (bs-srcs s) do (setq word (logior word (ash v start))))
            (dolist (m (bs-mods s))
              (when (second m)
                (setq word (logior word (ash (position (cdr (assoc (first m) env :test #'string=)) (fifth m)
                                                       :test #'string=)
                                             (second m))))))
            (dolist (i (bs-imms s))
              (let ((g (assoc (first i) imms :test #'string=)))
                (unless g (fail "~A: give its immediate ~A" name (first i)))
                (unless (and (second i) (< -1 (second g) (ash 1 (third i))))
                  (fail "~A's immediate ~A is ~D bits: ~S" name (first i) (third i) (second g)))
                (setq word (logior word (ash (second g) (second i))))))
            (dolist (d (bs-derived s) word)
              (let ((j (position-if (lambda (c) (bi-cond c env ordering t)) (third d))))
                (unless j (fail "~A (~A): no value of the derived at ~D holds for ~S" name (bs-name s) (first d) env))
                (setq word (logior word (ash j (first d)))))))))))

  ;; Mesa's disassembly of one word (bi_disasm_fma / bi_disasm_add, gen_disasm.py's disasm_op)
  (defun bi-pretty (value default)
    (if (equal value default) "" (concatenate 'string "." value)))

  (defun bi-disasm-ct (unit word src-name dest staging-register)
    "Mesa's text for WORD (without its indent and newline). SRC-NAME: (lambda (field) text) for a 3-bit source
     field; DEST the destination's text"
    (let ((k (bi-decode-ct unit word)))
      (if (< k 0)
          (format nil "INSTR_INVALID_ENC ~(~A~) ~X" unit word)
          (let* ((s (nth k (bi-states unit))) (n (length (bs-srcs s)))
                 (val (lambda (m) (bi-pretty (bi-mod-value s m word) (fourth m))))
                 (digit (lambda (m) (let ((c (char (first m) (1- (length (first m))))))
                                      (and (digit-char-p c) (digit-char-p c))))))
            (with-output-to-string (o)
              (write-string (bs-ins s) o)
              (dolist (m (bs-mods s))
                (let ((d (funcall digit m)))
                  (unless (and d (< d n)) (write-string (funcall val m) o))))
              (format o " ~A" dest)
              (loop for (pos mask) in (bs-srcs s) for i from 0
                    do (let ((f (ldb (byte 3 pos) word)))
                         (format o ", ~A" (funcall src-name f))
                         (unless (or (= mask #xFF) (logbitp f mask)) (write-string "(INVALID)" o))
                         (dolist (m (bs-mods s))
                           (when (eql (funcall digit m) i) (write-string (funcall val m) o)))))
              (dolist (i (bs-imms s))
                (format o ", ~A:~D" (first i) (ldb (byte (third i) (second i)) word)))
              (when (and (bi-prop s :staging) (string/= (bi-prop s :staging) ""))
                (format o ", @r~D" staging-register))))))))
