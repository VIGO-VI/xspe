;;;; defva.lisp - the Valhall shader ISA as Lisp: DEFVA-ENUM, DEFVA-INS and their lookups on the model's architecture.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; gen/valhall.lisp (tools/isagen/mali.lisp, from Arm's isa-v9-v14.xml in Mesa [MESAPAN]) holds every enumeration
;;;; and every instruction variant, flattened:
;;;;
;;;;   (defva-enum "R2_opcode2_t" :since 9 :until 14 ("ADD" 0) ... ("primary_f16" 0 :alias t) ("k0" 0 :bits 0))
;;;;   (defva-ins "FADD" "f32" :unit "fma" :since 9 :until 14 [:alias ("NAME" "variant")]
;;;;     :enc ((9 14 fixed match)) :syntax (...) :fields ((name pos width type . plist) ...)
;;;;     :reserved ((pos width :zero|:ignore) ...) [:virtual (...)])
;;;;
;;;; An instruction is one 64-bit word. A word is the instruction whose fixed bits (its exact fields through
;;;; their enumeration on the architecture, its zero reserved bits) it has; Arm's XML gives no two
;;;; instructions (aliases aside) fixed bits one word satisfies on any architecture (the generator checks it:
;;;; gen/valhall.lisp's header). An alias (:alias) is another name for some words of an instruction (MOV.i32
;;;; for IADD_IMM.i32 with a zero immediate ...): the decoder answers the instruction, VA-NAMES-OF its aliases
;;;; too. A field's plist: :exact (fixed), :default, :restrict (the values allowed), :modifier, :min, :max,
;;;; :expr (its value computed from other fields: kept as data, not evaluated here). Enumerations exist per
;;;; architecture range: a name resolves through the form of the model's architecture.
;;;;
;;;; At compile time, on the model's architecture (VA-ARCH; a model before v9 is refused: the G52's ISA is
;;;; Bifrost's, defbi.lisp):
;;;;   (va-instructions)              the instructions, aliases aside, in the file's order: the numbering
;;;;                                  VA-DECODE returns
;;;;   (va-aliases)                   the aliases
;;;;   (va-ins "FADD.f32")            an instruction or an alias by its name (NAME.variant)
;;;;   (va-ins-name ins) (va-ins-fixed ins) (va-ins-match ins) (va-field-of ins "src0")
;;;;   (va-enum-value-of "R2_opcode2_t" "ADD") (va-enum-name-of enum number)
;;;;   (va-encode-ct "FADD.f32" '(("src0" 1) ("src1" 2) ("dest_register_index" 0)))  the word: the fixed bits,
;;;;                                  each field given (a number or its enum's value name), the others at
;;;;                                  their :default
;;;;   (va-fields-ct ins word)        ((field value) ...), an enum's value named where it has a name
;;;;   (va-decode-ct word)            the instruction (VA-INSTRUCTIONS' index), -1 when none
;;;;   (va-names-of word)             the names WORD has: its instruction's and its aliases' that match it
;;;;   (va-restricted ins word)       the fields whose value is outside the field's :restrict list

(in-package :isa.mali)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *va-enums* nil "((name plist value...) ...), the last defined first")
  (defvar *va-all-ins* nil "((name variant . plist) ...), the last defined first")
  (defvar *va-cache* nil "((arch . (instructions . aliases)) ...)"))

(defmacro defva-enum (name &rest args)
  (multiple-value-bind (plist values) (mali-split-options args)
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (push '(,name ,plist ,@values) *va-enums*)
       ,name)))

(defmacro defva-ins (name variant &rest plist)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (push '(,name ,variant ,@plist) *va-all-ins*)
     (setq *va-cache* nil)
     ,name))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun va-arch ()
    "the model's architecture, when it has the Valhall ISA (v9 on)"
    (let ((a (mali-arch)))
      (when (< a 9)
        (error "the model ~(~A~) is v~D: its shader ISA is ~:[Midgard's, which src/isa/mali does not describe~;Bifrost's ~
                (clauses of tuples, not one word per instruction: defbi.lisp), not Valhall's~]" (mali-model) a (>= a 6)))
      a))

  (defun va-prop (ins key) (getf (cddr ins) key))
  (defun va-ins-name (ins)
    (if (second ins) (format nil "~A.~A" (first ins) (second ins)) (first ins)))
  (defun va-on-arch-p (ins arch) (<= (va-prop ins :since) arch (va-prop ins :until)))
  (defun va-enc (ins &optional (arch (va-arch)))
    (or (find-if (lambda (e) (<= (first e) arch (second e))) (va-prop ins :enc))
        (error "~A does not exist on v~D (v~D to v~D)" (va-ins-name ins) arch (va-prop ins :since) (va-prop ins :until))))
  (defun va-ins-fixed (ins &optional (arch (va-arch))) (third (va-enc ins arch)))
  (defun va-ins-match (ins &optional (arch (va-arch))) (fourth (va-enc ins arch)))
  (defun va-ins-fields (ins) (va-prop ins :fields))

  (defun va-split (arch)
    "(instructions aliases ((name . ins) ...)) on ARCH, made once"
    (or (cdr (assoc arch *va-cache*))
        (let* ((all (remove-if-not (lambda (i) (va-on-arch-p i arch)) (reverse *va-all-ins*)))
               (v (list (remove-if (lambda (i) (va-prop i :alias)) all)
                        (remove-if-not (lambda (i) (va-prop i :alias)) all)
                        (mapcar (lambda (i) (cons (va-ins-name i) i)) all))))
          (push (cons arch v) *va-cache*)
          v)))

  (defun va-instructions (&optional (arch (va-arch))) (first (va-split arch)))
  (defun va-aliases (&optional (arch (va-arch))) (second (va-split arch)))

  (defun va-ins (name &optional (arch (va-arch)))
    "the instruction or alias NAME (NAME.variant) on ARCH; an instruction form is taken as it is"
    (if (consp name)
        name
        (or (cdr (assoc name (third (va-split arch)) :test #'string=))
            (error "no Valhall instruction ~A on v~D (gen/valhall.lisp)" name arch))))

  (defvar *va-enum-index* nil "(count . hash name -> forms): *VA-ENUMS* by name, made again when it grows")

  (defun va-enum-forms (name)
    (unless (and *va-enum-index* (= (car *va-enum-index*) (length *va-enums*)))
      (let ((h (make-hash-table :test 'equal)))
        (dolist (e (reverse *va-enums*)) (push e (gethash (first e) h)))
        (setq *va-enum-index* (cons (length *va-enums*) h))))
    (gethash name (cdr *va-enum-index*)))

  (defun va-enum-p (name &optional (arch (va-arch)))
    (and name (find-if (lambda (e) (<= (getf (second e) :since) arch (getf (second e) :until))) (va-enum-forms name))))

  (defun va-enum-spec (name &optional (arch (va-arch)))
    (or (va-enum-p name arch)
        (error "the Valhall enumeration ~A has no form on v~D" name arch)))

  (defun va-enum-value-of (enum value &optional (arch (va-arch)))
    (let ((v (find value (cddr (va-enum-spec enum arch)) :key #'first :test #'string=)))
      (unless v
        (error "the Valhall enumeration ~A has no value ~S on v~D (its values: ~{~A~^ ~})" enum value arch
               (mapcar #'first (cddr (va-enum-spec enum arch)))))
      (second v)))

  (defun va-enum-name-of (enum number &optional (arch (va-arch)))
    "the canonical name of ENUM's NUMBER on ARCH, or nil"
    (first (find-if (lambda (v) (and (= (second v) number) (not (getf (cddr v) :alias))))
                    (cddr (va-enum-spec enum arch)))))

  (defun va-field-of (ins name)
    (or (find name (va-ins-fields ins) :key #'first :test #'string-equal)
        (error "~A has no field ~A (its fields: ~{~A~^ ~})" (va-ins-name ins) name
               (mapcar #'first (va-ins-fields ins)))))

  (defun va-field-value (ins field value arch)
    "VALUE (a number or a name of the field's enumeration) for FIELD of INS, checked against its width"
    (destructuring-bind (name pos width type &rest plist) field
      (declare (ignore pos plist))
      (let ((v (cond ((integerp value) value)
                     ((and (stringp value) (va-enum-p type arch)) (va-enum-value-of type value arch))
                     (t (error "~A.~A (type ~A): ~S is no number or value name" (va-ins-name ins) name type value)))))
        (unless (< -1 v (ash 1 width))
          (error "~A.~A is ~D bits: ~D does not fit" (va-ins-name ins) name width v))
        v)))

  (defun va-encode-ct (name values &optional (arch (va-arch)))
    "the word of instruction NAME (or its form) with VALUES ((field value) ...), its fixed bits, the other fields at their
     :default (0 where they have none)"
    (let* ((ins (va-ins name arch)) (word (va-ins-match ins arch)))
      (dolist (v values) (va-field-of ins (first v)))
      (dolist (f (va-ins-fields ins) word)
        (destructuring-bind (fname pos width type &rest plist) f
          (declare (ignore width type))
          (unless (getf plist :exact)
            (let* ((given (assoc fname values :test #'string-equal))
                   (v (cond (given (va-field-value ins f (second given) arch))
                            ((getf plist :default) (va-field-value ins f (getf plist :default) arch))
                            (t 0))))
              (setq word (logior word (ash v pos)))))))))

  (defun va-fields-ct (ins word &optional (arch (va-arch)))
    "((field value) ...) of WORD read as INS, an enumeration's value named where it has a name"
    (mapcar (lambda (f)
              (destructuring-bind (fname pos width type &rest plist) f
                (declare (ignore plist))
                (let ((v (ldb (byte width pos) word)))
                  (list fname (or (and (va-enum-p type arch) (va-enum-name-of type v arch)) v)))))
            (va-ins-fields ins)))

  (defun va-matches-p (ins word arch)
    (= (logand word (va-ins-fixed ins arch)) (va-ins-match ins arch)))

  (defun va-decode-ct (word &optional (arch (va-arch)))
    (or (position-if (lambda (i) (va-matches-p i word arch)) (va-instructions arch)) -1))

  (defun va-names-of (word &optional (arch (va-arch)))
    "the names of WORD: its instruction's, then each alias whose fixed bits it has"
    (let ((k (va-decode-ct word arch)))
      (and (>= k 0)
           (cons (va-ins-name (nth k (va-instructions arch)))
                 (mapcar #'va-ins-name (remove-if-not (lambda (a) (va-matches-p a word arch)) (va-aliases arch)))))))

  (defun va-restricted (ins word &optional (arch (va-arch)))
    "the fields of WORD read as INS whose value is outside their :restrict list"
    (let ((out nil))
      (dolist (f (va-ins-fields ins) (nreverse out))
        (destructuring-bind (fname pos width type &rest plist) f
          (let ((r (getf plist :restrict)))
            (when (and r (va-enum-p type arch))
              (let ((v (ldb (byte width pos) word)))
                (unless (some (lambda (n) (= v (va-enum-value-of type n arch))) r)
                  (push fname out))))))))))
