;;;; state.lisp - AVM2 virtual machine state, tagged values, object model, exceptions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; ActionScript 3 Virtual Machine [AVM2] chapter 2:
;;;;
;;;;   tags, vals    65536-entry tagged array for locals, frame links, operand stack
;;;;   stags, svals  4096-entry tagged array for the scope stack (sc: next free)
;;;;   lp, fl, sp    current frame's local 0, link (8 slots), next operand stack slot
;;;;   depth         call nesting depth (0 = entry frame)
;;;;   pc, npc       current and next bytecode guest address
;;;;   cb, cend      start and end of current method body's bytecode
;;;;   abc           address of parsed ABC index (src/lib/abc.lisp)
;;;;   mth           address of current method_body_info record in ABC index
;;;;   cls           class record that owns the running method, or 0
;;;;   chain         scope chain record that the running method captured, or 0
;;;;   sb            first scope that the running frame pushed itself
;;;;   globals       guest address of global scope object record
;;;;   array-class   class record of the runtime Array builtin, or 0
;;;;   exc, xarg     pending exception/stop code and argument
;;;;   xtag, xval    thrown ActionScript exception value
;;;;   halt          +HALT-RUN+, +HALT-RETURN+, or +HALT-UNCAUGHT+

(in-package :isa.avm2)

(defstruct (avm2 (:conc-name avm2-) (:predicate avm2-state-p))
  (tags (make-array 65536 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (65536)))
  (vals (make-array 65536 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (65536)))
  (stags (make-array 4096 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (4096)))
  (svals (make-array 4096 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (4096)))
  (lp 0 :type (unsigned-byte 16))
  (sp 0 :type (unsigned-byte 16))
  (sc 0 :type (unsigned-byte 16))
  (fl 0 :type (unsigned-byte 16))
  (depth 0 :type (unsigned-byte 16))
  (pc 0 :type (unsigned-byte 32))
  (npc 0 :type (unsigned-byte 32))
  (cb 0 :type (unsigned-byte 32))
  (cend 0 :type (unsigned-byte 32))
  (abc 0 :type (unsigned-byte 32))
  (mth 0 :type (unsigned-byte 32))
  (cls 0 :type (unsigned-byte 32))
  (chain 0 :type (unsigned-byte 32))
  (sb 0 :type (unsigned-byte 16))
  (globals 0 :type (unsigned-byte 32))
  (array-class 0 :type (unsigned-byte 32))
  (exc 0 :type (unsigned-byte 8))
  (xarg 0 :type (unsigned-byte 32))
  (xtag 0 :type (unsigned-byte 8))
  (xval 0 :type (unsigned-byte 64))
  (halt 0 :type (unsigned-byte 8)))

;;; halt codes
(defconstant +halt-run+ 0)
(defconstant +halt-return+ 1)
(defconstant +halt-uncaught+ 2)

;;; exception codes
(defconstant +exc-none+ 0)
(defconstant +exc-illegal+ 1)
(defconstant +exc-unresolved+ 2)
(defconstant +exc-native+ 3)
(defconstant +exc-throw+ 4)
(defconstant +exc-type-error+ 5)
(defconstant +exc-ref-error+ 6)
(defconstant +exc-range-error+ 7)
(defconstant +exc-refused+ 8)

;;; value tags
(defconstant +t-undef+ 0)
(defconstant +t-null+ 1)
(defconstant +t-bool+ 2)
(defconstant +t-int+ 3)
(defconstant +t-uint+ 4)
(defconstant +t-num+ 5)
(defconstant +t-str+ 6)
(defconstant +t-obj+ 7)
(defconstant +t-arr+ 8)
(defconstant +t-ns+ 9)
(defconstant +t-cls+ 10)
(defconstant +t-fn+ 11)

;;; frame link slots (15 slots at fl)
(defconstant +link-pc+ 0)
(defconstant +link-lp+ 1)
(defconstant +link-fl+ 2)
(defconstant +link-sp+ 3)
(defconstant +link-sc+ 4)
(defconstant +link-cb+ 5)
(defconstant +link-cend+ 6)
(defconstant +link-mth+ 7)
(defconstant +link-abc+ 10)           ; the caller's ABC index
(defconstant +link-ctor+ 8)             ; the instance of a constructor frame, or 0
(defconstant +link-drop+ 9)            ; 1 if the caller discards the return value
(defconstant +link-cls+ 11)            ; the caller's owner class
(defconstant +link-chain+ 12)          ; the caller's captured scopes
(defconstant +link-sb+ 13)             ; the caller's own scope base
(defconstant +link-ret+ 14)            ; the callee's return type (a multiname index), 0 for any
(defconstant +link-dxns+ 15)            ; the callee's default XML namespace (an atom), or 0
(defconstant +link-slots+ 16)

;;; string record: +0 len u32, +4 hash u32, +8 atom u32, +12 utf8 bytes and a zero byte.
;;; The atom is the one interned record with the same bytes, or 0 before the first lookup:
;;; property keys are atoms, so two keys are the same name when their addresses are equal.
(defconstant +avm2-str-len+ 0)
(defconstant +avm2-str-hash+ 4)
(defconstant +avm2-str-atom+ 8)
(defconstant +avm2-str-data+ 12)
(defconstant +avm2-str-header+ 12)

;;; object record
(defconstant +avm2-obj-cls+ 0)          ; class record, or 0 for Object
(defconstant +avm2-obj-count+ 4)        ; entries used, deleted ones included
(defconstant +avm2-obj-cap+ 8)
(defconstant +avm2-obj-ents+ 12)
(defconstant +avm2-obj-slots+ 16)       ; trait slots, 16 bytes each: +0 tag u32, +8 val u64
(defconstant +avm2-obj-nslots+ 20)
(defconstant +avm2-obj-elems+ 24)       ; dense elements, 16 bytes each, as the slots
(defconstant +avm2-obj-dcap+ 28)
(defconstant +avm2-obj-length+ 32)      ; the length property of an indexed object
(defconstant +avm2-obj-index+ 36)       ; hash table of entry numbers plus one, or 0
(defconstant +avm2-obj-flags+ 40)       ; +OF-...+
(defconstant +avm2-obj-live+ 44)        ; entries that are not deleted
(defconstant +avm2-obj-proto+ 48)       ; prototype of an object made by a function, or 0
(defconstant +avm2-obj-data+ 52)        ; what a builtin class keeps, such as the node of an XML, or 0
(defconstant +avm2-obj-header+ 56)

(defconstant +of-indexed+ 1)            ; Array or Vector: decimal names are elements
(defconstant +of-sparse+ 2)             ; an element beyond the dense ones is in an entry
(defconstant +of-fixed+ 4)              ; a Vector of fixed length
(defconstant +of-xml+ 8)                ; an XML or an XMLList
(defconstant +of-name+ 16)              ; a QName or a Namespace

;;; property entry (16 bytes: +0 key u32, +4 tag u32, +8 val u64). The key is an atom, or the
;;; address of the key object of a Dictionary; 0 is a deleted entry. The tag word keeps the
;;; value's tag in bits 0-7, not-enumerable in bit 8 and the key object's tag in bits 16-23.
(defconstant +avm2-ent-key+ 0)
(defconstant +avm2-ent-tag+ 4)
(defconstant +avm2-ent-val+ 8)
(defconstant +avm2-ent-size+ 16)
(defconstant +ent-hidden+ 256)
(defconstant +t-hole+ 255)              ; the tag of a missing dense element

;;; runtime class record
(defconstant +avm2-cls-inst+ 0)         ; ABC instance_info addr (or 0 for HLE builtin)
(defconstant +avm2-cls-cinit+ 4)        ; ABC method index of cinit
(defconstant +avm2-cls-iinit+ 8)        ; ABC method index of iinit
(defconstant +avm2-cls-super+ 12)       ; multiname index of the superclass
(defconstant +avm2-cls-obj+ 16)         ; class static object record addr
(defconstant +avm2-cls-cinfo+ 20)       ; ABC class_info addr
(defconstant +avm2-cls-flags+ 24)       ; +CF-...+
(defconstant +avm2-cls-nat+ 28)         ; a builtin class: the table of its native members
(defconstant +avm2-cls-sup+ 32)         ; superclass record, or 0
(defconstant +avm2-cls-unit+ 36)        ; ABC index that holds the class
(defconstant +avm2-cls-chain+ 40)       ; scopes captured by newclass (a scope chain record)
(defconstant +avm2-cls-vt+ 44)          ; trait table of the instances (vtab.lisp)
(defconstant +avm2-cls-svt+ 48)         ; trait table of the class object
(defconstant +avm2-cls-name+ 52)        ; atom of the qualified name
(defconstant +avm2-cls-family+ 56)      ; the builtin class whose native methods it answers, or 0
(defconstant +avm2-cls-proto+ 60)       ; the prototype object, or 0
(defconstant +avm2-cls-param+ 64)       ; type parameter of a Vector class: a class record or type code
(defconstant +avm2-cls-next+ 68)        ; next parameterised class of the same Vector
(defconstant +avm2-cls-if0+ 72)         ; a builtin class: the records of the two interfaces it can name
(defconstant +avm2-cls-if1+ 76)
(defconstant +avm2-cls-schain+ 80)      ; the scopes that its static methods see: CHAIN without the class object
(defconstant +avm2-cls-header+ 96)

(defconstant +cf-cinit+ 1)              ; the static initialiser ran
(defconstant +cf-indexed+ 2)            ; instances have dense elements
(defconstant +cf-sealed+ 4)             ; instances take no dynamic properties
(defconstant +cf-interface+ 8)
(defconstant +cf-final+ 16)
(defconstant +cf-script+ 32)            ; the class of a script's global object
(defconstant +cf-shared+ 64)            ; a record that several builtin classes share

;;; scope chain record: +0 count u32, then 16 bytes per scope: +8 tag u32, +16 val u64
(defconstant +avm2-chain-header+ 8)
(defconstant +avm2-chain-ent+ 16)

(defisa avm2 :width 8 :endian :little :state avm2
  :doc "ActionScript 3 (AVM2 / ABC v46.16) bytecode")

(defexceptions avm2 :place (avm2-exc cpu) :record ((:address (avm2-xarg cpu) 32))
  :kinds ((:illegal +exc-illegal+) (:unresolved +exc-unresolved+)
          (:native +exc-native+) (:throw +exc-throw+)
          (:type-error +exc-type-error+) (:ref-error +exc-ref-error+)
          (:range-error +exc-range-error+) (:refused +exc-refused+)))

(defregs avm2
  (val :count 65536 :width 64 :role :gpr :slot avm2-vals :doc "frame slots and operand stack values")
  (tag :count 65536 :width 8 :slot avm2-tags :doc "frame slots and operand stack tags")
  (sval :count 4096 :width 64 :slot avm2-svals :doc "scope stack values")
  (stag :count 4096 :width 8 :slot avm2-stags :doc "scope stack tags")
  (lp :width 16 :slot avm2-lp)
  (sp :width 16 :slot avm2-sp)
  (sc :width 16 :slot avm2-sc)
  (fl :width 16 :slot avm2-fl)
  (depth :width 16 :slot avm2-depth)
  (cb :width 32 :slot avm2-cb)
  (cend :width 32 :slot avm2-cend)
  (abc :width 32 :slot avm2-abc)
  (mth :width 32 :slot avm2-mth)
  (globals :width 32 :slot avm2-globals))

(defcontrol avm2 :pc (avm2-pc cpu) :npc (avm2-npc cpu) :addr-width 32 :insn-bytes :variable :rel-base :npc)

(defmem avm2 :order :le :addr-width 32)

;;; heap, string, object and ECMA/AS3 coercion helpers

(defun avm2-alloc (cpu bytes)
  "BYTES of zeros for a record in the collected heap (src/lib/gcheap.lisp), 16-aligned -> their
   address, or 0. MEM-READ and MEM-WRITE, which are big-endian, use classes, trait tables and
   functions"
  (declare (type avm2 cpu) (ignore cpu) (type u32 bytes))
  (gch-alloc bytes gch-words-be))

(defun avm2-alloc-vals (cpu bytes)
  "AVM2-ALLOC for an object or for tagged values, which the guest's own little-endian MEM uses"
  (declare (type avm2 cpu) (ignore cpu) (type u32 bytes))
  (gch-alloc bytes gch-words))

(defun avm2-alloc-bytes (cpu bytes)
  "AVM2-ALLOC for a block that never holds the address of another one"
  (declare (type avm2 cpu) (ignore cpu) (type u32 bytes))
  (gch-alloc bytes gch-bytes))

(defun avm2-alloc-str (cpu len)
  "a string record with room for LEN bytes and a zero, not filled in -> its address, or 0"
  (declare (type avm2 cpu) (ignore cpu) (type u32 len))
  (if (> len #x3FFFFFFF) 0 (gch-alloc (+ +avm2-str-header+ len 1) gch-link)))

;;; ---- strings and atoms --------------------------------------------------

(declaim (type u32 *atom-tab* *atom-cap* *atom-n* *str-tmp* *lit-cache-tab* *atom-gen*))
(defparameter *atom-tab* 0)             ; open-addressed table of atom addresses
(defparameter *atom-cap* 0)             ; a power of two
(defparameter *atom-n* 0)
(defparameter *str-tmp* 0)              ; 256 bytes where a literal is spelled
(defconstant +avm2-lit-cache-cap+ 4096)
(defparameter *lit-cache-tab* 0)        ; *atom-tab* value for which *avm2-lit-cache* is valid
(defparameter *atom-gen* 1)             ; bumped on reset/sweep so multiname caches never hold stale atoms
(defparameter *avm2-lit-cache* (make-array +avm2-lit-cache-cap+ :element-type 'u32 :initial-element 0))

(defun avm2-lit-cache-clear ()
  (dotimes (i +avm2-lit-cache-cap+)
    (setf (aref *avm2-lit-cache* i) 0))
  (setq *lit-cache-tab* *atom-tab*)
  nil)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *avm2-lit-ids* (make-hash-table :test 'equal))
  (defvar *avm2-lit-next-id* 0)
  (defun avm2-lit-id (lit)
    (or (gethash lit *avm2-lit-ids*)
        (let ((id *avm2-lit-next-id*))
          (setq *avm2-lit-next-id* (+ id 1))
          (setf (gethash lit *avm2-lit-ids*) id)
          id))))

(defun avm2-atom-reset ()
  "forget the atoms, which belong to one heap"
  (setq *atom-tab* 0 *atom-cap* 0 *atom-n* 0 *str-tmp* 0 *lit-cache-tab* 0
        *atom-gen* (wrap 32 (+ *atom-gen* 1))
        *obj-ent-gen* (wrap 32 (+ *obj-ent-gen* 1)))
  (when (= *obj-ent-gen* 0) (setq *obj-ent-gen* 1))
  1)

(defun avm2-hash-bytes (ea len)
  "the FNV-1a hash of LEN bytes at EA"
  (declare (type u32 ea len))
  (let ((h 2166136261))
    (declare (type u32 h))
    (dotimes (i len)
      (setq h (wrap 32 (* (logxor h (mem-read 8 (wrap 32 (+ ea i)))) 16777619))))
    h))

(defun avm2-bytes-same (a b len)
  "1 if the LEN bytes at A and B are the same"
  (declare (type u32 a b len))
  (dotimes (i len 1)
    (unless (= (mem-read 8 (wrap 32 (+ a i))) (mem-read 8 (wrap 32 (+ b i))))
      (return 0))))

(defun avm2-atom-sweep ()
  "in a collection, after GCH-TRACE: drop the atoms that nothing else keeps"
  (setq *lit-cache-tab* 0
        *atom-gen* (wrap 32 (+ *atom-gen* 1))
        *obj-ent-gen* (wrap 32 (+ *obj-ent-gen* 1)))
  (when (= *obj-ent-gen* 0) (setq *obj-ent-gen* 1))
  (with-isa (avm2)
    (let ((mask (- *atom-cap* 1)) (i 0))
      (declare (type u32 mask i))
      (loop while (< i *atom-cap*) do
        (let ((s (mem 32 (+ *atom-tab* (* 4 i)))))
          (declare (type u32 s))
          (if (or (= s 0) (= (gch-live-p s) 1))
              (setq i (+ i 1))
              ;; close the gap with the later atoms of the same run, one of which can come to I
              (let ((gap i) (j i))
                (declare (type u32 gap j))
                (setq *atom-n* (- *atom-n* 1))
                (loop
                  (setq j (logand (+ j 1) mask))
                  (let ((r (mem 32 (+ *atom-tab* (* 4 j)))))
                    (declare (type u32 r))
                    (when (= r 0) (return))
                    (let ((home (logand (mem 32 (+ r +avm2-str-hash+)) mask)))
                      (declare (type u32 home))
                      (when (>= (logand (- j home) mask) (logand (- j gap) mask))
                        (set-mem 32 (+ *atom-tab* (* 4 gap)) r)
                        (setq gap j)))))
                (set-mem 32 (+ *atom-tab* (* 4 gap)) 0)))))))
  1)

(defun avm2-atom-slot (ea len h)
  "the table address that holds the atom of LEN bytes at EA with hash H, or its free place"
  (declare (type u32 ea len h))
  (with-isa (avm2)
    (let* ((mask (- *atom-cap* 1))
           (k (logand h mask)))
      (declare (type u32 mask k))
      (loop
        (let* ((at (wrap 32 (+ *atom-tab* (* 4 k))))
               (s (mem 32 at)))
          (declare (type u32 at s))
          (when (or (= s 0)
                    (and (= (mem 32 (+ s +avm2-str-hash+)) h)
                         (= (mem 32 (+ s +avm2-str-len+)) len)
                         (= (avm2-bytes-same (wrap 32 (+ s +avm2-str-data+)) ea len) 1)))
            (return at))
          (setq k (logand (+ k 1) mask)))))))

(defun avm2-atom-find (ea len)
  "the atom of LEN bytes at EA, or 0 if no name has these bytes"
  (declare (type u32 ea len))
  (if (= *atom-cap* 0)
      0
      (let ((at (avm2-atom-slot ea len (avm2-hash-bytes ea len))))
        (declare (type u32 at))
        (with-isa (avm2) (mem 32 at)))))

(defun avm2-atom-room (cpu)
  "make room for one more atom -> 1, or 0"
  (declare (type avm2 cpu))
  (when (and (> *atom-cap* 0) (< (* 2 *atom-n*) *atom-cap*))
    (return-from avm2-atom-room 1))
  (let* ((old *atom-tab*)
         (ocap *atom-cap*)
         (cap (if (= ocap 0) 8192 (wrap 32 (* 2 ocap))))
         (tab (avm2-alloc-bytes cpu (wrap 32 (* 4 cap)))))
    (declare (type u32 old ocap cap tab))
    (when (= tab 0) (return-from avm2-atom-room 0))
    (setq *atom-tab* tab *atom-cap* cap)
    (with-isa (avm2)
      (dotimes (i ocap)
        (let ((s (mem 32 (+ old (* 4 i)))))
          (declare (type u32 s))
          (when (/= s 0)
            (let ((at (avm2-atom-slot (wrap 32 (+ s +avm2-str-data+))
                                      (mem 32 (+ s +avm2-str-len+))
                                      (mem 32 (+ s +avm2-str-hash+)))))
              (declare (type u32 at))
              (set-mem 32 at s))))))
    1))

(defun avm2-make-str (cpu src len)
  (declare (type avm2 cpu) (type (unsigned-byte 32) src len))
  (let ((s (avm2-alloc-str cpu len)))
    (declare (type (unsigned-byte 32) s))
    (when (/= s 0)
      (with-isa (avm2)
        (set-mem 32 (+ s +avm2-str-len+) len)
        (let ((i 0))
          (declare (type (unsigned-byte 32) i))
          (loop while (<= (+ i 8) len) do
            (set-mem 64 (+ s +avm2-str-data+ i) (mem 64 (+ src i)))
            (setq i (+ i 8)))
          (loop while (< i len) do
            (set-mem 8 (+ s +avm2-str-data+ i) (mem 8 (+ src i)))
            (setq i (+ i 1))))
        (set-mem 8 (+ s +avm2-str-data+ len) 0)))
    s))

(defun avm2-atom (cpu s)
  "the atom of string record S, or 0 without room"
  (declare (type avm2 cpu) (type u32 s))
  (when (= s 0) (return-from avm2-atom 0))
  (with-isa (avm2)
    (let ((a (mem 32 (+ s +avm2-str-atom+))))
      (declare (type u32 a))
      (when (/= a 0) (return-from avm2-atom a))
      (when (= (avm2-atom-room cpu) 0) (return-from avm2-atom 0))
      (let* ((ea (wrap 32 (+ s +avm2-str-data+)))
             (len (mem 32 (+ s +avm2-str-len+)))
             (h (avm2-hash-bytes ea len))
             (at (avm2-atom-slot ea len h)))
        (declare (type u32 ea len h at))
        (setq a (mem 32 at))
        (when (= a 0)
          (setq a s *atom-n* (+ *atom-n* 1))
          (set-mem 32 at s)
          (set-mem 32 (+ s +avm2-str-hash+) h))
        (set-mem 32 (+ s +avm2-str-atom+) a)
        a))))

(defun avm2-atom-bytes (cpu ea len)
  "the atom of LEN bytes at EA, made if needed, or 0 without room"
  (declare (type avm2 cpu) (type u32 ea len))
  (let ((a (avm2-atom-find ea len)))
    (declare (type u32 a))
    (if (/= a 0) a (avm2-atom cpu (avm2-make-str cpu ea len)))))

(defun avm2-str-tmp (cpu)
  "the place where a literal is spelled, or 0 without room"
  (declare (type avm2 cpu))
  (when (= *str-tmp* 0) (setq *str-tmp* (avm2-alloc-bytes cpu 256)))
  *str-tmp*)

(defun avm2-lit-store (cpu id b len)
  "intern literal bytes at B (LEN bytes) and store in *AVM2-LIT-CACHE*[ID]"
  (declare (type avm2 cpu) (type u32 id b len))
  (let ((s (avm2-atom-bytes cpu b len)))
    (declare (type u32 s))
    (when (/= *atom-tab* 0)
      (when (/= *lit-cache-tab* *atom-tab*) (avm2-lit-cache-clear))
      (when (and (/= s 0) (< id +avm2-lit-cache-cap+))
        (setf (aref *avm2-lit-cache* id) s)))
    s))

(defmacro avm2-make-str-lit (cpu lit)
  "the atom of the literal LIT: no garbage, cached per *atom-tab*"
  (when (> (length lit) 255) (error "avm2-make-str-lit: ~S is too long" lit))
  (let ((b (gensym "B")) (c (gensym "CPU")) (s (gensym "S"))
        (id (avm2-lit-id lit))
        (codes (map 'list #'char-code lit)))
    (if (< id +avm2-lit-cache-cap+)
        `(let ((,c ,cpu))
           (let ((,s (if (and (/= *atom-tab* 0) (= *lit-cache-tab* *atom-tab*))
                         (aref *avm2-lit-cache* ,id)
                         0)))
             (declare (type u32 ,s))
             (if (/= ,s 0)
                 ,s
                 (let ((,b (avm2-str-tmp ,c)))
                   (declare (type u32 ,b))
                   (if (= ,b 0)
                       0
                       (progn
                         (with-isa (avm2)
                           ,@(loop for at from 0 below (length lit) by 4
                                   collect `(set-mem 32 (+ ,b ,at)
                                                     ,(loop for i from 0 below 4
                                                            sum (ash (or (nth (+ at i) codes) 0) (* 8 i))))))
                         (avm2-lit-store ,c ,id ,b ,(length lit))))))))
        `(let* ((,c ,cpu)
                (,b (avm2-str-tmp ,c)))
           (declare (type u32 ,b))
           (if (= ,b 0)
               0
               (progn
                 (with-isa (avm2)
                   ,@(loop for at from 0 below (length lit) by 4
                           collect `(set-mem 32 (+ ,b ,at)
                                             ,(loop for i from 0 below 4
                                                    sum (ash (or (nth (+ at i) codes) 0) (* 8 i))))))
                 (avm2-atom-bytes ,c ,b ,(length lit))))))))

(defun avm2-str-eq (a b)
  (declare (type (unsigned-byte 32) a b))
  (when (= a b) (return-from avm2-str-eq 1))
  (when (or (= a 0) (= b 0)) (return-from avm2-str-eq 0))
  (with-isa (avm2)
    (let ((la (mem 32 (+ a +avm2-str-len+)))
          (lb (mem 32 (+ b +avm2-str-len+)))
          (ta (mem 32 (+ a +avm2-str-atom+)))
          (tb (mem 32 (+ b +avm2-str-atom+))))
      (declare (type (unsigned-byte 32) la lb ta tb))
      (cond ((/= la lb) 0)
            ((and (/= ta 0) (/= tb 0)) (b2i (= ta tb)))
            (t (avm2-bytes-same (wrap 32 (+ a +avm2-str-data+))
                                (wrap 32 (+ b +avm2-str-data+)) la))))))

(defun avm2-bytes-index (ea len)
  "the array index that LEN bytes at EA spell in canonical decimal, or #xFFFFFFFF"
  (declare (type u32 ea len))
  (when (or (= len 0) (> len 10)) (return-from avm2-bytes-index #xFFFFFFFF))
  (when (and (> len 1) (= (mem-read 8 ea) 48)) (return-from avm2-bytes-index #xFFFFFFFF))
  (let ((v 0))
    (declare (type u64 v))
    (dotimes (i len)
      (let ((c (mem-read 8 (wrap 32 (+ ea i)))))
        (declare (type u32 c))
        (when (or (< c 48) (> c 57)) (return-from avm2-bytes-index #xFFFFFFFF))
        (setq v (wrap 64 (+ (* v 10) (- c 48))))))
    (if (>= v #xFFFFFFFF) #xFFFFFFFF (wrap 32 v))))

(defun avm2-index-str (cpu n)
  "a string record that spells the unsigned number N, or 0 without room"
  (declare (type avm2 cpu) (type u32 n))
  (let ((b (avm2-str-tmp cpu)) (at 12) (v n))
    (declare (type u32 b at v))
    (when (= b 0) (return-from avm2-index-str 0))
    (loop
      (setq at (- at 1))
      (mem-write 8 (+ b at) (+ 48 (mod v 10)))
      (setq v (floor v 10))
      (when (= v 0) (return)))
    (avm2-make-str cpu (wrap 32 (+ b at)) (- 12 at))))

(defun avm2-index-atom (cpu n)
  "the atom that spells the unsigned number N, or 0 without room"
  (declare (type avm2 cpu) (type u32 n))
  (let ((b (avm2-str-tmp cpu)) (at 12) (v n))
    (declare (type u32 b at v))
    (when (= b 0) (return-from avm2-index-atom 0))
    (loop
      (setq at (- at 1))
      (mem-write 8 (+ b at) (+ 48 (mod v 10)))
      (setq v (floor v 10))
      (when (= v 0) (return)))
    (avm2-atom-bytes cpu (wrap 32 (+ b at)) (- 12 at))))

;;; ---- objects ------------------------------------------------------------

(defun avm2-copy (dst src n)
  "copy N bytes, a multiple of 8, from SRC to DST"
  (declare (type u32 dst src n))
  (dotimes (k (ash n -3))
    (mem-write 64 (wrap 32 (+ dst (* 8 k))) (mem-read 64 (wrap 32 (+ src (* 8 k)))))))

(defun avm2-make-obj (cpu cls cap)
  "a new instance of class record CLS with room for CAP properties -> its address, or 0"
  (declare (type avm2 cpu) (type (unsigned-byte 32) cls cap))
  (let ((o (avm2-alloc-vals cpu +avm2-obj-header+)))
    (declare (type u32 o))
    (when (= o 0) (return-from avm2-make-obj 0))
    (with-isa (avm2)
      (set-mem 32 (+ o +avm2-obj-cls+) cls)
      (when (> cap 8)
        (let ((e (avm2-alloc-vals cpu (wrap 32 (* cap +avm2-ent-size+)))))
          (declare (type u32 e))
          (when (= e 0) (return-from avm2-make-obj 0))
          (set-mem 32 (+ o +avm2-obj-cap+) cap)
          (set-mem 32 (+ o +avm2-obj-ents+) e)))
      (when (/= cls 0)
        (when (/= (logand (mem-read 32 (+ cls +avm2-cls-flags+)) +cf-indexed+) 0)
          (set-mem 32 (+ o +avm2-obj-flags+) +of-indexed+))
        (let ((vt (mem-read 32 (+ cls +avm2-cls-vt+))))
          (declare (type u32 vt))
          (when (and (/= vt 0) (= (avm2-vt-fill-slots cpu vt o) 0))
            (return-from avm2-make-obj 0)))))
    o))

(defun avm2-obj-reindex (cpu o cap)
  "drop the deleted entries of O, give it room for CAP entries and hash them -> 1, or 0"
  (declare (type avm2 cpu) (type u32 o cap))
  (with-isa (avm2)
    (let* ((cnt (mem 32 (+ o +avm2-obj-count+)))
           (ents (mem 32 (+ o +avm2-obj-ents+)))
           (new ents)
           (n 0))
      (declare (type u32 cnt ents new n))
      (when (/= cap (mem 32 (+ o +avm2-obj-cap+)))
        (setq new (avm2-alloc-vals cpu (wrap 32 (* cap +avm2-ent-size+))))
        (when (= new 0) (return-from avm2-obj-reindex 0)))
      (dotimes (i cnt)
        (let ((e (+ ents (* i +avm2-ent-size+))))
          (declare (type u32 e))
          (when (/= (mem 32 (+ e +avm2-ent-key+)) 0)
            (let ((d (+ new (* n +avm2-ent-size+))))
              (declare (type u32 d))
              (when (/= d e) (avm2-copy d e +avm2-ent-size+)))
            (setq n (+ n 1)))))
      (set-mem 32 (+ o +avm2-obj-count+) n)
      (set-mem 32 (+ o +avm2-obj-live+) n)
      (set-mem 32 (+ o +avm2-obj-ents+) new)
      (if (<= cap 8)
          (set-mem 32 (+ o +avm2-obj-index+) 0)
          (let* ((size (* 2 cap))
                 (tab (if (= cap (mem 32 (+ o +avm2-obj-cap+)))
                          (mem 32 (+ o +avm2-obj-index+))
                          0)))
            (declare (type u32 size tab))
            (if (/= tab 0)
                (dotimes (i size) (set-mem 32 (+ tab (* 4 i)) 0))
                (setq tab (avm2-alloc-bytes cpu (wrap 32 (* 4 size)))))
            (when (= tab 0) (return-from avm2-obj-reindex 0))
            (set-mem 32 (+ o +avm2-obj-index+) tab)
            (dotimes (i n)
              (let ((k (logand (avm2-key-hash (mem 32 (+ new (* i +avm2-ent-size+) +avm2-ent-key+)))
                               (- size 1))))
                (declare (type u32 k))
                (loop while (/= (mem 32 (+ tab (* 4 k))) 0) do
                  (setq k (logand (+ k 1) (- size 1))))
                (set-mem 32 (+ tab (* 4 k)) (+ i 1))))))
      (set-mem 32 (+ o +avm2-obj-cap+) cap)
      (setq *obj-ent-gen* (wrap 32 (+ *obj-ent-gen* 1)))
      (when (= *obj-ent-gen* 0) (setq *obj-ent-gen* 1))
      1)))

(defconstant +obj-ent-c-cap+ 4096)
(defconstant +obj-ent-c-mask+ (- +obj-ent-c-cap+ 1))
(declaim (type u32 *obj-ent-gen*)
         (type (simple-array u32 (#.+obj-ent-c-cap+)) *obj-ent-c-gen* *obj-ent-c-e*)
         (type (simple-array u64 (#.+obj-ent-c-cap+)) *obj-ent-c-ok*))
(defparameter *obj-ent-gen* 1)
(defparameter *obj-ent-c-gen* (make-array +obj-ent-c-cap+ :element-type 'u32 :initial-element 0))
(defparameter *obj-ent-c-ok* (make-array +obj-ent-c-cap+ :element-type 'u64 :initial-element 0))
(defparameter *obj-ent-c-e* (make-array +obj-ent-c-cap+ :element-type 'u32 :initial-element 0))

(defun avm2-key-hash (key)
  "the hash of a key address"
  (declare (type u32 key))
  (let ((h (wrap 32 (* key 2654435769))))
    (declare (type u32 h))
    (logxor h (ash h -15))))

(defun avm2-obj-ent-slow (o key ok ch)
  "slow path of AVM2-OBJ-ENT: probe O for KEY and populate cache slot CH (positive or negative)"
  (declare (type u32 o key ch) (type u64 ok))
  (with-isa (avm2)
    (let ((cnt (mem 32 (+ o +avm2-obj-count+)))
          (found 0))
      (declare (type u32 cnt found))
      (when (/= cnt 0)
        (let ((ents (mem 32 (+ o +avm2-obj-ents+)))
              (tab (mem 32 (+ o +avm2-obj-index+))))
          (declare (type u32 ents tab))
          (if (= tab 0)
              (dotimes (i cnt)
                (let ((e (+ ents (* i +avm2-ent-size+))))
                  (declare (type u32 e))
                  (when (= (mem 32 (+ e +avm2-ent-key+)) key)
                    (setq found e)
                    (return))))
              (let* ((mask (- (* 2 (mem 32 (+ o +avm2-obj-cap+))) 1))
                     (k (logand (avm2-key-hash key) mask)))
                (declare (type u32 mask k))
                (loop
                  (let ((i (mem 32 (+ tab (* 4 k)))))
                    (declare (type u32 i))
                    (when (= i 0) (return))
                    (let ((e (+ ents (* (- i 1) +avm2-ent-size+))))
                      (declare (type u32 e))
                      (when (= (mem 32 (+ e +avm2-ent-key+)) key)
                        (setq found e)
                        (return))))
                  (setq k (logand (+ k 1) mask)))))))
      (setf (aref *obj-ent-c-gen* ch) *obj-ent-gen*
            (aref *obj-ent-c-ok* ch) ok
            (aref *obj-ent-c-e* ch) found)
      found)))

(defun avm2-obj-ent (o key)
  "the entry address of KEY (an atom or a key object) on O, or 0"
  (declare (type u32 o key))
  (when (or (= o 0) (= key 0)) (return-from avm2-obj-ent 0))
  (let* ((ok (logior (ash (wrap 64 o) 32) (wrap 64 key)))
         (ch (logand (avm2-key-hash (logxor o (wrap 32 (ash key 1)))) +obj-ent-c-mask+)))
    (declare (type u64 ok) (type u32 ch))
    (when (and (= (aref *obj-ent-c-gen* ch) *obj-ent-gen*)
               (= (aref *obj-ent-c-ok* ch) ok))
      (return-from avm2-obj-ent (aref *obj-ent-c-e* ch)))
    (avm2-obj-ent-slow o key ok ch)))

(defun avm2-ent-add (cpu o key tagword val)
  "append the entry KEY to O, which has none -> 1, or 0 without room"
  (declare (type avm2 cpu) (type u32 o key tagword) (type u64 val))
  (when (or (= o 0) (= key 0)) (return-from avm2-ent-add 0))
  (with-isa (avm2)
    (let ((cnt (mem 32 (+ o +avm2-obj-count+)))
          (cap (mem 32 (+ o +avm2-obj-cap+)))
          (live (mem 32 (+ o +avm2-obj-live+))))
      (declare (type u32 cnt cap live))
      (when (or (>= cnt cap)
                (and (> cap 8) (= (mem 32 (+ o +avm2-obj-index+)) 0)))
        ;; the index masks with twice the capacity, so past 8 it is a power of two
        (let ((ncap (cond ((= cap 0) 4) ((= cap 4) 8)
                          ((and (> cap 8) (< (* 2 live) cap) (= (logand cap (- cap 1)) 0)) cap)
                          (t (let ((p 16))
                               (declare (type u32 p))
                               (loop while (<= p (max cnt (if (>= cnt cap) cap 0))) do (setq p (* 2 p)))
                               p)))))
          (declare (type u32 ncap))
          (when (= (avm2-obj-reindex cpu o ncap) 0) (return-from avm2-ent-add 0))
          (setq cnt (mem 32 (+ o +avm2-obj-count+)) cap ncap)))
      (let ((e (+ (mem 32 (+ o +avm2-obj-ents+)) (* cnt +avm2-ent-size+)))
            (tab (mem 32 (+ o +avm2-obj-index+))))
        (declare (type u32 e tab))
        (set-mem 32 (+ e +avm2-ent-key+) key)
        (set-mem 32 (+ e +avm2-ent-tag+) tagword)
        (set-mem 64 (+ e +avm2-ent-val+) val)
        (let* ((ok (logior (ash (wrap 64 o) 32) (wrap 64 key)))
               (ch (logand (avm2-key-hash (logxor o (wrap 32 (ash key 1)))) +obj-ent-c-mask+)))
          (declare (type u64 ok) (type u32 ch))
          (setf (aref *obj-ent-c-gen* ch) *obj-ent-gen*
                (aref *obj-ent-c-ok* ch) ok
                (aref *obj-ent-c-e* ch) e))
        (when (/= tab 0)
          (let* ((mask (- (* 2 cap) 1))
                 (k (logand (avm2-key-hash key) mask)))
            (declare (type u32 mask k))
            (loop while (/= (mem 32 (+ tab (* 4 k))) 0) do (setq k (logand (+ k 1) mask)))
            (set-mem 32 (+ tab (* 4 k)) (+ cnt 1)))))
      (set-mem 32 (+ o +avm2-obj-count+) (+ cnt 1))
      (set-mem 32 (+ o +avm2-obj-live+) (+ (mem 32 (+ o +avm2-obj-live+)) 1))
      1)))

(defun avm2-ent-del (o key)
  "delete the entry KEY of O -> 1, or 0 if it has none"
  (declare (type u32 o key))
  (let ((e (avm2-obj-ent o key)))
    (declare (type u32 e))
    (if (= e 0)
        0
        (with-isa (avm2)
          ;; the index still names the entry, whose key now matches nothing
          (set-mem 32 (+ e +avm2-ent-key+) 0)
          (set-mem 32 (+ e +avm2-ent-tag+) 0)
          (set-mem 64 (+ e +avm2-ent-val+) 0)
          (set-mem 32 (+ o +avm2-obj-live+) (- (mem 32 (+ o +avm2-obj-live+)) 1))
          (let* ((ok (logior (ash (wrap 64 o) 32) (wrap 64 key)))
                 (ch (logand (avm2-key-hash (logxor o (wrap 32 (ash key 1)))) +obj-ent-c-mask+)))
            (declare (type u64 ok) (type u32 ch))
            (when (= (aref *obj-ent-c-ok* ch) ok)
              (setf (aref *obj-ent-c-gen* ch) 0)))
          1))))

(declaim (type (unsigned-byte 8) *avm2-res-tag*) (type (unsigned-byte 64) *avm2-res-val*))
(defparameter *avm2-res-tag* 0)
(defparameter *avm2-res-val* 0)

(defun avm2-res-at (e)
  "read the tagged value at E, a slot or a dense element, into *AVM2-RES-...* -> 1"
  (declare (type u32 e))
  (with-isa (avm2)
    (setq *avm2-res-tag* (wrap 8 (mem 32 e))
          *avm2-res-val* (mem 64 (+ e 8))))
  1)

(defun avm2-obj-indexed (o)
  "1 if O is an Array or a Vector"
  (declare (type u32 o))
  (if (= o 0) 0 (with-isa (avm2) (logand (mem 32 (+ o +avm2-obj-flags+)) +of-indexed+))))

(defun avm2-elem-get (cpu o i)
  "read element I of the indexed object O into *AVM2-RES-...* -> 1, or 0 for a hole"
  (declare (type avm2 cpu) (type u32 o i))
  (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0)
  (with-isa (avm2)
    (if (< i (mem 32 (+ o +avm2-obj-dcap+)))
        (let ((e (+ (mem 32 (+ o +avm2-obj-elems+)) (* 16 i))))
          (declare (type u32 e))
          (if (= (mem 32 e) +t-hole+) 0 (avm2-res-at e)))
        (if (= (logand (mem 32 (+ o +avm2-obj-flags+)) +of-sparse+) 0)
            0
            (let ((e (avm2-obj-ent o (avm2-index-atom cpu i))))
              (declare (type u32 e))
              (if (= e 0) 0
                  (progn (setq *avm2-res-tag* (wrap 8 (mem 32 (+ e +avm2-ent-tag+)))
                               *avm2-res-val* (mem 64 (+ e +avm2-ent-val+)))
                         1)))))))

(defun avm2-elem-room (cpu o n)
  "give the indexed object O room for N dense elements -> 1, or 0"
  (declare (type avm2 cpu) (type u32 o n))
  (with-isa (avm2)
    (let ((cap (mem 32 (+ o +avm2-obj-dcap+))))
      (declare (type u32 cap))
      (when (<= n cap) (return-from avm2-elem-room 1))
      (when (> n #x01000000) (return-from avm2-elem-room 0))
      (let* ((ncap (max 8 n (* 2 cap)))
             (new (avm2-alloc-vals cpu (wrap 32 (* 16 ncap))))
             (old (mem 32 (+ o +avm2-obj-elems+))))
        (declare (type u32 ncap new old))
        (when (= new 0) (return-from avm2-elem-room 0))
        (avm2-copy new old (wrap 32 (* 16 cap)))
        (let ((i cap))
          (declare (type u32 i))
          (loop while (< i ncap) do
            (set-mem 32 (+ new (* 16 i)) +t-hole+)
            (setq i (+ i 1))))
        (set-mem 32 (+ o +avm2-obj-elems+) new)
        (set-mem 32 (+ o +avm2-obj-dcap+) ncap)
        ;; sparse elements that the dense ones now cover move there
        (when (/= (logand (mem 32 (+ o +avm2-obj-flags+)) +of-sparse+) 0)
          (dotimes (k (mem 32 (+ o +avm2-obj-count+)))
            (let* ((e (+ (mem 32 (+ o +avm2-obj-ents+)) (* k +avm2-ent-size+)))
                   (key (mem 32 (+ e +avm2-ent-key+))))
              (declare (type u32 e key))
              (when (and (/= key 0) (= (logand (mem 32 (+ e +avm2-ent-tag+)) #xFF0000) 0))
                (let ((i (avm2-bytes-index (wrap 32 (+ key +avm2-str-data+))
                                           (mem 32 (+ key +avm2-str-len+)))))
                  (declare (type u32 i))
                  (when (< i ncap)
                    (set-mem 32 (+ new (* 16 i)) (logand (mem 32 (+ e +avm2-ent-tag+)) #xFF))
                    (set-mem 64 (+ new (* 16 i) 8) (mem 64 (+ e +avm2-ent-val+)))
                    (avm2-ent-del o key)))))))
        1))))

(defun avm2-elem-set (cpu o i tag val)
  "set element I of the indexed object O -> 1, or 0 without room"
  (declare (type avm2 cpu) (type u32 o i) (type u8 tag) (type u64 val))
  (with-isa (avm2)
    (let ((cap (mem 32 (+ o +avm2-obj-dcap+)))
          (len (mem 32 (+ o +avm2-obj-length+))))
      (declare (type u32 cap len))
      (cond
        ((or (< i cap) (<= i (+ 1024 (* 2 len))))
         (when (= (avm2-elem-room cpu o (+ i 1)) 0) (return-from avm2-elem-set 0))
         (let ((e (+ (mem 32 (+ o +avm2-obj-elems+)) (* 16 i))))
           (declare (type u32 e))
           (set-mem 32 e tag)
           (set-mem 64 (+ e 8) val)))
        (t
         (set-mem 32 (+ o +avm2-obj-flags+)
                  (logior (mem 32 (+ o +avm2-obj-flags+)) +of-sparse+))
         (when (= (avm2-ent-put cpu o (avm2-index-atom cpu i) tag val) 0)
           (return-from avm2-elem-set 0))))
      (when (>= i len) (set-mem 32 (+ o +avm2-obj-length+) (+ i 1)))
      1)))

(defun avm2-ent-put (cpu o key tagword val)
  "set or add the entry KEY of O -> 1, or 0 without room"
  (declare (type avm2 cpu) (type u32 o key tagword) (type u64 val))
  (let ((e (avm2-obj-ent o key)))
    (declare (type u32 e))
    (if (= e 0)
        (avm2-ent-add cpu o key tagword val)
        (with-isa (avm2)
          (set-mem 32 (+ e +avm2-ent-tag+) tagword)
          (set-mem 64 (+ e +avm2-ent-val+) val)
          1))))

(defun avm2-set-length (cpu o n)
  "set the length of the indexed object O, deleting the elements past it -> 1, or 0"
  (declare (type avm2 cpu) (type u32 o n))
  (with-isa (avm2)
    (let ((len (mem 32 (+ o +avm2-obj-length+)))
          (cap (mem 32 (+ o +avm2-obj-dcap+)))
          (elems (mem 32 (+ o +avm2-obj-elems+)))
          (i n))
      (declare (type u32 len cap elems i))
      (loop while (and (< i len) (< i cap)) do
        (set-mem 32 (+ elems (* 16 i)) +t-hole+)
        (setq i (+ i 1)))
      (when (/= (logand (mem 32 (+ o +avm2-obj-flags+)) +of-sparse+) 0)
        (dotimes (k (mem 32 (+ o +avm2-obj-count+)))
          (let* ((e (+ (mem 32 (+ o +avm2-obj-ents+)) (* k +avm2-ent-size+)))
                 (key (mem 32 (+ e +avm2-ent-key+))))
            (declare (type u32 e key))
            (when (and (/= key 0) (= (logand (mem 32 (+ e +avm2-ent-tag+)) #xFF0000) 0))
              (let ((x (avm2-bytes-index (wrap 32 (+ key +avm2-str-data+))
                                         (mem 32 (+ key +avm2-str-len+)))))
                (declare (type u32 x))
                (when (and (/= x #xFFFFFFFF) (>= x n)) (avm2-ent-del o key)))))))
      (set-mem 32 (+ o +avm2-obj-length+) n)))
  1)

(defun avm2-obj-get-bytes (cpu obj ea len)
  "read the property of OBJ whose name is LEN bytes at EA, a native name, which has no
   namespace -> 1 with *AVM2-RES-...*, or 0"
  (declare (type avm2 cpu) (type u32 obj ea len))
  (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0)
  (when (= obj 0) (return-from avm2-obj-get-bytes 0))
  (when (= (avm2-obj-indexed obj) 1)
    (let ((i (avm2-bytes-index ea len)))
      (declare (type u32 i))
      (when (/= i #xFFFFFFFF) (return-from avm2-obj-get-bytes (avm2-elem-get cpu obj i)))))
  (let ((atom (avm2-atom-find ea len)))
    (declare (type u32 atom))
    (when (= atom 0) (return-from avm2-obj-get-bytes 0))
    (let ((e (avm2-obj-ent obj atom)))
      (declare (type u32 e))
      (if (= e 0)
          0
          (with-isa (avm2)
            (setq *avm2-res-tag* (wrap 8 (mem 32 (+ e +avm2-ent-tag+)))
                  *avm2-res-val* (mem 64 (+ e +avm2-ent-val+)))
            1)))))

(defun avm2-obj-get (cpu obj key-str)
  "read the property of OBJ named by the string KEY-STR -> 1 with *AVM2-RES-...*, or 0"
  (declare (type avm2 cpu) (type (unsigned-byte 32) obj key-str))
  (when (or (= obj 0) (= key-str 0)) (return-from avm2-obj-get 0))
  (with-isa (avm2)
    (let ((a (mem 32 (+ key-str +avm2-str-atom+))))
      (declare (type u32 a))
      (if (and (/= a 0) (= (avm2-obj-indexed obj) 0))
          (let ((e (avm2-obj-ent obj a)))
            (declare (type u32 e))
            (if (= e 0)
                (progn (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0) 0)
                (progn (setq *avm2-res-tag* (wrap 8 (mem 32 (+ e +avm2-ent-tag+)))
                             *avm2-res-val* (mem 64 (+ e +avm2-ent-val+)))
                       1)))
          (avm2-obj-get-bytes cpu obj (wrap 32 (+ key-str +avm2-str-data+))
                              (mem 32 (+ key-str +avm2-str-len+)))))))

(defun avm2-obj-set (cpu obj key-str tag val)
  "set the property of OBJ named by the string KEY-STR -> 1, or 0 without room"
  (declare (type avm2 cpu) (type (unsigned-byte 32) obj key-str)
           (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (when (or (= obj 0) (= key-str 0)) (return-from avm2-obj-set 0))
  (with-isa (avm2)
    (when (= (avm2-obj-indexed obj) 1)
      (let ((i (avm2-bytes-index (wrap 32 (+ key-str +avm2-str-data+))
                                 (mem 32 (+ key-str +avm2-str-len+)))))
        (declare (type u32 i))
        (when (/= i #xFFFFFFFF) (return-from avm2-obj-set (avm2-elem-set cpu obj i tag val)))))
    (let ((atom (avm2-atom cpu key-str)))
      (declare (type u32 atom))
      (when (= atom 0) (return-from avm2-obj-set 0))
      ;; a native property of a builtin class is not one that for-in visits
      (let ((e (avm2-obj-ent obj atom)))
        (declare (type u32 e))
        (if (/= e 0)
            (progn
              (set-mem 32 (+ e +avm2-ent-tag+) (logior tag (logand (mem 32 (+ e +avm2-ent-tag+)) +ent-hidden+)))
              (set-mem 64 (+ e +avm2-ent-val+) val)
              1)
            (avm2-ent-add cpu obj atom
                          (if (or (= (mem 32 (+ obj +avm2-obj-cls+)) 0)
                                  (<= 48 (mem 8 (+ atom +avm2-str-data+)) 57))
                              tag
                              (logior tag +ent-hidden+))
                          val))))))

(defun avm2-obj-del (cpu obj ea len)
  "delete the property of OBJ whose name is LEN bytes at EA -> 1, or 0 if it has none"
  (declare (type avm2 cpu) (type u32 obj ea len))
  (when (= obj 0) (return-from avm2-obj-del 0))
  (with-isa (avm2)
    (when (= (avm2-obj-indexed obj) 1)
      (let ((i (avm2-bytes-index ea len)))
        (declare (type u32 i))
        (when (< i (mem 32 (+ obj +avm2-obj-dcap+)))
          (let ((e (+ (mem 32 (+ obj +avm2-obj-elems+)) (* 16 i))))
            (declare (type u32 e))
            (when (= (mem 32 e) +t-hole+) (return-from avm2-obj-del 0))
            (set-mem 32 e +t-hole+)
            (return-from avm2-obj-del 1)))))
    (avm2-ent-del obj (avm2-atom-find ea len))))

(defun avm2-obj-set-slot (cpu o slot tag val)
  "set slot SLOT, from 1, of object O to (TAG, VAL) -> 1, or 0"
  (declare (type avm2 cpu) (type (unsigned-byte 32) o slot)
           (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (when (or (= o 0) (= slot 0) (> slot 65536)) (return-from avm2-obj-set-slot 0))
  (with-isa (avm2)
    (when (= (avm2-obj-slot-room cpu o slot) 0) (return-from avm2-obj-set-slot 0))
    (let ((e (+ (mem 32 (+ o +avm2-obj-slots+)) (* 16 (- slot 1)))))
      (declare (type (unsigned-byte 32) e))
      (set-mem 32 e tag)
      (set-mem 64 (+ e 8) val)))
  1)

(defun avm2-obj-slot-room (cpu o n)
  "give O at least N slots -> 1, or 0 without room"
  (declare (type avm2 cpu) (type u32 o n))
  (with-isa (avm2)
    (let ((have (mem 32 (+ o +avm2-obj-nslots+))))
      (declare (type u32 have))
      (when (>= have n) (return-from avm2-obj-slot-room 1))
      (let ((new (avm2-alloc-vals cpu (wrap 32 (* 16 (max n 4))))))
        (declare (type u32 new))
        (when (= new 0) (return-from avm2-obj-slot-room 0))
        (avm2-copy new (mem 32 (+ o +avm2-obj-slots+)) (wrap 32 (* 16 have)))
        (set-mem 32 (+ o +avm2-obj-slots+) new)
        (set-mem 32 (+ o +avm2-obj-nslots+) (max n 4))
        1))))

(defun avm2-obj-slot (o slot)
  "read slot SLOT, from 1, of O into *AVM2-RES-...* -> 1, or 0"
  (declare (type u32 o slot))
  (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0)
  (with-isa (avm2)
    (if (or (= o 0) (= slot 0) (> slot (mem 32 (+ o +avm2-obj-nslots+))))
        0
        (avm2-res-at (wrap 32 (+ (mem 32 (+ o +avm2-obj-slots+)) (* 16 (- slot 1))))))))

;;; ---- ABC classes ------------------------------------------------------

(defun avm2-new-class (cpu cidx)
  "a new class record of ABC class CIDX -> its address, or 0"
  (declare (type avm2 cpu) (type u32 cidx))
  (let* ((abc (avm2-abc cpu))
         ;; the ABC index words are read with MEM-READ, as rt-start reads
         ;; them: the ISA accessor's byte order is not the index's
         (inst (+ (mem-read 32 (+ abc abc-ix-insts)) (* cidx abc-inst-size)))
         (cinfo (+ (mem-read 32 (+ abc abc-ix-classes)) (* cidx abc-cls-size)))
         (rec (avm2-alloc cpu +avm2-cls-header+)))
    (declare (type u32 abc inst cinfo rec))
    (when (/= rec 0)
      (mem-write 32 (+ rec +avm2-cls-inst+) inst)
      (mem-write 32 (+ rec +avm2-cls-cinfo+) cinfo)
      (mem-write 32 (+ rec +avm2-cls-cinit+) (mem-read 32 (+ cinfo abc-c-init)))
      (mem-write 32 (+ rec +avm2-cls-iinit+) (mem-read 32 (+ inst abc-i-init)))
      (mem-write 32 (+ rec +avm2-cls-super+) (mem-read 32 (+ inst abc-i-super)))
      (mem-write 32 (+ rec +avm2-cls-unit+) abc)
      (let ((f (mem-read 32 (+ inst abc-i-flags))))
        (declare (type u32 f))
        (mem-write 32 (+ rec +avm2-cls-flags+)
                   (logior (if (/= (logand f 1) 0) +cf-sealed+ 0)
                           (if (/= (logand f 2) 0) +cf-final+ 0)
                           (if (/= (logand f 4) 0) +cf-interface+ 0)))))
    rec))

;;; ---- ABC traits -------------------------------------------------------

(defparameter *tr-kind* 0)
(defparameter *tr-method* 0)
(defparameter *tr-slot* 0)
(defparameter *tr-disp* 0)
(defparameter *tr-name* 0)
(defparameter *tr-vindex* 0)
(defparameter *tr-vkind* 0)
(defparameter *tr-type* 0)
(defparameter *tr-meta* 0)              ; the place of the metadata count, or 0
(declaim (type u32 *tr-kind* *tr-method* *tr-slot* *tr-disp*
               *tr-name* *tr-vindex* *tr-vkind* *tr-type* *tr-meta*))

(defun avm2-trait-next (p end)
  "read the trait at P (the ABC ends at END) into the *TR-* variables
   -> the position after it, or 0"
  (declare (type u32 p end))
  (setq *tr-kind* 0 *tr-method* 0 *tr-slot* 0 *tr-disp* 0 *tr-vindex* 0 *tr-vkind* 0 *tr-type* 0 *tr-meta* 0)
  (setq *tr-name* (abc-u30-at p end))
  (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
  (setq p *abc-pos*)
  (let ((kb (mem-read 8 p)))
    (declare (type u32 kb))
    (setq p (+ p 1))
    (let ((kind (logand kb 15))
          (attrs (ash kb -4)))
      (declare (type u32 kind attrs))
      (setq *tr-kind* kind)
      (cond ((or (= kind 1) (= kind 2) (= kind 3) (= kind 4) (= kind 5))
             (setq *tr-disp* (abc-u30-at p end))
             (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
             (setq p *abc-pos*)
             (setq *tr-method* (abc-u30-at p end))
             (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
             (setq p *abc-pos*))
            ((or (= kind 0) (= kind 6))
             (setq *tr-slot* (abc-u30-at p end))
             (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
             (setq p *abc-pos*)
             (setq *tr-type* (abc-u30-at p end))
             (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
             (setq p *abc-pos*)
             (setq *tr-vindex* (abc-u30-at p end))
             (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
             (setq p *abc-pos*)
             (when (/= *tr-vindex* 0)
               (setq *tr-vkind* (mem-read 8 p))
               (setq p (+ p 1))))
            (t (return-from avm2-trait-next 0)))
      (when (/= (logand attrs 4) 0)
        (setq *tr-meta* p)
        (let ((mc (abc-u30-at p end)))
          (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
          (setq p *abc-pos*)
          (dotimes (j mc)
            (abc-u30-at p end)
            (when (/= *abc-err* 0) (return-from avm2-trait-next 0))
            (setq p *abc-pos*))))
      p)))

(defun avm2-trait-find (tp nt end mn)
  "find the trait named multiname MN among the NT traits at TP (ABC ends at END)
   -> 1, setting the *TR-* variables, or 0"
  (declare (type u32 tp nt end mn))
  (let ((p tp))
    (declare (type u32 p))
    (dotimes (k nt)
      (setq p (avm2-trait-next p end))
      (when (= p 0) (return))
      (when (= *tr-name* mn) (return-from avm2-trait-find 1)))
    (setq *tr-kind* 0 *tr-method* 0 *tr-slot* 0 *tr-disp* 0 *tr-name* 0 *tr-vindex* 0 *tr-vkind* 0)
    0))

;;; AS3 / ECMA-262 conversions [AVM2] 3

(defun avm2-space-p (c)
  (declare (type u32 c))
  (or (= c 32) (and (>= c 9) (<= c 13))))

(defun avm2-str-num (s)
  "ToNumber of the string record S (ECMA-262 9.3.1): the f64 bits, NaN if it is not a number"
  (declare (type u32 s))
  (when (= s 0) (return-from avm2-str-num 0))
  (let* ((p (wrap 32 (+ s +avm2-str-data+)))
         (e (wrap 32 (+ p (with-isa (avm2) (mem 32 (+ s +avm2-str-len+)))))))
    (declare (type u32 p e))
    (loop while (and (< p e) (avm2-space-p (mem-read 8 p))) do (setq p (+ p 1)))
    (loop while (and (< p e) (avm2-space-p (mem-read 8 (- e 1)))) do (setq e (- e 1)))
    (when (= p e) (return-from avm2-str-num 0))
    (let* ((c (mem-read 8 p))
           (neg (b2i (= c 45)))
           (q (if (or (= c 45) (= c 43)) (+ p 1) p)))
      (declare (type u32 c neg q))
      ;; hexadecimal
      (when (and (< (+ q 2) e) (= (mem-read 8 q) 48) (= (logior (mem-read 8 (+ q 1)) 32) 120))
        (let ((v 0) (k (+ q 2)))
          (declare (type u64 v) (type u32 k))
          (setq v (fconst :f64 0.0))
          (loop while (< k e) do
            (let* ((h (mem-read 8 k))
                   (d (cond ((and (>= h 48) (<= h 57)) (- h 48))
                            ((and (>= (logior h 32) 97) (<= (logior h 32) 102)) (- (logior h 32) 87))
                            (t 99))))
              (declare (type u32 h d))
              (when (= d 99) (return-from avm2-str-num #x7FF8000000000000))
              (setq v (fadd :f64 :rne (fmul :f64 :rne v (fconst :f64 16.0))
                            (int-to-f :f64 :rne d))))
            (setq k (+ k 1)))
          (return-from avm2-str-num (if (= neg 1) (fneg :f64 v) v))))
      (when (and (= (- e q) 8) (= (mem-read 8 q) 73))
        (let ((ok 1) (word #x7974696E69666E49)) ; "Infinity", first byte lowest
          (declare (type u32 ok) (type u64 word))
          (dotimes (i 8)
            (unless (= (mem-read 8 (+ q i)) (logand (ash word (- (* 8 i))) 255)) (setq ok 0)))
          (when (= ok 1)
            (return-from avm2-str-num (if (= neg 1) #xFFF0000000000000 #x7FF0000000000000)))))
      ;; digits [. digits] [e [sign] digits]
      (let ((k q) (nd 0))
        (declare (type u32 k nd))
        (loop while (and (< k e) (<= 48 (mem-read 8 k) 57)) do (setq k (+ k 1) nd (+ nd 1)))
        (when (and (< k e) (= (mem-read 8 k) 46))
          (setq k (+ k 1))
          (loop while (and (< k e) (<= 48 (mem-read 8 k) 57)) do (setq k (+ k 1) nd (+ nd 1))))
        (when (= nd 0) (return-from avm2-str-num #x7FF8000000000000))
        (when (and (< k e) (= (logior (mem-read 8 k) 32) 101))
          (setq k (+ k 1))
          (when (and (< k e) (or (= (mem-read 8 k) 45) (= (mem-read 8 k) 43))) (setq k (+ k 1)))
          (let ((k0 k))
            (declare (type u32 k0))
            (loop while (and (< k e) (<= 48 (mem-read 8 k) 57)) do (setq k (+ k 1)))
            (when (= k k0) (return-from avm2-str-num #x7FF8000000000000))))
        (when (/= k e) (return-from avm2-str-num #x7FF8000000000000))
        (let ((v (host-strtod q (- e q) 0)))
          (declare (type u64 v))
          (if (= neg 1) (fneg :f64 v) v))))))

(defun avm2-f64-wrap32 (d)
  "ToInt32 of a finite f64 (ECMA-262 9.5): its integer part modulo 2^32"
  (declare (type u64 d))
  (let* ((ex (- (wrap 32 (logand (ash d -52) #x7FF)) 1075))
         (m (logior (logand d #xFFFFFFFFFFFFF) #x10000000000000))
         (r (cond ((< ex -52) 0)
                  ((< ex 0) (wrap 32 (ash m ex)))
                  ((< ex 32) (wrap 32 (ash (wrap 32 m) ex)))
                  (t 0))))
    (declare (type s32 ex) (type u64 m) (type u32 r))
    (if (= (fsign :f64 d) 1) (wrap 32 (- r)) r)))

(defun avm2-to-f64 (tag val)
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (cond ((= tag +t-num+) val)
        ((= tag +t-int+) (int-to-f :f64 :rne (sext 32 val)))
        ((= tag +t-uint+) (int-to-f :f64 :rne (wrap 32 val)))
        ((= tag +t-bool+) (if (/= val 0) #x3FF0000000000000 0))
        ((= tag +t-null+) 0)
        ((= tag +t-undef+) #x7FF8000000000000)
        ((= tag +t-str+) (avm2-str-num (wrap 32 val)))
        (t #x7FF8000000000000)))

(defun avm2-to-i32 (tag val)
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (cond ((= tag +t-int+) (wrap 32 val))
        ((= tag +t-uint+) (wrap 32 val))
        ((= tag +t-bool+) (if (/= val 0) 1 0))
        ((or (= tag +t-null+) (= tag +t-undef+)) 0)
        (t (let ((d (avm2-to-f64 tag val)))
             (declare (type (unsigned-byte 64) d))
             (if (or (fnan-p :f64 d) (finf-p :f64 d) (fzero-p :f64 d))
                 0
                 (avm2-f64-wrap32 d))))))

(defun avm2-to-u32 (tag val)
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (wrap 32 (avm2-to-i32 tag val)))

(declare-pure avm2-to-f64 avm2-to-i32 avm2-to-u32 avm2-to-bool)

(defun avm2-to-bool (tag val)
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (cond ((= tag +t-bool+) (b2i (/= val 0)))
        ((or (= tag +t-int+) (= tag +t-uint+)) (b2i (/= (wrap 32 val) 0)))
        ((= tag +t-num+) (if (or (fnan-p :f64 val) (fzero-p :f64 val)) 0 1))
        ((or (= tag +t-undef+) (= tag +t-null+)) 0)
        ((= tag +t-str+) (b2i (> (with-isa (avm2) (mem 32 (+ (wrap 32 val) +avm2-str-len+))) 0)))
        (t 1)))
