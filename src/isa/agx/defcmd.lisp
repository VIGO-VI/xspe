;;;; defcmd.lisp - the AGX command structures (gen/cmds.lisp): their forms, the field reader and the packer they make.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Mesa's genxml for the Asahi driver ([MESAAGX] src/asahi/genxml/cmdbuf.xml), written as data by tools/isagen/agx.lisp:
;;;; DEFAGX-CENUM (an enumeration of a field's values) and DEFAGX-STRUCT (a structure of SIZE bytes, each field
;;;; (name start size type [:modifier M] [:exact V]), START its first bit from the structure's first byte, LSB-0
;;;; in little-endian words). A field's value is what the hardware reads, encoded by its modifier, as Mesa's
;;;; gen_pack.py and agx_pack_header.h say:
;;;;   (:shr n)    the field holds the value shifted right by n (an address of 2^n alignment)
;;;;   (:groups g) the field holds the count of groups of g, rounded up; 0 is 2^size groups (__gen_to_groups)
;;;;   (:minus n)  the field holds the value less n
;;;;   (:log2)     the field holds the value's base-2 logarithm
;;;; A field with :exact holds that value always (a word's tag: "Block Type", a USC word's "Tag").
;;;;
;;;;   (agx-cmd-field STRUCT FIELD READ32)  the value of FIELD of the structure whose 32-bit words READ32 (a
;;;;                                        macro or function name, called with the word's index) gives, decoded
;;;;   (agx-cmd-raw STRUCT FIELD READ32)    the same, not decoded
;;;;   (agx-cmd-pack STRUCT (FIELD FORM) ...)  the structure as an integer of its size, each FIELD encoded from
;;;;                                        its run-time FORM, the :exact fields put in, every other field 0
;;;;   (agx-struct-bytes STRUCT)            its size
;;;; Each is refused when the kit is built for a structure or field the tables have not.

(in-package :isa.agx)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *agx-cenums* nil "((name ((value-name value) ...)) ...)")
  (defvar *agx-structs* nil "((name size align (field ...)) ...)")

  (defun agx-struct (name)
    (or (find name *agx-structs* :key #'first :test #'string=)
        (error "AGX has no command structure ~S (gen/cmds.lisp)" name)))

  (defun agx-struct-bytes (name) (second (agx-struct name)))

  (defun agx-struct-field (struct field)
    (or (find field (fourth (agx-struct struct)) :key #'first :test #'string=)
        (error "the AGX structure ~S has no field ~S (it has ~{~S~^ ~})" struct field
               (mapcar #'first (fourth (agx-struct struct))))))

  (defun agx-cenum-value (enum name)
    (let* ((e (or (find enum *agx-cenums* :key #'first :test #'string=) (error "AGX has no enumeration ~S" enum)))
           (v (find name (second e) :key #'first :test #'string-equal)))
      (unless v (error "the AGX enumeration ~S has no ~S" enum name))
      (second v)))

  (defun agx-field-decode-form (raw field)
    "the form of the value FIELD encodes in RAW (a form)"
    (let ((m (getf (cddddr field) :modifier)) (size (third field)))
      (case (first m)
        ((nil) raw)
        (:shr `(ash ,raw ,(second m)))
        (:minus `(+ ,raw ,(second m)))
        (:log2 `(ash 1 ,raw))
        (:groups (let ((g (gensym "G")))
                   `(let ((,g ,raw)) (* ,(second m) (if (= ,g 0) ,(ash 1 size) ,g)))))
        (t (error "the AGX field ~S: no decoding of the modifier ~S" (first field) m)))))

  (defun agx-field-encode-form (value field)
    "the form of the bits FIELD holds for the value of the form VALUE"
    (let ((m (getf (cddddr field) :modifier)) (size (third field)))
      (case (first m)
        ((nil) value)
        (:shr `(ash ,value ,(- (second m))))
        (:minus `(- ,value ,(second m)))
        (:log2 `(1- (integer-length ,value)))
        (:groups (let ((v (gensym "V")) (n (gensym "N")))
                   ;; __gen_to_groups: 0 is not representable (1 group), 2^size groups is 0
                   `(let* ((,v ,value) (,n (if (= ,v 0) 1 (ceiling ,v ,(second m)))))
                      (if (= ,n ,(ash 1 size)) 0 ,n))))
        (t (error "the AGX field ~S: no encoding of the modifier ~S" (first field) m))))))

(defmacro defagx-cenum (name values)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (setq *agx-cenums* (cons '(,name ,values) (remove ,name *agx-cenums* :key #'first :test #'string=)))
     ,name))

;; gen/cmds.lisp gives the fields after the keys: (defagx-struct NAME :size S [:align A] (FIELD ...))
(defmacro defagx-struct (name &rest rest)
  (let* ((fields (car (last rest))) (keys (butlast rest)))
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (setq *agx-structs* (cons '(,name ,(getf keys :size) ,(getf keys :align) ,fields)
                                 (remove ,name *agx-structs* :key #'first :test #'string=)))
       ,name)))

(defmacro agx-cmd-raw (struct field read32)
  (destructuring-bind (name start size type &rest p) (agx-struct-field struct field)
    (declare (ignore name type p))
    (let* ((word (floor start 32)) (bit (mod start 32)))
      (if (<= (+ bit size) 32)
          `(ldb (byte ,size ,bit) (,read32 ,word))
          `(ldb (byte ,size ,bit) (logior (,read32 ,word) (ash (the (unsigned-byte 64) (,read32 ,(1+ word))) 32)))))))

(defmacro agx-cmd-field (struct field read32)
  (agx-field-decode-form `(agx-cmd-raw ,struct ,field ,read32) (agx-struct-field struct field)))

(defmacro agx-cmd-pack (struct &rest field-forms)
  (let* ((s (agx-struct struct)) (bytes (second s)))
    (unless (and bytes (<= bytes 16))
      (error "AGX-CMD-PACK ~S: ~@[~D bytes, ~]only a structure of at most 16 bytes is packed here" struct bytes))
    (let ((fixed 0) (forms nil))
      (dolist (f (fourth s))
        (let ((exact (getf (cddddr f) :exact)))
          (when exact (setq fixed (logior fixed (ash exact (second f)))))))
      (dolist (ff field-forms)
        (let ((f (agx-struct-field struct (first ff))))
          (when (getf (cddddr f) :exact) (error "AGX-CMD-PACK ~S: ~S is a fixed field" struct (first ff)))
          (push `(ash (the (unsigned-byte 128) (ldb (byte ,(third f) 0) ,(agx-field-encode-form (second ff) f)))
                      ,(second f))
                forms)))
      `(the (unsigned-byte 128) (logior ,fixed ,@(nreverse forms))))))

(defmacro agx-cenum-value-ct (enum name) (agx-cenum-value enum name))
(defmacro agx-struct-bytes-ct (struct) (agx-struct-bytes struct))
