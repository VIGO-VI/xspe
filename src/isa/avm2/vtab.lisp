;;;; vtab.lisp - AVM2 names, trait tables, classes and type tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A class has one trait table for its instances and one for its class object. A table holds
;;;; the traits of the superclasses too: an override replaces the inherited entry, so one
;;;; lookup finds the most derived trait ([AVM2] 2.6, 4.8). A script's global object and an
;;;; activation object have a class record of their own, so their slots are found the same way.
;;;;
;;;; A namespace is a number here (AVM2-NS-ID). Names compare by address, as atoms.

(in-package :isa.avm2)

;;; ---- namespaces -----------------------------------------------------------

(defconstant +ns-any+ #xFFFFFFFF)
(defconstant +ns-protected+ 4)          ; every protected namespace: a class sees its supers'

(defun avm2-abc-atom (cpu unit idx)
  "the atom of string IDX of the ABC index UNIT, or 0 for no name"
  (declare (type avm2 cpu) (type u32 unit idx))
  (if (or (= unit 0) (= idx 0) (>= idx (mem-read 32 (+ unit abc-ix-nstr))))
      0
      (let* ((e (+ (mem-read 32 (+ unit abc-ix-strs)) (* idx abc-str-size)))
             (a (mem-read 32 (+ e abc-s-run))))
        (declare (type u32 e a))
        (when (= a 0)
          (setq a (avm2-atom-bytes cpu (mem-read 32 (+ e abc-s-ea)) (mem-read 32 (+ e abc-s-len))))
          (mem-write 32 (+ e abc-s-run) a))
        a)))

(defun avm2-ns-id (cpu unit idx)
  "the number of namespace IDX of UNIT. A public one is the atom of its URI, whose low three
   bits are 0; internal adds 1 and explicit 2. A private one is its own entry, plus 3."
  (declare (type avm2 cpu) (type u32 unit idx))
  (when (or (= idx 0) (>= idx (mem-read 32 (+ unit abc-ix-nns)))) (return-from avm2-ns-id +ns-any+))
  (let* ((e (+ (mem-read 32 (+ unit abc-ix-nss)) (* idx abc-ns-size)))
         (r (mem-read 32 (+ e abc-ns-run))))
    (declare (type u32 e r))
    (when (= r 0)
      (let ((kind (mem-read 32 (+ e abc-ns-kind)))
            (name (mem-read 32 (+ e abc-ns-name))))
        (declare (type u32 kind name))
        (setq r (case kind
                  (#x05 (+ e 3))
                  ((#x18 #x1A) +ns-protected+)
                  (otherwise
                   (let ((a (if (= name 0) (avm2-make-str-lit cpu "") (avm2-abc-atom cpu unit name))))
                     (declare (type u32 a))
                     (case kind (#x17 (+ a 1)) (#x19 (+ a 2)) (otherwise a))))))
        (mem-write 32 (+ e abc-ns-run) r)))
    r))

;;; ---- the name of an operation -----------------------------------------------

(declaim (type u32 *mn-atom* *mn-ns* *mn-set* *mn-unit* *mn-attr* *mn-key* *mn-idx*)
         (type u8 *mn-ktag*) (type u64 *mn-kval*))
(defparameter *mn-atom* 0)              ; the name, or 0 for any name or a name not spelled yet
(defparameter *mn-ns* 0)                ; its namespace, when *MN-SET* is 0
(defparameter *mn-set* 0)               ; the ns_set record of *MN-UNIT* that it may be in
(defparameter *mn-unit* 0)
(defparameter *mn-attr* 0)              ; 1 for an XML attribute name
(defparameter *mn-key* 0)               ; the multiname entry of a name known at load time, or 0
(defparameter *mn-idx* 0)               ; the array index that the name is, or #xFFFFFFFF
(defparameter *mn-ktag* 0)              ; the run-time name value
(defparameter *mn-kval* 0)

(defun avm2-mn-entry (unit mn)
  "the entry of multiname MN of UNIT, or 0"
  (declare (type u32 unit mn))
  (if (or (= unit 0) (= mn 0) (>= mn (mem-read 32 (+ unit abc-ix-nmn))))
      0
      (wrap 32 (+ (mem-read 32 (+ unit abc-ix-mns)) (* mn abc-mn-size)))))

(defconstant +mnc-cap+ 1024)
(defconstant +mnc-mask+ (- +mnc-cap+ 1))
(declaim (type u32 *mnc-seen-gen*)
         (type (simple-array u32 (#.+mnc-cap+)) *mnc-unit* *mnc-mn* *mnc-atom* *mnc-ns* *mnc-set* *mnc-key*)
         (type (simple-array u8 (#.+mnc-cap+)) *mnc-attr* *mnc-nargs*))
(defparameter *mnc-seen-gen* 0)
(defparameter *mnc-unit*  (make-array +mnc-cap+ :element-type 'u32 :initial-element 0))
(defparameter *mnc-mn*    (make-array +mnc-cap+ :element-type 'u32 :initial-element 0))
(defparameter *mnc-atom*  (make-array +mnc-cap+ :element-type 'u32 :initial-element 0))
(defparameter *mnc-ns*    (make-array +mnc-cap+ :element-type 'u32 :initial-element 0))
(defparameter *mnc-set*   (make-array +mnc-cap+ :element-type 'u32 :initial-element 0))
(defparameter *mnc-key*   (make-array +mnc-cap+ :element-type 'u32 :initial-element 0))
(defparameter *mnc-attr*  (make-array +mnc-cap+ :element-type 'u8  :initial-element 0))
(defparameter *mnc-nargs* (make-array +mnc-cap+ :element-type 'u8  :initial-element 0))

(defun avm2-mn-static (cpu unit mn)
  "load the name of multiname MN of UNIT into the *MN-* variables; the parts that come from
   the stack stay unset -> how many of these there are"
  (declare (type avm2 cpu) (type u32 unit mn))
  (setq *mn-unit* unit *mn-idx* #xFFFFFFFF *mn-ktag* 0 *mn-kval* 0)
  (when (/= *mnc-seen-gen* *atom-gen*)
    (dotimes (i +mnc-cap+)
      (setf (aref *mnc-unit* i) 0))
    (setq *mnc-seen-gen* *atom-gen*))
  (let ((slot (logand (logxor (ash unit -2) (wrap 32 (* mn #x9E3779B1))) +mnc-mask+)))
    (declare (type u32 slot))
    (when (and (/= unit 0)
               (= (aref *mnc-unit* slot) unit)
               (= (aref *mnc-mn* slot) mn))
      (setq *mn-atom* (aref *mnc-atom* slot)
            *mn-ns*   (aref *mnc-ns* slot)
            *mn-set*  (aref *mnc-set* slot)
            *mn-attr* (aref *mnc-attr* slot)
            *mn-key*  (aref *mnc-key* slot))
      (return-from avm2-mn-static (aref *mnc-nargs* slot)))
    (setq *mn-atom* 0 *mn-ns* +ns-any+ *mn-set* 0 *mn-attr* 0 *mn-key* 0)
    (let ((e (avm2-mn-entry unit mn)))
      (declare (type u32 e))
      (when (= e 0) (return-from avm2-mn-static 0))
      (let ((kind (mem-read 32 (+ e abc-mn-kind)))
            (d1 (mem-read 32 (+ e abc-mn-d1)))
            (d2 (mem-read 32 (+ e abc-mn-d2))))
        (declare (type u32 kind d1 d2))
        (when (= kind abc-mn-typename) (return-from avm2-mn-static (avm2-mn-static cpu unit d1)))
        (setq *mn-attr* (b2i (or (= kind abc-mn-qnamea) (= kind abc-mn-rtqnamea) (= kind abc-mn-rtqnamela)
                                 (= kind abc-mn-multinamea) (= kind abc-mn-multinamela))))
        (let ((nargs (cond
                       ((or (= kind abc-mn-qname) (= kind abc-mn-qnamea))
                        (setq *mn-ns* (avm2-ns-id cpu unit d1) *mn-atom* (avm2-abc-atom cpu unit d2) *mn-key* e)
                        0)
                       ((or (= kind abc-mn-multiname) (= kind abc-mn-multinamea))
                        (setq *mn-atom* (avm2-abc-atom cpu unit d1) *mn-key* e
                              *mn-set* (mem-read 32 (+ (mem-read 32 (+ unit abc-ix-nssets)) (* 4 d2))))
                        0)
                       ((or (= kind abc-mn-multinamel) (= kind abc-mn-multinamela))
                        (setq *mn-set* (mem-read 32 (+ (mem-read 32 (+ unit abc-ix-nssets)) (* 4 d1))))
                        1)
                       ((or (= kind abc-mn-rtqname) (= kind abc-mn-rtqnamea))
                        (setq *mn-atom* (avm2-abc-atom cpu unit d1))
                        1)
                       (t 2))))
          (declare (type u32 nargs))
          (setf (aref *mnc-unit* slot) unit
                (aref *mnc-mn* slot) mn
                (aref *mnc-atom* slot) *mn-atom*
                (aref *mnc-ns* slot) *mn-ns*
                (aref *mnc-set* slot) *mn-set*
                (aref *mnc-attr* slot) (wrap 8 *mn-attr*)
                (aref *mnc-key* slot) *mn-key*
                (aref *mnc-nargs* slot) (wrap 8 nargs))
          nargs)))))

(defun avm2-mn-lazy-p (unit mn)
  "1 if multiname MN of UNIT takes its name from the stack"
  (declare (type u32 unit mn))
  (let* ((e (avm2-mn-entry unit mn))
         (k (if (= e 0) 0 (mem-read 32 (+ e abc-mn-kind)))))
    (declare (type u32 e k))
    (b2i (or (= k abc-mn-multinamel) (= k abc-mn-multinamela)
             (= k abc-mn-rtqnamel) (= k abc-mn-rtqnamela)))))

(defun avm2-mn-bytes (cpu ea len)
  "load the name LEN bytes at EA, in any namespace -> 1, or 0 if no name has these bytes"
  (declare (type avm2 cpu) (type u32 ea len) (ignore cpu))
  (setq *mn-atom* (avm2-atom-find ea len) *mn-ns* +ns-any+ *mn-set* 0 *mn-unit* 0 *mn-attr* 0
        *mn-key* 0 *mn-idx* #xFFFFFFFF *mn-ktag* 0 *mn-kval* 0)
  (b2i (/= *mn-atom* 0)))

(defun avm2-mn-has-ns (cpu ns)
  "1 if the loaded name may be in namespace NS"
  (declare (type avm2 cpu) (type u32 ns))
  (if (= *mn-set* 0)
      (b2i (or (= *mn-ns* +ns-any+) (= *mn-ns* ns)))
      (let* ((n (abc-u30-at *mn-set* #xFFFFFFFF)) (p *abc-pos*))
        (declare (type u32 n p))
        (dotimes (i n 0)
          (let ((k (abc-u30-at p #xFFFFFFFF)))
            (declare (type u32 k))
            (setq p *abc-pos*)
            (when (= (avm2-ns-id cpu *mn-unit* k) ns) (return 1)))))))

;;; ---- trait tables -----------------------------------------------------------

;;; table record
(defconstant +vt-n+ 0)
(defconstant +vt-cap+ 4)                ; a power of two
(defconstant +vt-ents+ 8)
(defconstant +vt-tab+ 12)               ; 2 * cap entry numbers plus one, hashed by atom
(defconstant +vt-nslots+ 16)
(defconstant +vt-defs+ 20)              ; the slots of a new object, 16 bytes each
(defconstant +vt-header+ 24)

;;; trait entry
(defconstant +ve-atom+ 0)
(defconstant +ve-ns+ 4)
(defconstant +ve-kind+ 8)               ; +VK-...+
(defconstant +ve-slot+ 12)              ; slot number from 1; the disp_id of a method
(defconstant +ve-type+ 16)              ; multiname index of a slot's type, in the owner's unit
(defconstant +ve-get+ 20)               ; method or getter: method index plus one, or 0
(defconstant +ve-own+ 24)               ; the class record that declares it
(defconstant +ve-set+ 28)               ; setter: method index plus one, or 0
(defconstant +ve-sown+ 32)
(defconstant +ve-class+ 36)             ; the trait of a class: its index in the owner's unit plus one, or 0
(defconstant +ve-size+ 40)

(defconstant +vk-slot+ 1)
(defconstant +vk-const+ 2)
(defconstant +vk-method+ 3)
(defconstant +vk-accessor+ 4)

(defun avm2-vt-new (cpu n)
  "a trait table with room for N entries -> its address, or 0"
  (declare (type avm2 cpu) (type u32 n))
  (let ((cap 4) (vt 0))
    (declare (type u32 cap vt))
    (loop while (< cap n) do (setq cap (* cap 2)))
    (setq vt (avm2-alloc cpu (wrap 32 (+ +vt-header+ (* cap (+ +ve-size+ 8))))))
    (when (/= vt 0)
      (mem-write 32 (+ vt +vt-cap+) cap)
      (mem-write 32 (+ vt +vt-ents+) (+ vt +vt-header+))
      (mem-write 32 (+ vt +vt-tab+) (+ vt +vt-header+ (* cap +ve-size+))))
    vt))

(defun avm2-vt-index (vt i)
  "put entry I of the table VT in its hash"
  (declare (type u32 vt i))
  (let* ((mask (- (* 2 (mem-read 32 (+ vt +vt-cap+))) 1))
         (tab (mem-read 32 (+ vt +vt-tab+)))
         (k (logand (avm2-key-hash (mem-read 32 (+ (mem-read 32 (+ vt +vt-ents+)) (* i +ve-size+)))) mask)))
    (declare (type u32 mask tab k))
    (loop while (/= (mem-read 32 (+ tab (* 4 k))) 0) do (setq k (logand (+ k 1) mask)))
    (mem-write 32 (+ tab (* 4 k)) (+ i 1))))

(defun avm2-vt-add (cpu vt atom ns)
  "append an entry named ATOM in NS to VT -> its address, or 0"
  (declare (type avm2 cpu) (type u32 vt atom ns))
  (let ((n (mem-read 32 (+ vt +vt-n+))) (cap (mem-read 32 (+ vt +vt-cap+))))
    (declare (type u32 n cap))
    (when (>= n cap)
      (let ((new (avm2-alloc cpu (wrap 32 (* 2 cap (+ +ve-size+ 8))))))
        (declare (type u32 new))
        (when (= new 0) (return-from avm2-vt-add 0))
        (avm2-copy new (mem-read 32 (+ vt +vt-ents+)) (wrap 32 (* cap +ve-size+)))
        (mem-write 32 (+ vt +vt-ents+) new)
        (mem-write 32 (+ vt +vt-cap+) (* 2 cap))
        (mem-write 32 (+ vt +vt-tab+) (+ new (* 2 cap +ve-size+)))
        (dotimes (i n) (avm2-vt-index vt i))))
    (let ((e (+ (mem-read 32 (+ vt +vt-ents+)) (* n +ve-size+))))
      (declare (type u32 e))
      (mem-write 32 (+ e +ve-atom+) atom)
      (mem-write 32 (+ e +ve-ns+) ns)
      (mem-write 32 (+ vt +vt-n+) (+ n 1))
      (avm2-vt-index vt n)
      e)))

(defmacro do-vt-named ((e vt atom) &body body)
  "run BODY with E bound to each entry of the table VT named ATOM, in order"
  (let ((mask (gensym "MASK")) (tab (gensym "TAB")) (k (gensym "K")) (i (gensym "I")) (v (gensym "VT")))
    `(let* ((,v ,vt)
            (,mask (- (* 2 (mem-read 32 (+ ,v +vt-cap+))) 1))
            (,tab (mem-read 32 (+ ,v +vt-tab+)))
            (,k (logand (avm2-key-hash ,atom) ,mask)))
       (declare (type u32 ,v ,mask ,tab ,k))
       (loop
         (let ((,i (mem-read 32 (+ ,tab (* 4 ,k)))))
           (declare (type u32 ,i))
           (when (= ,i 0) (return))
           (let ((,e (+ (mem-read 32 (+ ,v +vt-ents+)) (* (- ,i 1) +ve-size+))))
             (declare (type u32 ,e))
             (when (= (mem-read 32 ,e) ,atom) ,@body)))
         (setq ,k (logand (+ ,k 1) ,mask))))))

(defun avm2-vt-exact (vt atom ns)
  "the entry of VT named ATOM in namespace NS, or 0"
  (declare (type u32 vt atom ns))
  (if (or (= vt 0) (= atom 0))
      0
      (let ((r 0))
        (declare (type u32 r))
        (do-vt-named (e vt atom)
          (when (= (mem-read 32 (+ e +ve-ns+)) ns) (setq r e) (return)))
        r)))

;;; An interface declares its methods in a namespace of its own. A class implements them with public
;;; traits, and only a name in such a namespace also means the public trait ([AVM2] 4.7).
(declaim (type u32 *avm2-intfs*))
(defparameter *avm2-intfs* 0)           ; a table with an entry for each of these namespaces, or 0

(defun avm2-intf-ns (cpu ns)
  "NS is the namespace of an interface -> 1, or 0 without room"
  (declare (type avm2 cpu) (type u32 ns))
  (when (= *avm2-intfs* 0) (setq *avm2-intfs* (avm2-vt-new cpu 64)))
  (cond ((= *avm2-intfs* 0) 0)
        ((/= (avm2-vt-exact *avm2-intfs* ns 0) 0) 1)
        (t (b2i (/= (avm2-vt-add cpu *avm2-intfs* ns 0) 0)))))

(defun avm2-mn-intf-p (cpu)
  "1 if the loaded name may be in the namespace of an interface"
  (declare (type avm2 cpu))
  (if (= *mn-set* 0)
      (b2i (/= (avm2-vt-exact *avm2-intfs* *mn-ns* 0) 0))
      (let* ((n (abc-u30-at *mn-set* #xFFFFFFFF)) (p *abc-pos*))
        (declare (type u32 n p))
        (dotimes (i n 0)
          (let ((k (abc-u30-at p #xFFFFFFFF)))
            (declare (type u32 k))
            (setq p *abc-pos*)
            (when (/= (avm2-vt-exact *avm2-intfs* (avm2-ns-id cpu *mn-unit* k) 0) 0) (return 1)))))))

;;; a name known at load time finds the same entry of the same table each time
(declaim (type (simple-array (unsigned-byte 32) (8192)) *ic-key* *ic-vt* *ic-ent*))
(defparameter *ic-key* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ic-vt* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ic-ent* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))

(defun avm2-ic-reset ()
  (dotimes (i 8192) (setf (aref *ic-key* i) 0))
  1)

(defun avm2-vt-find (cpu vt pub)
  "the entry of the table VT that the loaded name means, or 0. With PUB 1 a name in an
   interface's namespace also means the public trait that implements it ([AVM2] 4.7)."
  (declare (type avm2 cpu) (type u32 vt pub))
  (when (or (= vt 0) (= *mn-atom* 0) (= *mn-attr* 1)) (return-from avm2-vt-find 0))
  (let ((ci (logand (avm2-key-hash (logxor *mn-key* (wrap 32 (* vt 31)))) 8191)) (r 0) (p 0) (key (+ *mn-key* pub)))
    (declare (type u32 ci r p key))
    (when (and (/= *mn-key* 0) (= (aref *ic-key* ci) key) (= (aref *ic-vt* ci) vt))
      (return-from avm2-vt-find (aref *ic-ent* ci)))
    (let ((none (if (= pub 1) (avm2-make-str-lit cpu "") 0)))
      (declare (type u32 none))
      (do-vt-named (e vt *mn-atom*)
        (let ((ns (mem-read 32 (+ e +ve-ns+))))
          (declare (type u32 ns))
          (when (and (= pub 1) (= ns none)) (setq p e))
          (when (= (avm2-mn-has-ns cpu ns) 1) (setq r e) (return)))))
    (when (and (= r 0) (/= p 0) (= (avm2-mn-intf-p cpu) 1)) (setq r p))
    (when (/= *mn-key* 0)
      (setf (aref *ic-key* ci) key (aref *ic-vt* ci) vt (aref *ic-ent* ci) r))
    r))

;;; ---- constants and types ------------------------------------------------------

(defun avm2-const-val (cpu unit idx kind)
  "read the constant IDX of KIND of UNIT, a default value ([AVM2] 4.5.1), into *AVM2-RES-...*"
  (declare (type avm2 cpu) (type u32 unit idx kind))
  (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0)
  (case kind
    (#x03 (setq *avm2-res-tag* +t-int+
                *avm2-res-val* (mem-read 32 (+ (mem-read 32 (+ unit abc-ix-ints)) (* 4 idx)))))
    (#x04 (setq *avm2-res-tag* +t-uint+
                *avm2-res-val* (mem-read 32 (+ (mem-read 32 (+ unit abc-ix-uints)) (* 4 idx)))))
    (#x06 (setq *avm2-res-tag* +t-num+
                *avm2-res-val* (mem-read 64 (+ (mem-read 32 (+ unit abc-ix-dbls)) (* 8 idx)))))
    (#x01 (setq *avm2-res-tag* +t-str+ *avm2-res-val* (avm2-abc-atom cpu unit idx)))
    (#x0A (setq *avm2-res-tag* +t-bool+))
    (#x0B (setq *avm2-res-tag* +t-bool+ *avm2-res-val* 1))
    (#x0C (setq *avm2-res-tag* +t-null+))
    ((#x05 #x08 #x16 #x17 #x18 #x19 #x1A)
     (setq *avm2-res-tag* +t-ns+ *avm2-res-val* (avm2-ns-id cpu unit idx)))
    (otherwise nil))
  1)

;;; a type is one of these codes, or the address of a class record
(defconstant +ty-any+ 1)
(defconstant +ty-void+ 2)
(defconstant +ty-int+ 3)
(defconstant +ty-uint+ 4)
(defconstant +ty-num+ 5)
(defconstant +ty-bool+ 6)
(defconstant +ty-str+ 7)
(defconstant +ty-obj+ 8)
(defconstant +ty-later+ 9)              ; a class that is not defined yet
(defconstant +ty-fn+ 10)
(defconstant +ty-cls+ 11)

(defun avm2-atom-type (cpu a)
  "the type code of the builtin class named by the atom A, or 0"
  (declare (type avm2 cpu) (type u32 a))
  (cond ((= a 0) 0)
        ((= a (avm2-make-str-lit cpu "int")) +ty-int+)
        ((= a (avm2-make-str-lit cpu "uint")) +ty-uint+)
        ((= a (avm2-make-str-lit cpu "Number")) +ty-num+)
        ((= a (avm2-make-str-lit cpu "Boolean")) +ty-bool+)
        ((= a (avm2-make-str-lit cpu "String")) +ty-str+)
        ((= a (avm2-make-str-lit cpu "Object")) +ty-obj+)
        ((= a (avm2-make-str-lit cpu "Function")) +ty-fn+)
        ((= a (avm2-make-str-lit cpu "Class")) +ty-cls+)
        ((= a (avm2-make-str-lit cpu "void")) +ty-void+)
        (t 0)))

(declaim (type u32 *avm2-dom*))
;;; A domain is a trait table of definitions: the slot field of an entry is the class record
;;; of the script that has the definition, or the record of a builtin class.
(defparameter *avm2-dom* 0)             ; the domain of new units

(defun avm2-domain (cpu)
  "the domain where the loaded name is looked up: that of its unit, or of the running one"
  (declare (type avm2 cpu))
  (let* ((u (if (= *mn-unit* 0) (avm2-abc cpu) *mn-unit*))
         (d (if (= u 0) 0 (mem-read 32 (+ u abc-ix-dom)))))
    (declare (type u32 u d))
    (if (= d 0) *avm2-dom* d)))

(defun avm2-dom-class (cpu)
  "the class record that the loaded name is defined as, or 0 if there is none yet"
  (declare (type avm2 cpu))
  (let* ((d (avm2-vt-find cpu (avm2-domain cpu) 0))
         (scr (if (= d 0) 0 (mem-read 32 (+ d +ve-slot+)))))
    (declare (type u32 d scr))
    (when (and (/= scr 0) (= (logand (mem-read 32 (+ scr +avm2-cls-flags+)) +cf-script+) 0))
      (return-from avm2-dom-class scr))
    (if (/= scr 0)
        (let* ((v (avm2-vt-exact (mem-read 32 (+ scr +avm2-cls-vt+)) *mn-atom* (mem-read 32 (+ d +ve-ns+)))))
          (declare (type u32 v))
          (if (and (/= v 0) (<= (mem-read 32 (+ v +ve-kind+)) +vk-const+)
                   (= (avm2-obj-slot (mem-read 32 (+ scr +avm2-cls-obj+)) (mem-read 32 (+ v +ve-slot+))) 1)
                   (= *avm2-res-tag* +t-cls+))
              (wrap 32 *avm2-res-val*)
              0))
        0)))

;; the loaded name and the last result stay as they are
(defmacro with-name-kept (&body body)
  (let* ((vars '(*mn-atom* *mn-ns* *mn-set* *mn-unit* *mn-attr* *mn-key* *mn-idx* *mn-ktag* *mn-kval*
                 *avm2-res-tag* *avm2-res-val*))
         (old (loop for v in vars collect (gensym (symbol-name v)))))
    `(let ,(mapcar #'list old vars)
       (declare (type u32 ,@(subseq old 0 7)) (type u8 ,(nth 7 old) ,(nth 9 old))
                (type u64 ,(nth 8 old) ,(nth 10 old)))
       ,@body
       (setq ,@(mapcan #'list vars old)))))

(defun avm2-mn-type (cpu unit mn)
  "the type that multiname MN of UNIT names: a code or a class record. The loaded name is kept."
  (declare (type avm2 cpu) (type u32 unit mn))
  (let ((e (avm2-mn-entry unit mn)))
    (declare (type u32 e))
    (when (= e 0) (return-from avm2-mn-type +ty-any+))
    (let ((r (mem-read 32 (+ e abc-mn-run))))
      (declare (type u32 r))
      (when (/= r 0) (return-from avm2-mn-type r))
      (with-name-kept
        (avm2-mn-static cpu unit mn)
        (setq r (avm2-atom-type cpu *mn-atom*))
        (when (= r 0) (setq r (avm2-dom-class cpu))))
      (if (= r 0)
          +ty-later+
          (progn (mem-write 32 (+ e abc-mn-run) r) r)))))

(defun avm2-type-default (cpu ty)
  "the value of a variable of type TY without an initialiser, into *AVM2-RES-...*"
  (declare (type avm2 cpu) (type u32 ty) (ignore cpu))
  (setq *avm2-res-val* 0
        *avm2-res-tag* (cond ((or (= ty +ty-any+) (= ty +ty-void+)) +t-undef+)
                             ((= ty +ty-int+) +t-int+)
                             ((= ty +ty-uint+) +t-uint+)
                             ((= ty +ty-num+) (setq *avm2-res-val* #x7FF8000000000000) +t-num+)
                             ((= ty +ty-bool+) +t-bool+)
                             (t +t-null+)))
  1)

(defun avm2-val-class (cpu tag val)
  "the class record of the object value (TAG, VAL), or 0"
  (declare (type avm2 cpu) (type u8 tag) (type u64 val))
  (cond ((= tag +t-arr+) (avm2-array-class cpu))
        ((and (= tag +t-obj+) (/= val 0))
         (with-isa (avm2) (mem 32 (+ (wrap 32 val) +avm2-obj-cls+))))
        (t 0)))

(defun avm2-mn-decl (cpu unit mn)
  "the trait of the class that multiname MN of UNIT names, whose script did not run yet, or 0"
  (declare (type avm2 cpu) (type u32 unit mn))
  (let ((v 0))
    (declare (type u32 v))
    (with-name-kept
      (avm2-mn-static cpu unit mn)
      (let* ((d (avm2-vt-find cpu (avm2-domain cpu) 0)) (scr (if (= d 0) 0 (mem-read 32 (+ d +ve-slot+)))))
        (declare (type u32 d scr))
        (when (and (/= scr 0) (/= (logand (mem-read 32 (+ scr +avm2-cls-flags+)) +cf-script+) 0))
          (setq v (avm2-vt-exact (mem-read 32 (+ scr +avm2-cls-vt+)) *mn-atom* (mem-read 32 (+ d +ve-ns+)))))))
    (if (and (/= v 0) (/= (mem-read 32 (+ v +ve-class+)) 0)) v 0)))

(defun avm2-inst-implements (cpu unit inst ty depth)
  "1 if the class declared at INST in UNIT names the interface TY, or an interface that does. An
   interface has its declaration from the start, also when the script that makes its class did not run."
  (declare (type avm2 cpu) (type u32 unit inst ty depth))
  (when (> depth 16) (return-from avm2-inst-implements 0))
  (let ((n (mem-read 32 (+ inst abc-i-nintf))) (p (mem-read 32 (+ inst abc-i-intfs))))
    (declare (type u32 n p))
    (dotimes (i n 0)
      (let* ((mn (abc-u30-at p #xFFFFFFFF)) (next *abc-pos*) (it (avm2-mn-type cpu unit mn)))
        (declare (type u32 mn next it))
        (cond
          ((= it ty) (return 1))
          ((> it 255) (when (= (avm2-class-implements cpu it ty (+ depth 1)) 1) (return 1)))
          (t
           (let ((v (avm2-mn-decl cpu unit mn)))
             (declare (type u32 v))
             (when (/= v 0)
               (let* ((u (mem-read 32 (+ (mem-read 32 (+ v +ve-own+)) +avm2-cls-unit+)))
                      (decl (+ (mem-read 32 (+ u abc-ix-insts))
                               (* (- (mem-read 32 (+ v +ve-class+)) 1) abc-inst-size))))
                 (declare (type u32 u decl))
                 (when (= (avm2-inst-implements cpu u decl ty (+ depth 1)) 1) (return 1)))))))
        (setq p next)))))

(defun avm2-class-implements (cpu rec ty depth)
  "1 if class REC itself, or an interface it names, names the interface TY"
  (declare (type avm2 cpu) (type u32 rec ty depth))
  (let ((inst (mem-read 32 (+ rec +avm2-cls-inst+))))
    (declare (type u32 inst))
    (when (> depth 16) (return-from avm2-class-implements 0))
    (if (= inst 0)
        (let ((a (mem-read 32 (+ rec +avm2-cls-if0+))) (b (mem-read 32 (+ rec +avm2-cls-if1+)))
              (sup (if (= depth 0) 0 (mem-read 32 (+ rec +avm2-cls-sup+)))))
          (declare (type u32 a b sup))
          (b2i (or (and (/= a 0) (or (= a ty) (= (avm2-class-implements cpu a ty (+ depth 1)) 1)))
                   (and (/= b 0) (or (= b ty) (= (avm2-class-implements cpu b ty (+ depth 1)) 1)))
                   (and (/= sup 0) (or (= sup ty) (= (avm2-class-implements cpu sup ty (+ depth 1)) 1))))))
        (avm2-inst-implements cpu (mem-read 32 (+ rec +avm2-cls-unit+)) inst ty depth))))

(defun avm2-class-is (cpu rec ty)
  "1 if class record REC is the class record TY, extends it or implements it"
  (declare (type avm2 cpu) (type u32 rec ty))
  (let ((fam (mem-read 32 (+ ty +avm2-cls-family+)))
        (intf (logand (mem-read 32 (+ ty +avm2-cls-flags+)) +cf-interface+))
        (c rec) (k 0))
    (declare (type u32 fam intf c k))
    (loop
      (when (or (= c 0) (> k 255)) (return 0))
      ;; the kit makes some objects of a record that several builtin classes share
      (when (or (= c ty)
                (and (/= c 0) (= c fam) (= (mem-read 32 (+ ty +avm2-cls-inst+)) 0)
                     (/= (logand (mem-read 32 (+ c +avm2-cls-flags+)) +cf-shared+) 0)))
        (return 1))
      (when (and (/= intf 0) (= (avm2-class-implements cpu c ty 0) 1)) (return 1))
      (setq c (mem-read 32 (+ c +avm2-cls-sup+)) k (+ k 1)))))

(defun avm2-is-type (cpu tag val ty)
  "1 if the value (TAG, VAL) is of type TY, as the is operator tells"
  (declare (type avm2 cpu) (type u8 tag) (type u64 val) (type u32 ty))
  (cond
    ((= ty +ty-any+) 1)
    ((or (= tag +t-undef+) (= tag +t-null+)) (b2i (and (= ty +ty-void+) (= tag +t-undef+))))
    ((= ty +ty-obj+) 1)
    ((or (= ty +ty-int+) (= ty +ty-uint+))
     (b2i (and (or (= tag +t-int+) (= tag +t-uint+) (= tag +t-num+))
               (let ((d (avm2-to-f64 tag val)))
                 (declare (type u64 d))
                 (= (feq :f64 d (if (= ty +ty-int+)
                                    (int-to-f :f64 :rne (sext 32 (avm2-to-i32 tag val)))
                                    (int-to-f :f64 :rne (avm2-to-u32 tag val))))
                    1)))))
    ((= ty +ty-num+) (b2i (or (= tag +t-int+) (= tag +t-uint+) (= tag +t-num+))))
    ((= ty +ty-bool+) (b2i (= tag +t-bool+)))
    ((= ty +ty-str+) (b2i (= tag +t-str+)))
    ;; the class Function can be constructed, which makes an object
    ((= ty +ty-fn+)
     (b2i (or (= tag +t-fn+)
              (let ((c (avm2-val-class cpu tag val)))
                (declare (type u32 c))
                (and (/= c 0) (= (avm2-atom-type cpu (mem-read 32 (+ c +avm2-cls-name+))) +ty-fn+))))))
    ((= ty +ty-cls+) (b2i (= tag +t-cls+)))
    ((< ty 256) 0)
    ;; the value of a namespace constant is a Namespace
    ((= tag +t-ns+) (b2i (= (mem-read 32 (+ ty +avm2-cls-name+)) (avm2-make-str-lit cpu "Namespace"))))
    (t (let ((c (avm2-val-class cpu tag val)))
         (declare (type u32 c))
         (if (= c 0) 0 (avm2-class-is cpu c ty))))))

;;; ---- classes ---------------------------------------------------------------------

(defun avm2-vt-fill-slots (cpu vt o)
  "give the new object O the slots of the table VT -> 1, or 0 without room"
  (declare (type avm2 cpu) (type u32 vt o))
  (let ((n (mem-read 32 (+ vt +vt-nslots+))))
    (declare (type u32 n))
    (when (= n 0) (return-from avm2-vt-fill-slots 1))
    (when (= (avm2-obj-slot-room cpu o n) 0) (return-from avm2-vt-fill-slots 0))
    (avm2-copy (with-isa (avm2) (mem 32 (+ o +avm2-obj-slots+)))
               (mem-read 32 (+ vt +vt-defs+)) (wrap 32 (* 16 n)))
    1))

(defun avm2-vt-build (cpu rec sup p nt)
  "a trait table for class record REC: the entries of the table SUP (or 0), then the NT traits
   at P -> its address, or 0 without room"
  (declare (type avm2 cpu) (type u32 rec sup p nt))
  (let* ((unit (mem-read 32 (+ rec +avm2-cls-unit+)))
         (sn (if (= sup 0) 0 (mem-read 32 (+ sup +vt-n+))))
         (sslots (if (= sup 0) 0 (mem-read 32 (+ sup +vt-nslots+))))
         (cap 4) (nslots sslots) (vt 0))
    (declare (type u32 unit sn sslots cap nslots vt))
    (loop while (< cap (+ sn nt)) do (setq cap (* 2 cap)))
    (setq vt (avm2-vt-new cpu cap))
    (when (= vt 0) (return-from avm2-vt-build 0))
    (when (> sn 0)
      (avm2-copy (mem-read 32 (+ vt +vt-ents+)) (mem-read 32 (+ sup +vt-ents+)) (wrap 32 (* sn +ve-size+)))
      (mem-write 32 (+ vt +vt-n+) sn)
      (dotimes (i sn) (avm2-vt-index vt i)))
    ;; the numbered slots first; a slot numbered 0, or as an inherited one, takes the next number
    (let ((q p))
      (declare (type u32 q))
      (dotimes (k nt)
        (setq q (avm2-trait-next q #xFFFFFFFF))
        (when (= q 0) (return-from avm2-vt-build 0))
        (let ((s (if (= *tr-kind* 4) *tr-disp* *tr-slot*)))
          (declare (type u32 s))
          (when (and (or (= *tr-kind* 0) (= *tr-kind* 6) (= *tr-kind* 4)) (> s nslots) (< s 65536))
            (setq nslots s)))))
    (let ((q p) (room (+ nslots nt)))
      (declare (type u32 q room))
      (let ((defs (avm2-alloc-vals cpu (wrap 32 (* 16 (max room 1))))))
        (declare (type u32 defs))
        (when (= defs 0) (return-from avm2-vt-build 0))
        (when (> sslots 0) (avm2-copy defs (mem-read 32 (+ sup +vt-defs+)) (wrap 32 (* 16 sslots))))
        (mem-write 32 (+ vt +vt-defs+) defs)
        (dotimes (k nt)
          (setq q (avm2-trait-next q #xFFFFFFFF))
          (let ((kind *tr-kind*) (m *tr-method*) (disp *tr-disp*) (type *tr-type*)
                (vi *tr-vindex*) (vk *tr-vkind*)
                (s (if (= *tr-kind* 4) *tr-disp* *tr-slot*)))
            (declare (type u32 kind m disp type vi vk s))
            (avm2-mn-static cpu unit *tr-name*)
            (let* ((ns *mn-ns*) (atom *mn-atom*)
                   (e (avm2-vt-exact vt atom ns)))
              (declare (type u32 ns atom e))
              (when (or (= e 0) (= kind 0) (= kind 4) (= kind 6))
                (setq e (avm2-vt-add cpu vt atom ns))
                (when (= e 0) (return-from avm2-vt-build 0)))
              (cond
                ((or (= kind 0) (= kind 4) (= kind 6))
                 (when (or (= s 0) (<= s sslots) (>= s 65536))
                   (setq nslots (+ nslots 1) s nslots))
                 (mem-write 32 (+ e +ve-kind+) (if (= kind 0) +vk-slot+ +vk-const+))
                 (mem-write 32 (+ e +ve-slot+) s)
                 (mem-write 32 (+ e +ve-type+) (if (= kind 4) 0 type))
                 (mem-write 32 (+ e +ve-class+) (if (= kind 4) (+ m 1) 0))
                 (mem-write 32 (+ e +ve-own+) rec)
                 (if (/= vi 0)
                     (avm2-const-val cpu unit vi vk)
                     (avm2-type-default cpu (if (= kind 4) +ty-cls+ (avm2-mn-type cpu unit type))))
                 (let ((tg *avm2-res-tag*) (vl *avm2-res-val*))
                   (declare (type u8 tg) (type u64 vl))
                   (with-isa (avm2)
                     (set-mem 32 (+ defs (* 16 (- s 1))) tg)
                     (set-mem 64 (+ defs (* 16 (- s 1)) 8) vl))))
                ((= kind 3)
                 (mem-write 32 (+ e +ve-kind+) +vk-accessor+)
                 (mem-write 32 (+ e +ve-set+) (+ m 1))
                 (mem-write 32 (+ e +ve-sown+) rec))
                (t
                 (mem-write 32 (+ e +ve-kind+) (if (= kind 2) +vk-accessor+ +vk-method+))
                 (mem-write 32 (+ e +ve-slot+) disp)
                 (mem-write 32 (+ e +ve-get+) (+ m 1))
                 (mem-write 32 (+ e +ve-own+) rec))))))
        (mem-write 32 (+ vt +vt-nslots+) nslots)
        vt))))

(defun avm2-class-family (rec)
  "the builtin class record whose native methods the instances of REC answer, or 0"
  (declare (type u32 rec))
  (cond ((or (= rec 0) (= (mem-read 32 (+ rec +avm2-cls-sup+)) 0)) 0) ; Object and a script have none
        ((/= (mem-read 32 (+ rec +avm2-cls-family+)) 0) (mem-read 32 (+ rec +avm2-cls-family+)))
        ((= (mem-read 32 (+ rec +avm2-cls-inst+)) 0) rec)
        (t 0)))

(defun avm2-qname-atom (cpu unit mn)
  "the atom of the qualified name package::name of multiname MN of UNIT"
  (declare (type avm2 cpu) (type u32 unit mn))
  (avm2-mn-static cpu unit mn)
  (let* ((nm *mn-atom*) (ns *mn-ns*)
         (pk (cond ((= ns +ns-protected+) 0)
                   ;; a class outside the package block is in a private namespace named for its file
                   ((= (logand ns 3) 3) (avm2-abc-atom cpu unit (mem-read 32 (+ (- ns 3) abc-ns-name))))
                   (t (logand ns #xFFFFFFF8)))))
    (declare (type u32 nm ns pk))
    (avm2-qname-join cpu pk nm)))

(defun avm2-qname-join (cpu pk nm)
  "the atom of PK::NM, or of NM alone if the package PK is empty or 0"
  (declare (type avm2 cpu) (type u32 pk nm))
  (with-isa (avm2)
    (if (or (= pk 0) (= nm 0) (= (mem 32 (+ pk +avm2-str-len+)) 0))
        nm
        (avm2-atom cpu (avm2-concat-str cpu pk (avm2-concat-str cpu (avm2-make-str-lit cpu "::") nm))))))

(defun avm2-define-class (cpu cidx sup chain)
  "the class record that newclass makes of class CIDX of the running unit, with superclass
   record SUP and the captured scopes CHAIN -> its address, or 0 without room"
  (declare (type avm2 cpu) (type u32 cidx sup chain))
  (let* ((rec (avm2-new-class cpu cidx))
         (obj (avm2-alloc-vals cpu +avm2-obj-header+)))
    (declare (type u32 rec obj))
    (when (or (= rec 0) (= obj 0)) (return-from avm2-define-class 0))
    (let ((inst (mem-read 32 (+ rec +avm2-cls-inst+)))
          (cinfo (mem-read 32 (+ rec +avm2-cls-cinfo+)))
          (svt 0) (vt 0))
      (declare (type u32 inst cinfo svt vt))
      (mem-write 32 (+ rec +avm2-cls-sup+) sup)
      (mem-write 32 (+ rec +avm2-cls-obj+) obj)
      (mem-write 32 (+ rec +avm2-cls-family+) (avm2-class-family sup))
      (when (/= sup 0)
        (mem-write 32 (+ rec +avm2-cls-flags+)
                   (logior (mem-read 32 (+ rec +avm2-cls-flags+))
                           (logand (mem-read 32 (+ sup +avm2-cls-flags+)) +cf-indexed+))))
      (mem-write 32 (+ rec +avm2-cls-name+)
                 (avm2-qname-atom cpu (avm2-abc cpu) (mem-read 32 (+ inst abc-i-name))))
      ;; its methods see the captured scopes, then the class object. The static ones see only the
      ;; captured scopes: each puts the class object on its own scope stack
      (mem-write 32 (+ rec +avm2-cls-schain+) chain)
      (mem-write 32 (+ rec +avm2-cls-chain+) (avm2-chain-add cpu chain +t-cls+ (wrap 64 rec)))
      (setq vt (avm2-vt-build cpu rec (if (= sup 0) 0 (mem-read 32 (+ sup +avm2-cls-vt+)))
                              (mem-read 32 (+ inst abc-i-traits)) (mem-read 32 (+ inst abc-i-ntraits))))
      (setq svt (avm2-vt-build cpu rec 0
                               (mem-read 32 (+ cinfo abc-c-traits)) (mem-read 32 (+ cinfo abc-c-ntraits))))
      (when (or (= vt 0) (= svt 0)) (return-from avm2-define-class 0))
      (mem-write 32 (+ rec +avm2-cls-vt+) vt)
      (mem-write 32 (+ rec +avm2-cls-svt+) svt)
      (if (= (avm2-vt-fill-slots cpu svt obj) 1) rec 0))))

(defun avm2-unit-intfs (cpu unit)
  "note the namespaces of the interfaces of UNIT, before any script of it runs -> 1, or 0 without room"
  (declare (type avm2 cpu) (type u32 unit))
  (dotimes (i (mem-read 32 (+ unit abc-ix-nclass)) 1)
    (let ((inst (+ (mem-read 32 (+ unit abc-ix-insts)) (* i abc-inst-size))))
      (declare (type u32 inst))
      (when (/= (logand (mem-read 32 (+ inst abc-i-flags)) 4) 0)
        (let ((q (mem-read 32 (+ inst abc-i-traits))))
          (declare (type u32 q))
          (dotimes (k (mem-read 32 (+ inst abc-i-ntraits)))
            (setq q (avm2-trait-next q #xFFFFFFFF))
            (when (= q 0) (return-from avm2-unit-intfs 0))
            (avm2-mn-static cpu unit *tr-name*)
            (when (= (avm2-intf-ns cpu *mn-ns*) 0) (return-from avm2-unit-intfs 0))))))))

(defun avm2-traits-class (cpu unit p nt)
  "a class record for objects that have only the NT traits at P of UNIT -> its address, or 0"
  (declare (type avm2 cpu) (type u32 unit p nt))
  (let ((rec (avm2-alloc cpu +avm2-cls-header+)))
    (declare (type u32 rec))
    (when (= rec 0) (return-from avm2-traits-class 0))
    (mem-write 32 (+ rec +avm2-cls-unit+) unit)
    (let ((vt (avm2-vt-build cpu rec 0 p nt)))
      (declare (type u32 vt))
      (mem-write 32 (+ rec +avm2-cls-vt+) vt)
      (if (= vt 0) 0 rec))))

(defun avm2-define-script (cpu unit k)
  "make the global object of script K of UNIT and enter its definitions in the domain, where
   the first definition of a name stays -> the script's class record, or 0"
  (declare (type avm2 cpu) (type u32 unit k))
  (let* ((scr (+ (mem-read 32 (+ unit abc-ix-scripts)) (* k abc-scr-size)))
         (rec (avm2-traits-class cpu unit (mem-read 32 (+ scr abc-sc-traits)) (mem-read 32 (+ scr abc-sc-ntraits))))
         (dom (mem-read 32 (+ unit abc-ix-dom))))
    (declare (type u32 scr rec dom))
    (when (or (= rec 0) (= dom 0)) (return-from avm2-define-script 0))
    (mem-write 32 (+ rec +avm2-cls-flags+) +cf-script+)
    (mem-write 32 (+ rec +avm2-cls-iinit+) (mem-read 32 (+ scr abc-sc-init)))
    (let ((g (avm2-make-obj cpu rec 0)) (vt (mem-read 32 (+ rec +avm2-cls-vt+))))
      (declare (type u32 g vt))
      (when (= g 0) (return-from avm2-define-script 0))
      (mem-write 32 (+ rec +avm2-cls-obj+) g)
      (dotimes (i (mem-read 32 (+ vt +vt-n+)))
        (let* ((e (+ (mem-read 32 (+ vt +vt-ents+)) (* i +ve-size+)))
               (atom (mem-read 32 (+ e +ve-atom+))) (ns (mem-read 32 (+ e +ve-ns+))))
          (declare (type u32 e atom ns))
          (when (and (/= atom 0) (= (avm2-vt-exact dom atom ns) 0))
            (let ((d (avm2-vt-add cpu dom atom ns)))
              (declare (type u32 d))
              (when (= d 0) (return-from avm2-define-script 0))
              (mem-write 32 (+ d +ve-slot+) rec)))))
      ;; its functions see the global object
      (mem-write 32 (+ rec +avm2-cls-chain+) (avm2-chain-add cpu 0 +t-obj+ (wrap 64 g)))
      (avm2-ic-reset)
      rec)))

;;; ---- scope chains ------------------------------------------------------------------

(defun avm2-chain-add (cpu chain tag val)
  "a copy of the scope chain record CHAIN (or 0) with one more scope -> its address, or 0"
  (declare (type avm2 cpu) (type u32 chain) (type u8 tag) (type u64 val))
  (let* ((n (if (= chain 0) 0 (mem-read 32 chain)))
         (c (avm2-alloc cpu (wrap 32 (+ +avm2-chain-header+ (* (+ n 1) +avm2-chain-ent+))))))
    (declare (type u32 n c))
    (when (/= c 0)
      (when (> n 0)
        (avm2-copy (+ c +avm2-chain-header+) (+ chain +avm2-chain-header+) (wrap 32 (* n +avm2-chain-ent+))))
      (mem-write 32 c (+ n 1))
      (mem-write 32 (+ c +avm2-chain-header+ (* n +avm2-chain-ent+)) tag)
      (mem-write 64 (+ c +avm2-chain-header+ (* n +avm2-chain-ent+) 8) val))
    c))

(defun avm2-chain-capture (cpu)
  "the scope chain record of the running frame: its captured scopes, then its own"
  (declare (type avm2 cpu))
  (let ((c (avm2-chain cpu)) (i (avm2-sb cpu)))
    (declare (type u32 c) (type u16 i))
    (loop while (< i (avm2-sc cpu)) do
      (setq c (avm2-chain-add cpu c (aref (avm2-stags cpu) i) (aref (avm2-svals cpu) i)))
      (setq i (wrap 16 (+ i 1))))
    c))

(defun avm2-chain-get (chain i)
  "read scope I of the chain record CHAIN into *AVM2-RES-...* -> 1, or 0"
  (declare (type u32 chain i))
  (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0)
  (if (or (= chain 0) (>= i (mem-read 32 chain)))
      0
      (let ((e (+ chain +avm2-chain-header+ (* i +avm2-chain-ent+))))
        (declare (type u32 e))
        (setq *avm2-res-tag* (wrap 8 (mem-read 32 e)) *avm2-res-val* (mem-read 64 (+ e 8)))
        1)))

;;; ---- function values ---------------------------------------------------------------

;;; a function object: an object record, then the fields below
(defconstant +avm2-fn-unit+ 56)
(defconstant +avm2-fn-method+ 60)
(defconstant +avm2-fn-chain+ 64)
(defconstant +avm2-fn-cls+ 68)          ; class record that owns the method, or 0
(defconstant +avm2-fn-rtag+ 72)         ; the bound receiver's tag plus one, or 0 for a closure
(defconstant +avm2-fn-native+ 76)       ; the string record of a native method's name, or 0
(defconstant +avm2-fn-rval+ 80)
(defconstant +avm2-fn-size+ 88)

(defun avm2-make-fn (cpu unit m chain cls rtag rval)
  "a function object of method M of UNIT; RTAG is the tag of a bound receiver plus one, or 0"
  (declare (type avm2 cpu) (type u32 unit m chain cls rtag) (type u64 rval))
  (let ((f (avm2-alloc cpu +avm2-fn-size+)))
    (declare (type u32 f))
    (when (/= f 0)
      (mem-write 32 (+ f +avm2-fn-unit+) unit)
      (mem-write 32 (+ f +avm2-fn-method+) m)
      (mem-write 32 (+ f +avm2-fn-chain+) chain)
      (mem-write 32 (+ f +avm2-fn-cls+) cls)
      (mem-write 32 (+ f +avm2-fn-rtag+) rtag)
      (mem-write 64 (+ f +avm2-fn-rval+) rval))
    f))

(defun avm2-fn-same (a b)
  "1 if the function values A and B are the same function: a method read two times from one
   object is one function"
  (declare (type u64 a b))
  (let ((x (wrap 32 a)) (y (wrap 32 b)))
    (declare (type u32 x y))
    (cond ((= a b) 1)
          ((or (< x 65536) (< y 65536)) 0)
          ((= (mem-read 32 (+ x +avm2-fn-rtag+)) 0) 0)
          (t (b2i (and (= (mem-read 32 (+ x +avm2-fn-unit+)) (mem-read 32 (+ y +avm2-fn-unit+)))
                       (= (mem-read 32 (+ x +avm2-fn-method+)) (mem-read 32 (+ y +avm2-fn-method+)))
                       (= (mem-read 32 (+ x +avm2-fn-rtag+)) (mem-read 32 (+ y +avm2-fn-rtag+)))
                       (= (avm2-str-eq (mem-read 32 (+ x +avm2-fn-native+)) (mem-read 32 (+ y +avm2-fn-native+))) 1)
                       (= (mem-read 64 (+ x +avm2-fn-rval+)) (mem-read 64 (+ y +avm2-fn-rval+)))))))))
