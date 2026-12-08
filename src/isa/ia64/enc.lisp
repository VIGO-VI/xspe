;;;; enc.lisp - the IA-64 encoder, the decoder's inverse: an encoding's slot from its fields, a bundle from a template and three slots.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;;   (ia64-slot adds :r1 5 :r3 0 :imm7b 3)   the 41-bit slot of the encoding
;;;;                                           ADDS (gen/opcodes.lisp) with
;;;;                                           those fields, the others 0; a
;;;;                                           constant, made when it expands
;;;;   (ia64-bundle-word tmpl s0 s1 s2)        the 128-bit bundle of template
;;;;                                           TMPL and the three slots
;;;;   (ia64-bundle :mii s0 s1 s2 &key stop)   the same of a template's name:
;;;;                                           :mii :mlx :mmi :mfi :mmf :mib
;;;;                                           :mbb :bbb :mmb :mfb, :mi_i and
;;;;                                           :m_mi; STOP t the template with
;;;;                                           a stop at its end
;;;;
;;;; A field value that does not fit its field is an error: the encoder
;;;; never masks a value into a field (docs/isa.md, "Emitter").

(in-package :isa.ia64)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun ia64-encode-slot (name fields)
    "the 41-bit slot of encoding NAME with FIELDS (a plist of field keywords), each checked against its width"
    (let ((i (find-insn 'ia64 name)))
      (loop for (k v) on fields by #'cddr
            for f = (find (symbol-name k) (insn-fields i) :key (lambda (x) (symbol-name (first x)))
                          :test #'string=)
            do (unless f (error "IA64-SLOT ~S: no field ~S (~S)" name k (insn-encoding i)))
               (unless (and (integerp v) (<= 0 v) (< v (ash 1 (third f))))
                 (error "IA64-SLOT ~S: ~S = ~S does not fit ~D bits" name k v (third f))))
      (ldb (byte 41 0) (apply #'isa-encode 'ia64 name fields))))

  (defparameter *ia64-templates*
    '((:mii . 0) (:mi_i . 2) (:mlx . 4) (:mmi . 8) (:m_mi . 10) (:mfi . 12) (:mmf . 14) (:mib . 16)
      (:mbb . 18) (:bbb . 22) (:mmb . 24) (:mfb . 28))
    "the templates by name, without the stop at the end (Vol. 3, Table 4-2)"))

(defmacro ia64-slot (name &rest fields)
  (ia64-encode-slot name fields))

(defun ia64-bundle-word (tmpl s0 s1 s2)
  "the bundle of template TMPL and the slots S0 S1 S2 (41 bits each)"
  (declare (type (unsigned-byte 5) tmpl) (type (unsigned-byte 41) s0 s1 s2))
  (logior tmpl (ash s0 5) (ash s1 46) (ash s2 87)))

(defmacro ia64-bundle (template s0 s1 s2 &key stop)
  (let ((tm (cdr (assoc template *ia64-templates*))))
    (unless tm (error "IA64-BUNDLE: no template ~S" template))
    `(ia64-bundle-word ,(+ tm (if stop 1 0)) ,s0 ,s1 ,s2)))
