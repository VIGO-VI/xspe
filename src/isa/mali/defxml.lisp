;;;; defxml.lisp - Mesa's panfrost genxml as Lisp: DEFMALI-ENUM, -STRUCT, -AGGREGATE, their lookups, packing and unpacking.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; gen/genxml.lisp (tools/isagen/mali.lisp, from Mesa's panfrost genxml [MESAPAN]) has one form per item of each
;;;; architecture's file, one form for every architecture where it reads the same (:archs; 0 is common.xml):
;;;;
;;;;   (defmali-enum "Job Type" :archs (4 5 6 7 9) ("Not started" 0) ...)
;;;;   (defmali-struct "CS MOVE48" :size 2 :archs (10 11 12 13 14)
;;;;     ("Immediate" 0 47 "hex") ("Destination" 48 55 "uint") ("Opcode" 56 63 "CS Opcode" :default "MOVE48"))
;;;;   (defmali-aggregate "Framebuffer" :align 64 :archs (...) ("Parameters" 0 "Framebuffer Parameters") ...)
;;;;
;;;; A struct's :size is in 32-bit words, its :align in bytes. A field is (name low high type . plist), its
;;;; bits from the struct's bit 0 (word * 32 + bit); its type a builtin (uint hex int bool float ulod slod
;;;; uint/float padded address, "Pixel Format", "Component Swizzle"), or an enum or a struct of the same
;;;; file; the plist :default (the XML's text), :modifier ((:shr n) (:minus n) (:align n) (:log2)), :prefix,
;;;; :element and :count, :values. (:constant name n) is a constant the file defines beside the struct.
;;;; An aggregate is structs at byte offsets (its sections).
;;;;
;;;; At compile time, on the build's model (its :arch) unless an architecture is given:
;;;;   (mali-enum-spec N) (mali-struct-spec N) (mali-aggregate-spec N)   the form, (name plist . items): the
;;;;                                     architecture's own, else common.xml's
;;;;   (mali-field-spec spec "Opcode")   a field
;;;;   (mali-enum-value-of "Job Type" "Compute")  a value
;;;;   (mali-struct-words spec)          its length in 32-bit words
;;;;   (mali-pack "CS MOVE48" '(("Destination" 4) ("Immediate" #x1000)))  the words, each field at its value
;;;;                                     (a number, an enum's value name, a bool's true or false, a struct's
;;;;                                     ((field value) ...)) through its modifier, the others at their default
;;;;   (mali-unpack "CS MOVE48" words)   ((field value) ...): each field read back, its modifier undone, an
;;;;                                     enum's value named
;;;; and for run time, macros that leave constants or a few shifts:
;;;;   (mali-word "CS MOVE48" 1 ("Destination" r))  word 1 of the struct, constants packed now, a form's
;;;;                                     low bits put in its field
;;;;   (mali-field "Job Header" "Type" word k)      a field read from WORD, the struct's word K
;;;;   (mali-enum-value "Job Type" "Compute")
;;;; Each refuses, naming what it was given and what the architecture has.
;;;;
;;;; Packing is gen_pack.py's ([MESAPAN] genxml/gen_pack.py, pan_pack_helpers.h): shr(n) stores v >> n,
;;;; minus(n) v - n, align(n) v rounded up to n, log2 the base-2 log of a power of two; an int is two's
;;;; complement in its width; ulod and slod are fixed point with 8 fraction bits, given and read as that
;;;; number (256 is a level of detail of 1: ctil has no ratios; slod's negative ones in two's complement);
;;;; padded stores (2k + 1) << s as s | k << 5; a float is its 32 bits.

(in-package :isa.mali)

;;; ---- the model ------------------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun mali-model ()
    "the build's Mali model (model/<name>.lisp): its name"
    (let ((ms (family-models 'mali :gpu)))
      (cond ((null ms) (error "no Mali model is loaded (src/isa/mali/model/<name>.lisp)"))
            ((cdr ms) (error "two Mali models are loaded (~{~(~A~)~^, ~}): a build has one" ms))
            (t (first ms)))))

  (defun mali-arch () "the model's architecture (Mesa's PAN_ARCH)" (model-prop (mali-model) :arch))
  (defun mali-frontend () "how work reaches the model's GPU: :csf (command streams) or :jm (job chains)"
    (model-prop (mali-model) :frontend)))

;;; ---- the tables -----------------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *mali-enums* nil "((name plist value...) ...), the last defined first; a value (name number)")
  (defvar *mali-structs* nil "((name plist item...) ...), the last defined first")
  (defvar *mali-aggregates* nil "((name plist section...) ...), the last defined first")

  (defun mali-split-options (args)
    (let ((plist nil))
      (loop while (and args (keywordp (car args)))
            do (push (pop args) plist) (push (pop args) plist))
      (values (nreverse plist) args))))

(defmacro defmali-enum (name &rest args)
  (multiple-value-bind (plist values) (mali-split-options args)
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (push '(,name ,plist ,@values) *mali-enums*)
       ,name)))

(defmacro defmali-struct (name &rest args)
  (multiple-value-bind (plist items) (mali-split-options args)
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (push '(,name ,plist ,@items) *mali-structs*)
       ,name)))

(defmacro defmali-aggregate (name &rest args)
  (multiple-value-bind (plist items) (mali-split-options args)
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (push '(,name ,plist ,@items) *mali-aggregates*)
       ,name)))

;;; ---- lookups (compile time) -----------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun mali-table (kind)
    (ecase kind (:enum *mali-enums*) (:struct *mali-structs*) (:aggregate *mali-aggregates*)))

  (defun mali-kind-text (kind)
    (ecase kind (:enum "enum") (:struct "struct") (:aggregate "aggregate")))

  (defun mali-forms-on (kind &optional (arch (mali-arch)))
    "every form of KIND (:enum :struct :aggregate) of architecture ARCH's file, in the files' order"
    (remove-if-not (lambda (f) (member arch (getf (second f) :archs))) (reverse (mali-table kind))))

  (defun mali-spec (kind name &optional (arch (mali-arch)))
    "the form of KIND named NAME in ARCH's file, else in common.xml; an error naming the architectures that
     have it when neither does"
    (let* ((all (remove-if-not (lambda (f) (string= (first f) name)) (reverse (mali-table kind))))
           (here (or (remove-if-not (lambda (f) (member arch (getf (second f) :archs))) all)
                     (remove-if-not (lambda (f) (member 0 (getf (second f) :archs))) all))))
      (cond ((null all) (error "no ~A ~S in Mesa's panfrost genxml (src/isa/mali/gen/genxml.lisp)"
                               (mali-kind-text kind) name))
            ((null here)
             (error "the ~A ~S does not exist on v~D (it exists on~{ v~D~})" (mali-kind-text kind) name arch
                    (sort (remove-duplicates (reduce #'append (mapcar (lambda (f) (getf (second f) :archs)) all)))
                          #'<)))
            (t (first here)))))

  (defun mali-enum-spec (name &optional (arch (mali-arch))) (mali-spec :enum name arch))
  (defun mali-struct-spec (name &optional (arch (mali-arch))) (mali-spec :struct name arch))
  (defun mali-aggregate-spec (name &optional (arch (mali-arch))) (mali-spec :aggregate name arch))

  (defun mali-spec-fields (spec)
    "the fields of struct form SPEC (its constants aside)"
    (remove-if (lambda (i) (keywordp (first i))) (cddr spec)))

  (defun mali-field-spec (spec field)
    (or (find field (mali-spec-fields spec) :key #'first :test #'string=)
        (error "the struct ~S has no field ~S (its fields: ~{~S~^ ~})" (first spec) field
               (mapcar #'first (mali-spec-fields spec)))))

  (defun mali-struct-words (spec)
    "struct SPEC's length in 32-bit words: its :size, else what its last field reaches (gen_pack.py's
     get_length)"
    (or (getf (second spec) :size)
        (let ((hi -1)) (dolist (f (mali-spec-fields spec)) (setq hi (max hi (third f)))) (1+ (floor hi 32)))))

  (defun mali-enum-p (type arch)
    (find-if (lambda (e) (and (string= (first e) type)
                              (or (member arch (getf (second e) :archs)) (member 0 (getf (second e) :archs)))))
             *mali-enums*))

  (defun mali-struct-p (type arch)
    (find-if (lambda (e) (and (string= (first e) type)
                              (or (member arch (getf (second e) :archs)) (member 0 (getf (second e) :archs)))))
             *mali-structs*))

  (defun mali-enum-value-of (enum value &optional (arch (mali-arch)))
    "the number of value VALUE of ENUM on ARCH. Case is ignored as gen_pack.py ignores it (it writes each
     name upper case: v11.xml's default DIRECT names the value Direct)"
    (let* ((e (mali-enum-spec enum arch))
           (v (or (find value (cddr e) :key #'first :test #'string=)
                  (find value (cddr e) :key #'first :test #'string-equal))))
      (unless v
        (error "the enum ~S has no value ~S on v~D (its values: ~{~S~^ ~})" enum value arch (mapcar #'first (cddr e))))
      (second v)))

  (defun mali-enum-name-of (enum number &optional (arch (mali-arch)))
    "the name of ENUM's value NUMBER on ARCH, or nil"
    (first (find number (cddr (mali-enum-spec enum arch)) :key #'second)))

  (defun mali-log2 (v owner)
    (unless (and (integerp v) (> v 0) (= (logand v (1- v)) 0))
      (error "~A takes a power of two (log2): ~S is none" owner v))
    (1- (integer-length v)))

  (defun mali-default-value (field arch owner)
    "the value field FIELD's :default text names, nil when it has none; refused when the text is a C name
     of Mesa's (no fact of the XML)"
    (destructuring-bind (name lo hi type &rest plist) field
      (declare (ignore lo hi))
      (let ((d (getf plist :default)))
        (cond ((null d) nil)
              ((string= d "true") 1)
              ((string= d "false") 0)
              ((and (member type '("float" "uint/float") :test #'string=) (string= d "0.0")) 0)
              ((and (string= type "float") (string= d "1.0")) #x3F800000)
              ((and (string= type "float") (string= d "-INFINITY")) #xFF800000)
              ((and (string= type "float") (string= d "+INFINITY")) #x7F800000)
              ((every (lambda (c) (digit-char-p c)) d) (parse-integer d))
              ((and (> (length d) 2) (string= (subseq d 0 2) "0x")) (parse-integer d :start 2 :radix 16))
              ((mali-enum-p type arch) (mali-enum-value-of type d arch))
              (t (error "~A.~A's default ~S is a name of Mesa's C, not of the XML: give the field a value"
                        owner name d))))))

  (defun mali-field-bits (field value arch owner)
    "VALUE for FIELD as the bits its width holds: a number through the field's modifier, a name of its enum, a
     bool's true or false; checked against the width"
    (destructuring-bind (name lo hi type &rest plist) field
      (let* ((w (1+ (- hi lo)))
             (v (cond ((integerp value) value)
                      ((and (stringp value) (string= type "bool"))
                       (cond ((string= value "true") 1) ((string= value "false") 0)
                             (t (error "~A.~A is a bool: ~S is neither true nor false" owner name value))))
                      ((and (stringp value) (mali-enum-p type arch)) (mali-enum-value-of type value arch))
                      ((stringp value) (error "~A.~A (type ~A) has no value named ~S" owner name type value))
                      (t (error "~A.~A: ~S is no number or name" owner name value))))
             (m (getf plist :modifier)))
        (when (and m (not (stringp value)))
          (setq v (ecase (first m)
                    (:shr (ash v (- (second m))))
                    (:minus (- v (second m)))
                    (:align (* (second m) (ceiling v (second m))))
                    (:log2 (mali-log2 v (format nil "~A.~A" owner name))))))
        (cond ((string= type "padded")
               (unless (and (integerp v) (> v 0)) (error "~A.~A is padded: ~S is not a positive number" owner name v))
               (let* ((s (1- (integer-length (logand v (- v))))) (k (ash v (- (1+ s)))))
                 (unless (<= k 7) (error "~A.~A is padded: ~D is (2k + 1) << s with k ~D, more than 7" owner name v k))
                 (setq v (logior s (ash k 5)))))
              ((and (member type '("int" "slod") :test #'string=) (< v 0))
               (unless (>= v (- (ash 1 (1- w)))) (error "~A.~A holds ~D bits: ~D does not fit" owner name w v))
               (setq v (ldb (byte w 0) v))))
        (unless (< -1 v (ash 1 w))
          (error "~A.~A holds ~D bit~:P: ~D does not fit" owner name w w v))
        v)))

  (defun mali-pack-bits (spec values arch defaults)
    "struct SPEC as one integer (bit 0 its word 0's bit 0): VALUES ((field value) ...), the others at their
     default (none when DEFAULTS is nil); a field of a struct type takes ((field value) ...) of that struct"
    (dolist (v values) (mali-field-spec spec (first v)))
    (let ((bits 0))
      (dolist (f (mali-spec-fields spec) bits)
        (destructuring-bind (name lo hi type &rest plist) f
          (declare (ignore plist))
          (let* ((given (assoc name values :test #'string=))
                 (sub (mali-struct-p type arch))
                 (v (cond ((and sub (or given defaults))
                           (mali-pack-bits (mali-struct-spec type arch) (and given (second given)) arch defaults))
                          (given (mali-field-bits f (second given) arch (first spec)))
                          (defaults (mali-default-value f arch (first spec))))))
            (when v
              (setq bits (logior bits (ash (ldb (byte (1+ (- hi lo)) 0) v) lo)))))))))

  (defun mali-pack (name values &key (arch (mali-arch)) (defaults t))
    "struct NAME's words (32 bits each, word 0 first) with VALUES set, the others at their defaults"
    (let* ((spec (mali-struct-spec name arch))
           (bits (mali-pack-bits spec values arch defaults)))
      (loop for k below (mali-struct-words spec) collect (ldb (byte 32 (* 32 k)) bits))))

  (defun mali-words-bits (words)
    (let ((bits 0)) (loop for w in words for k from 0 do (setq bits (logior bits (ash w (* 32 k))))) bits))

  (defun mali-field-read (field bits arch)
    "the value of FIELD in BITS (the struct as one integer): its modifier undone, an enum's value named
     (the number where the enum has no name for it), a struct's ((field value) ...)"
    (destructuring-bind (name lo hi type &rest plist) field
      (declare (ignore name))
      (let* ((w (1+ (- hi lo))) (raw (ldb (byte w lo) bits)) (m (getf plist :modifier)))
        (cond ((mali-struct-p type arch)
               (mali-unpack-bits (mali-struct-spec type arch) raw arch))
              ((mali-enum-p type arch) (or (mali-enum-name-of type raw arch) raw))
              ((string= type "padded") (ash (1+ (* 2 (ash raw -5))) (logand raw 31)))
              (t (let ((v (if (and (member type '("int" "slod") :test #'string=) (logbitp (1- w) raw))
                              (- raw (ash 1 w))
                              raw)))
                   (if m
                       (ecase (first m)
                         (:shr (ash v (second m)))
                         (:minus (+ v (second m)))
                         (:align v)
                         (:log2 (ash 1 v)))
                       v)))))))

  (defun mali-unpack-bits (spec bits arch)
    (mapcar (lambda (f) (list (first f) (mali-field-read f bits arch))) (mali-spec-fields spec)))

  (defun mali-unpack (name words &key (arch (mali-arch)))
    "((field value) ...) of struct NAME's WORDS"
    (mali-unpack-bits (mali-struct-spec name arch) (mali-words-bits words) arch)))

;;; ---- run-time macros ------------------------------------------------------------------------------

(defmacro mali-enum-value (enum value)
  (mali-enum-value-of enum value))

(defmacro mali-word (name k &rest values)
  "word K (32 bits) of struct NAME with VALUES ((field value) ...): constants packed now with the others'
   defaults; a form's low bits go into a field that lies in word K alone (no modifier)"
  (let* ((spec (mali-struct-spec name))
         (consts (remove-if-not (lambda (v) (or (integerp (second v)) (stringp (second v)))) values))
         (forms (remove-if (lambda (v) (or (integerp (second v)) (stringp (second v)))) values))
         (word (ldb (byte 32 (* 32 k)) (mali-pack-bits spec consts (mali-arch) t)))
         (terms nil))
    (dolist (v forms)
      (destructuring-bind (fname lo hi type &rest plist) (mali-field-spec spec (first v))
        (declare (ignore type))
        (unless (and (>= lo (* 32 k)) (<= hi (+ 31 (* 32 k))))
          (error "~A.~A (bits ~D..~D) is not in word ~D alone: give it as a constant" name fname lo hi k))
        (when (getf plist :modifier)
          (error "~A.~A has the modifier ~S: give it as a constant" name fname (getf plist :modifier)))
        (setq word (logandc2 word (ash (1- (ash 1 (1+ (- hi lo)))) (- lo (* 32 k)))))
        (push `(ash (ldb (byte ,(1+ (- hi lo)) 0) ,(second v)) ,(- lo (* 32 k))) terms)))
    (cond ((null terms) word)
          ((= word 0) (if (cdr terms) `(logior ,@(reverse terms)) (first terms)))
          (t `(logior ,word ,@(reverse terms))))))

(defmacro mali-field (name field word k)
  "field FIELD of struct NAME read from WORD, the struct's 32-bit word K (the raw bits)"
  (destructuring-bind (fname lo hi &rest rest) (mali-field-spec (mali-struct-spec name) field)
    (declare (ignore rest))
    (unless (and (>= lo (* 32 k)) (<= hi (+ 31 (* 32 k))))
      (error "~A.~A (bits ~D..~D) is not in word ~D alone" name fname lo hi k))
    `(bit-field ,word ,(- lo (* 32 k)) ,(1+ (- hi lo)))))
