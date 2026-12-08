;;;; amlop.lisp - the AML opcodes: each one's encoding, operands and body, and its names in ASL and in the form.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; From the AML grammar of [ACPI66] 20.2 (20.2.5 Term Objects Encoding: the named, namespace-modifier, type 1
;;;; and type 2 opcodes; 20.2.3 Data Objects Encoding; 20.2.6 Miscellaneous Objects Encoding) and the opcode list
;;;; of 20.3, Table 20.2. An opcode's id is its byte, or #x100 plus its second byte after ExtOpPrefix (5Bh).
;;;;
;;;; Operands, in order:
;;;;   :name    a NameString the opcode defines (or, for Scope, opens): kept in the node itself
;;;;   :nref    a NameString it refers to (Alias's both, Field's region): a child
;;;;   :byte :word :dword    data of 1, 2 or 4 bytes: a child
;;;;   :term    a TermArg; :super a SuperName; :simple a SimpleName; :target a Target (NullName allowed);
;;;;   :data    a DataRefObject (a NameString there is a reference, not a call)
;;;; Body (after a PkgLength): :terms a TermList, :fields a FieldList, :bytes a ByteList, :elements a
;;;; PackageElementList. An opcode with a body has a PkgLength right after it; no other one has.

(in-package :lib.acpi)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *aml-ops*
    ;; (form-name asl-name id (operands...) body)
    '((zero "Zero" #x00 () nil)
      (one "One" #x01 () nil)
      (alias "Alias" #x06 (:nref :nref) nil)
      (name "Name" #x08 (:name :data) nil)
      (byte "BytePrefix" #x0A () nil)
      (word "WordPrefix" #x0B () nil)
      (dword "DWordPrefix" #x0C () nil)
      (string "StringPrefix" #x0D () nil)
      (qword "QWordPrefix" #x0E () nil)
      (scope "Scope" #x10 (:name) :terms)
      (buffer "Buffer" #x11 (:term) :bytes)
      (package "Package" #x12 (:byte) :elements)
      (var-package "Package" #x13 (:term) :elements)
      (method "Method" #x14 (:name :byte) :terms)
      (external "External" #x15 (:name :byte :byte) nil)
      (local0 "Local0" #x60 () nil) (local1 "Local1" #x61 () nil) (local2 "Local2" #x62 () nil)
      (local3 "Local3" #x63 () nil) (local4 "Local4" #x64 () nil) (local5 "Local5" #x65 () nil)
      (local6 "Local6" #x66 () nil) (local7 "Local7" #x67 () nil)
      (arg0 "Arg0" #x68 () nil) (arg1 "Arg1" #x69 () nil) (arg2 "Arg2" #x6A () nil) (arg3 "Arg3" #x6B () nil)
      (arg4 "Arg4" #x6C () nil) (arg5 "Arg5" #x6D () nil) (arg6 "Arg6" #x6E () nil)
      (store "Store" #x70 (:term :super) nil)
      (ref-of "RefOf" #x71 (:super) nil)
      (add "Add" #x72 (:term :term :target) nil)
      (concatenate "Concatenate" #x73 (:term :term :target) nil)
      (subtract "Subtract" #x74 (:term :term :target) nil)
      (increment "Increment" #x75 (:super) nil)
      (decrement "Decrement" #x76 (:super) nil)
      (multiply "Multiply" #x77 (:term :term :target) nil)
      (divide "Divide" #x78 (:term :term :target :target) nil)
      (shift-left "ShiftLeft" #x79 (:term :term :target) nil)
      (shift-right "ShiftRight" #x7A (:term :term :target) nil)
      (and "And" #x7B (:term :term :target) nil)
      (nand "NAnd" #x7C (:term :term :target) nil)
      (or "Or" #x7D (:term :term :target) nil)
      (nor "NOr" #x7E (:term :term :target) nil)
      (xor "XOr" #x7F (:term :term :target) nil)
      (not "Not" #x80 (:term :target) nil)
      (find-set-left-bit "FindSetLeftBit" #x81 (:term :target) nil)
      (find-set-right-bit "FindSetRightBit" #x82 (:term :target) nil)
      (deref-of "DerefOf" #x83 (:term) nil)
      (concatenate-res-template "ConcatenateResTemplate" #x84 (:term :term :target) nil)
      (mod "Mod" #x85 (:term :term :target) nil)
      (notify "Notify" #x86 (:super :term) nil)
      (size-of "SizeOf" #x87 (:super) nil)
      (index "Index" #x88 (:term :term :target) nil)
      (match "Match" #x89 (:term :byte :term :byte :term :term) nil)
      (create-dword-field "CreateDWordField" #x8A (:term :term :name) nil)
      (create-word-field "CreateWordField" #x8B (:term :term :name) nil)
      (create-byte-field "CreateByteField" #x8C (:term :term :name) nil)
      (create-bit-field "CreateBitField" #x8D (:term :term :name) nil)
      (object-type "ObjectType" #x8E (:super) nil)
      (create-qword-field "CreateQWordField" #x8F (:term :term :name) nil)
      (land "LAnd" #x90 (:term :term) nil)
      (lor "LOr" #x91 (:term :term) nil)
      (lnot "LNot" #x92 (:term) nil)
      (lequal "LEqual" #x93 (:term :term) nil)
      (lgreater "LGreater" #x94 (:term :term) nil)
      (lless "LLess" #x95 (:term :term) nil)
      (to-buffer "ToBuffer" #x96 (:term :target) nil)
      (to-decimal-string "ToDecimalString" #x97 (:term :target) nil)
      (to-hex-string "ToHexString" #x98 (:term :target) nil)
      (to-integer "ToInteger" #x99 (:term :target) nil)
      (to-string "ToString" #x9C (:term :term :target) nil)
      (copy-object "CopyObject" #x9D (:term :simple) nil)
      (mid "Mid" #x9E (:term :term :term :target) nil)
      (continue "Continue" #x9F () nil)
      (if "If" #xA0 (:term) :terms)
      (else "Else" #xA1 () :terms)
      (while "While" #xA2 (:term) :terms)
      (noop "Noop" #xA3 () nil)
      (return "Return" #xA4 (:term) nil)
      (break "Break" #xA5 () nil)
      (break-point "BreakPoint" #xCC () nil)
      (ones "Ones" #xFF () nil)
      ;; after ExtOpPrefix
      (mutex "Mutex" #x101 (:name :byte) nil)
      (event "Event" #x102 (:name) nil)
      (cond-ref-of "CondRefOf" #x112 (:super :target) nil)
      (create-field "CreateField" #x113 (:term :term :term :name) nil)
      (load-table "LoadTable" #x11F (:term :term :term :term :term :term) nil)
      (load "Load" #x120 (:nref :target) nil)
      (stall "Stall" #x121 (:term) nil)
      (sleep "Sleep" #x122 (:term) nil)
      (acquire "Acquire" #x123 (:super :word) nil)
      (signal "Signal" #x124 (:super) nil)
      (wait "Wait" #x125 (:super :term) nil)
      (reset "Reset" #x126 (:super) nil)
      (release "Release" #x127 (:super) nil)
      (from-bcd "FromBCD" #x128 (:term :target) nil)
      (to-bcd "ToBCD" #x129 (:term :target) nil)
      (unload "Unload" #x12A (:super) nil)
      (revision "Revision" #x130 () nil)
      (debug "Debug" #x131 () nil)
      (fatal "Fatal" #x132 (:byte :dword :term) nil)
      (timer "Timer" #x133 () nil)
      (operation-region "OperationRegion" #x180 (:name :byte :term :term) nil)
      (field "Field" #x181 (:nref :byte) :fields)
      (device "Device" #x182 (:name) :terms)
      (processor "Processor" #x183 (:name :byte :dword :byte) :terms)
      (power-resource "PowerResource" #x184 (:name :byte :word) :terms)
      (thermal-zone "ThermalZone" #x185 (:name) :terms)
      (index-field "IndexField" #x186 (:nref :nref :byte) :fields)
      (bank-field "BankField" #x187 (:nref :nref :term :byte) :fields)
      (data-region "DataTableRegion" #x188 (:name :term :term :term) nil)))

  (defparameter *aml-arg-codes*
    '((:name . 1) (:nref . 2) (:byte . 3) (:word . 4) (:dword . 5) (:qword . 6) (:term . 7) (:super . 8)
      (:target . 9) (:data . 10) (:simple . 11)))
  (defparameter *aml-body-codes* '((nil . 0) (:terms . 1) (:fields . 2) (:bytes . 3) (:elements . 4)))

  (defun aml-op-info-value (op)
    "an opcode's operands and body packed: bits 0-3 the operand count, then 4 bits for each operand's code, bits
     40-42 the body's code, bit 43 set (a known opcode)"
    (let ((v (length (fourth op))))
      (loop for a in (fourth op) for k from 0
            do (setq v (logior v (ash (cdr (assoc a *aml-arg-codes*)) (+ 4 (* 4 k))))))
      (logior v (ash (cdr (assoc (fifth op) *aml-body-codes*)) 40) (ash 1 43)))))

(defconstant +arg-name+ 1)
(defconstant +arg-nref+ 2)
(defconstant +arg-byte+ 3)
(defconstant +arg-word+ 4)
(defconstant +arg-dword+ 5)
(defconstant +arg-qword+ 6)
(defconstant +arg-term+ 7)
(defconstant +arg-super+ 8)
(defconstant +arg-target+ 9)
(defconstant +arg-data+ 10)
(defconstant +arg-simple+ 11)
(defconstant +body-terms+ 1)
(defconstant +body-fields+ 2)
(defconstant +body-bytes+ 3)
(defconstant +body-elements+ 4)

;; the pseudo-opcodes of nodes that are no opcode of their own
(defconstant +k-nameref+ #x200)   ; a NameString in an operand: EA, LEN its bytes
(defconstant +k-call+ #x201)      ; a method invocation: the NameString, the arguments as children
(defconstant +k-raw+ #x202)       ; an operand's data: VAL, LEN its width in bytes
(defconstant +k-bytes+ #x203)     ; a ByteList: EA, LEN
(defconstant +k-restpl+ #x204)    ; a ByteList that is a resource template: the descriptors as children, VAL the end
                                  ; tag's checksum byte
(defconstant +k-res+ #x205)       ; a resource descriptor: EA, LEN
(defconstant +k-fnamed+ #x206)    ; NamedField: VAL its bits, EA its NameSeg (as a u32)
(defconstant +k-freserved+ #x207) ; ReservedField: VAL its bits
(defconstant +k-faccess+ #x208)   ; AccessField: VAL the type, plus the attribute << 8
(defconstant +k-fconnect+ #x209)  ; ConnectField: the NameString or the buffer as a child
(defconstant +k-fextaccess+ #x20A) ; ExtendedAccessField: VAL type | attribute << 8 | length << 16
(defconstant +k-nullname+ #x20B)  ; NullName as a Target
(defconstant +k-root+ #x20C)      ; a table's TermList

(defmacro define-aml-op-tables ()
  (let ((ops *aml-ops*))
    `(progn
       (defun aml-op-info (id)
         "the packed operands and body of opcode ID (AML-OP-INFO-VALUE), 0 for no opcode"
         (declare (type u32 id))
         (case id ,@(loop for op in ops collect `(,(third op) ,(aml-op-info-value op))) (t 0)))
       (defun aml-op-of-name (ea len)
         "the opcode whose form name is the LEN upper-case bytes at EA, or -1"
         (declare (type u32 ea len))
         (cond ,@(loop for op in ops
                       unless (member (first op) '(byte word dword qword string))
                         collect `((tok= ea len ,(symbol-name (first op))) ,(third op)))
               (t -1)))
       (defun put-op-form (id)
         (declare (type u32 id))
         (case id ,@(loop for op in ops collect `(,(third op) (host-write-string ,(format nil "~(~A~)" (first op)))))
               (t (put-hex id)))
         nil)
       (defun put-op-asl (id)
         (declare (type u32 id))
         (case id ,@(loop for op in ops collect `(,(third op) (host-write-string ,(second op))))
               (t (put-hex id)))
         nil))))

(define-aml-op-tables)

(defun op-nargs (info) (declare (type u64 info)) (ldb (byte 4 0) info))
(defun op-arg (info k) (declare (type u64 info) (type u32 k)) (ldb (byte 4 (+ 4 (* 4 k))) info))
(defun op-body (info) (declare (type u64 info)) (ldb (byte 3 40) info))
