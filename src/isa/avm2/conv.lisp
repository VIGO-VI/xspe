;;;; conv.lisp - AVM2 coercion to a declared type, primitive strings, typed slots and for-in order.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; ToPrimitive of an object calls its valueOf or toString, which is guest code. An operation
;;;; that needs it raises :native with address 1 (the top operand), 2 (the top two) or 3 (the
;;;; top one, as a string). The machine replaces the operands and runs the operation again.

(in-package :isa.avm2)

(defun avm2-obj-tag (tag)
  "1 if TAG is that of an object, whose primitive value is made by a call"
  (declare (type u8 tag))
  (b2i (or (= tag +t-obj+) (= tag +t-arr+) (= tag +t-fn+) (= tag +t-cls+))))

(defun avm2-any-obj (ta tb)
  (declare (type u8 ta tb))
  (logior (avm2-obj-tag ta) (avm2-obj-tag tb)))

(declare-pure avm2-obj-tag avm2-any-obj)

(defun avm2-obj-flag (tag val flags)
  "1 if (TAG, VAL) is an object with one of FLAGS"
  (declare (type u8 tag) (type u64 val) (type u32 flags))
  (if (or (/= tag +t-obj+) (= val 0))
      0
      (with-isa (avm2) (b2i (/= (logand (mem 32 (+ (wrap 32 val) +avm2-obj-flags+)) flags) 0)))))

(defun avm2-eq-outside (ta va tb vb)
  "1 if equality cannot be told from the two values here: it needs ToPrimitive, or one of them is
   an XML, an XMLList, a QName or a Namespace, which compare by content (ECMA-357 11.5.1)"
  (declare (type u8 ta tb) (type u64 va vb))
  (b2i (or (= (avm2-eq-needs-prim ta tb) 1)
           (= (avm2-obj-flag ta va (logior +of-xml+ +of-name+)) 1)
           (= (avm2-obj-flag tb vb (logior +of-xml+ +of-name+)) 1))))

(defun avm2-eq-needs-prim (ta tb)
  "1 if equality compares an object with a primitive (ECMA-262 11.9.3, steps 20 and 21)"
  (declare (type u8 ta tb))
  (let ((oa (avm2-obj-tag ta)) (ob (avm2-obj-tag tb)))
    (declare (type u32 oa ob))
    (b2i (and (/= oa ob)
              (let ((p (if (= oa 1) tb ta)))
                (declare (type u8 p))
                (not (or (= p +t-undef+) (= p +t-null+) (= p +t-ns+))))))))

(defun avm2-prim-str (cpu tag val)
  "the string record of the primitive (TAG, VAL), or 0 without room"
  (declare (type avm2 cpu) (type u8 tag) (type u64 val))
  (cond
    ((= tag +t-str+) (wrap 32 val))
    ((= tag +t-undef+) (avm2-make-str-lit cpu "undefined"))
    ((= tag +t-null+) (avm2-make-str-lit cpu "null"))
    ((= tag +t-bool+) (if (/= val 0) (avm2-make-str-lit cpu "true") (avm2-make-str-lit cpu "false")))
    ((= tag +t-uint+) (avm2-index-str cpu (wrap 32 val)))
    ((and (= tag +t-int+) (>= (sext 32 val) 0)) (avm2-index-str cpu (wrap 32 val)))
    ((or (= tag +t-int+) (= tag +t-num+))
     (let ((b (avm2-str-tmp cpu)))
       (declare (type u32 b))
       (if (= b 0) 0 (avm2-make-str cpu b (f64-str (avm2-to-f64 tag val) b)))))
    ((= tag +t-ns+)
     (let ((a (logand (wrap 32 val) #xFFFFFFF8)))
       (declare (type u32 a))
       (if (or (= (logand val 3) 3) (< a 4096)) (avm2-make-str-lit cpu "") a)))
    (t (avm2-make-str-lit cpu "[object]"))))

(defun avm2-coerce-val (cpu tag val ty)
  "coerce (TAG, VAL) to the type TY into *AVM2-RES-...* ([AVM2] 5.4, coerce)
   -> 1, 0 if it needs ToPrimitive first, 2 for a value that is not of the type"
  (declare (type avm2 cpu) (type u8 tag) (type u64 val) (type u32 ty))
  (setq *avm2-res-tag* tag *avm2-res-val* val)
  (let ((nil-p (or (= tag +t-undef+) (= tag +t-null+))) (obj (avm2-obj-tag tag)))
    (declare (type u32 obj))
    (cond
      ((= ty +ty-any+) 1)
      ((= ty +ty-void+) (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0) 1)
      ((= ty +ty-bool+) (setq *avm2-res-val* (avm2-to-bool tag val) *avm2-res-tag* +t-bool+) 1)
      ((or (= ty +ty-int+) (= ty +ty-uint+) (= ty +ty-num+))
       (cond ((= obj 1) 0)
             ((= ty +ty-int+) (setq *avm2-res-val* (avm2-to-i32 tag val) *avm2-res-tag* +t-int+) 1)
             ((= ty +ty-uint+) (setq *avm2-res-val* (avm2-to-u32 tag val) *avm2-res-tag* +t-uint+) 1)
             (t (setq *avm2-res-val* (avm2-to-f64 tag val) *avm2-res-tag* +t-num+) 1)))
      (nil-p (setq *avm2-res-tag* +t-null+ *avm2-res-val* 0) 1)
      ((= ty +ty-str+)
       (cond ((= obj 1) 0)
             (t (setq *avm2-res-val* (avm2-prim-str cpu tag val) *avm2-res-tag* +t-str+) 1)))
      ((or (= ty +ty-obj+) (= ty +ty-later+)) 1)
      ((= (avm2-is-type cpu tag val ty) 1) 1)
      ;; an object that the kit made without a class of its own is taken for any builtin class
      ((and (> ty 255) (= (mem-read 32 (+ ty +avm2-cls-inst+)) 0) (= obj 1)
            (let ((c (avm2-val-class cpu tag val)))
              (declare (type u32 c))
              (or (= c 0) (/= (logand (mem-read 32 (+ c +avm2-cls-flags+)) +cf-shared+) 0))))
       1)
      (t 2))))

(defun avm2-rec-type (cpu rec)
  "the type that the class value REC stands for"
  (declare (type avm2 cpu) (type u32 rec))
  (let ((r (if (= (mem-read 32 (+ rec +avm2-cls-inst+)) 0)
               (avm2-atom-type cpu (mem-read 32 (+ rec +avm2-cls-name+)))
               0)))
    (declare (type u32 r))
    (if (= r 0) rec r)))

;;; ---- typed slots -----------------------------------------------------------

(defun avm2-slot-type (cpu vt slot)
  "the type of slot SLOT of the table VT"
  (declare (type avm2 cpu) (type u32 vt slot))
  (when (or (= vt 0) (= slot 0) (> slot (mem-read 32 (+ vt +vt-nslots+)))) (return-from avm2-slot-type +ty-any+))
  ;; the pad word of a default slot keeps the entry that declares it
  (let* ((at (+ (mem-read 32 (+ vt +vt-defs+)) (* 16 (- slot 1)) 4))
         (e (mem-read 32 at)))
    (declare (type u32 at e))
    (when (= e 0)
      (dotimes (i (mem-read 32 (+ vt +vt-n+)))
        (let ((x (+ (mem-read 32 (+ vt +vt-ents+)) (* i +ve-size+))))
          (declare (type u32 x))
          (when (and (<= (mem-read 32 (+ x +ve-kind+)) +vk-const+) (= (mem-read 32 (+ x +ve-slot+)) slot))
            (setq e x)
            (return))))
      (when (= e 0) (return-from avm2-slot-type +ty-any+))
      (mem-write 32 at e))
    (avm2-mn-type cpu (mem-read 32 (+ (mem-read 32 (+ e +ve-own+)) +avm2-cls-unit+))
                  (mem-read 32 (+ e +ve-type+)))))

(defun avm2-slot-store (cpu o vt slot tag val)
  "coerce (TAG, VAL) to the type of slot SLOT of O, whose table is VT, and store it
   -> as AVM2-COERCE-VAL"
  (declare (type avm2 cpu) (type u32 o vt slot) (type u8 tag) (type u64 val))
  (let ((r (avm2-coerce-val cpu tag val (avm2-slot-type cpu vt slot))))
    (declare (type u32 r))
    (when (= r 1) (avm2-obj-set-slot cpu o slot *avm2-res-tag* *avm2-res-val*))
    r))

(defun avm2-holder (cpu tag val)
  "the object record that keeps the slots and dynamic properties of (TAG, VAL), or 0"
  (declare (type avm2 cpu) (type u8 tag) (type u64 val) (ignore cpu))
  (let ((v (wrap 32 val)))
    (declare (type u32 v))
    (cond ((or (= tag +t-obj+) (= tag +t-arr+)) v)
          ((and (= tag +t-cls+) (/= v 0)) (mem-read 32 (+ v +avm2-cls-obj+)))
          ((and (= tag +t-fn+) (>= v 65536)) v)
          (t 0))))

(defun avm2-table-of (cpu tag val)
  "the trait table of the value (TAG, VAL), or 0"
  (declare (type avm2 cpu) (type u8 tag) (type u64 val))
  (if (= tag +t-cls+)
      (if (= val 0) 0 (mem-read 32 (+ (wrap 32 val) +avm2-cls-svt+)))
      (let ((c (avm2-val-class cpu tag val)))
        (declare (type u32 c))
        (if (= c 0) 0 (mem-read 32 (+ c +avm2-cls-vt+))))))

;;; ---- enumeration -------------------------------------------------------------

;;; Index I of an enumeration is element I - 1 of an indexed object up to its dense capacity,
;;; and then entry I - 1 - capacity. Capacity and entries do not move during a for-in unless
;;; the loop adds properties, whose place in the order is not defined (ECMA-262 12.6.4).

(defun avm2-iter-at (o i)
  "1 if index I, from 1, of the enumeration of O is a visible property"
  (declare (type u32 o i))
  (with-isa (avm2)
    (let* ((dc (mem 32 (+ o +avm2-obj-dcap+))) (k (- i 1)))
      (declare (type u32 dc k))
      (cond
        ((< k dc) (b2i (/= (mem 32 (+ (mem 32 (+ o +avm2-obj-elems+)) (* 16 k))) +t-hole+)))
        ((< (- k dc) (mem 32 (+ o +avm2-obj-count+)))
         (let ((e (+ (mem 32 (+ o +avm2-obj-ents+)) (* (- k dc) +avm2-ent-size+))))
           (declare (type u32 e))
           (b2i (and (/= (mem 32 (+ e +avm2-ent-key+)) 0)
                     (= (logand (mem 32 (+ e +avm2-ent-tag+)) +ent-hidden+) 0)))))
        (t 0)))))

(defun avm2-iter-next (o i)
  "the first enumeration index of O after I, or 0 at the end"
  (declare (type u32 o i))
  (if (= o 0)
      0
      (let ((end (with-isa (avm2) (wrap 32 (+ (mem 32 (+ o +avm2-obj-dcap+)) (mem 32 (+ o +avm2-obj-count+)))))))
        (declare (type u32 end))
        (loop
          (setq i (+ i 1))
          (when (> i end) (return 0))
          (when (= (avm2-iter-at o i) 1) (return i))))))

(defun avm2-iter-name (o i)
  "read the name at enumeration index I of O into *AVM2-RES-...* -> 1, or 0"
  (declare (type u32 o i))
  (setq *avm2-res-tag* +t-null+ *avm2-res-val* 0)
  (when (or (= o 0) (= i 0) (= (avm2-iter-at o i) 0)) (return-from avm2-iter-name 0))
  (with-isa (avm2)
    (let ((dc (mem 32 (+ o +avm2-obj-dcap+))) (k (- i 1)))
      (declare (type u32 dc k))
      (if (< k dc)
          (setq *avm2-res-tag* +t-int+ *avm2-res-val* k)
          (let* ((e (+ (mem 32 (+ o +avm2-obj-ents+)) (* (- k dc) +avm2-ent-size+)))
                 (kt (logand (ash (mem 32 (+ e +avm2-ent-tag+)) -16) 255))
                 (key (mem 32 (+ e +avm2-ent-key+))))
            (declare (type u32 e kt key))
            (setq *avm2-res-tag* (if (= kt 0) +t-str+ (wrap 8 kt)) *avm2-res-val* key)
            ;; a name that spells an index below 2^28 is that int [RUFFLE]
            (when (= kt 0)
              (let ((n (avm2-bytes-index (+ key +avm2-str-data+) (mem 32 (+ key +avm2-str-len+)))))
                (declare (type u32 n))
                (when (< n #x10000000)
                  (setq *avm2-res-tag* +t-int+ *avm2-res-val* n))))))
      1)))

(defun avm2-iter-value (o i)
  "read the value at enumeration index I of O into *AVM2-RES-...* -> 1, or 0"
  (declare (type u32 o i))
  (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0)
  (when (or (= o 0) (= i 0) (= (avm2-iter-at o i) 0)) (return-from avm2-iter-value 0))
  (with-isa (avm2)
    (let ((dc (mem 32 (+ o +avm2-obj-dcap+))) (k (- i 1)))
      (declare (type u32 dc k))
      (if (< k dc)
          (avm2-res-at (+ (mem 32 (+ o +avm2-obj-elems+)) (* 16 k)))
          (let ((e (+ (mem 32 (+ o +avm2-obj-ents+)) (* (- k dc) +avm2-ent-size+))))
            (declare (type u32 e))
            (setq *avm2-res-tag* (wrap 8 (mem 32 (+ e +avm2-ent-tag+)))
                  *avm2-res-val* (mem 64 (+ e +avm2-ent-val+)))
            1)))))
