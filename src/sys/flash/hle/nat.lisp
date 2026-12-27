;;;; nat.lisp - AVM2 builtin classes at run time: their records, constants and members.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A builtin class has a table of its members. An entry's namespace is 0 for a member of the
;;;; instances and 1 for a static one, and its GET and SET words tell what a script can do.
;;;; The table is made at the first use of the class: most movies use a few of the classes.

(in-package :sys.flash)

(declaim (type u32 *nat-pos*))
(defparameter *nat-pos* 0)              ; reading place in the class table

(defun nat-u8 ()
  (let ((v (aref *cls-table* *nat-pos*)))
    (declare (type u8 v))
    (setq *nat-pos* (+ *nat-pos* 1))
    v))

(defun nat-u16 ()
  (let* ((a (nat-u8)) (b (nat-u8)))
    (declare (type u32 a b))
    (logior a (ash b 8))))

(defun nat-u64 ()
  (let ((v 0))
    (declare (type u64 v))
    (dotimes (i 8 v)
      (setq v (logior v (ash (wrap 64 (nat-u8)) (* 8 i)))))))

(defun nat-atom (cpu)
  "the atom of the text at the reading place, or 0 without room"
  (declare (type isa.avm2:avm2 cpu))
  (let ((n (nat-u8)) (b (isa.avm2:avm2-str-tmp cpu)))
    (declare (type u32 n b))
    (when (= b 0) (return-from nat-atom 0))
    (dotimes (i n) (mem-write 8 (+ b i) (nat-u8)))
    (isa.avm2:avm2-atom-bytes cpu b n)))

(defun nat-type (ty)
  "the type TY of the table as ISA.AVM2 has it: a code or a class record"
  (declare (type u32 ty))
  (if (< ty 16) ty (cls-rec (- ty 16))))

(defun nat-members (cpu rec)
  "enter the members at the reading place in REC -> 1, or 0 without room"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (let ((vt (isa.avm2:avm2-vt-new cpu 8)))
    (declare (type u32 vt))
    (when (= vt 0) (return-from nat-members 0))
    (mem-write 32 (+ rec isa.avm2:+avm2-cls-nat+) vt)
    (loop
      (let ((k (nat-u8)))
        (declare (type u32 k))
        (when (= k 0) (return 1))
        (let* ((ty (nat-u16)) (kind (logand k 7)) (a (nat-atom cpu))
               (e (if (= a 0) 0 (isa.avm2:avm2-vt-add cpu vt a (ash k -3)))))
          (declare (type u32 ty kind a e))
          (when (= e 0) (return 0))
          (mem-write 32 (+ e isa.avm2:+ve-kind+)
                     (case kind (1 isa.avm2:+vk-slot+) (2 isa.avm2:+vk-const+)
                       (3 isa.avm2:+vk-method+) (otherwise isa.avm2:+vk-accessor+)))
          (mem-write 32 (+ e isa.avm2:+ve-type+) (nat-type ty))
          (mem-write 32 (+ e isa.avm2:+ve-own+) rec)
          (mem-write 32 (+ e isa.avm2:+ve-get+) (if (= kind 5) 0 1))
          (mem-write 32 (+ e isa.avm2:+ve-set+) (if (or (= kind 1) (>= kind 5)) 1 0))
          (when (= kind 2)
            (let* ((tg (nat-u8)) (v (if (= tg isa.avm2:+t-str+) (wrap 64 (nat-atom cpu)) (nat-u64))))
              (declare (type u8 tg) (type u64 v))
              (isa.avm2:avm2-ent-put cpu (cls-word rec isa.avm2:+avm2-cls-obj+) a
                                     (logior tg isa.avm2:+ent-hidden+) v))))))))

(defun hle-avm2-class-load (cpu rec)
  "make the member table of the builtin class REC if it is not made yet -> its address, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (let ((v (cls-word rec isa.avm2:+avm2-cls-nat+)))
    (declare (type u32 v))
    ;; an odd word is twice the place in the class table, plus 1
    (when (= (logand v 1) 1)
      (setq *nat-pos* (ash v -1))
      (when (= (nat-members cpu rec) 0) (stop +rt-no-heap+ 0))
      (setq v (cls-word rec isa.avm2:+avm2-cls-nat+)))
    v))

(defun hle-avm2-classes (cpu)
  "make the record of every builtin class and enter it in the domain -> 1, or 0 without room"
  (declare (type isa.avm2:avm2 cpu))
  (let ((dom (isa.avm2:avm2-vt-new cpu 1024))
        (more (vm2-new-builtin cpu 0 0 0 isa.avm2:+cf-shared+))
        (n 0))
    (declare (type u32 dom more n))
    (setq *cls-recs* (isa.avm2:avm2-alloc cpu (* +cls-n+ isa.avm2:+avm2-cls-header+))
          *vm2-native-dom* dom *hle-more-class* more *nat-pos* 0)
    (when (or (= dom 0) (= more 0) (= *cls-recs* 0)) (return-from hle-avm2-classes 0))
    (loop
      (let ((f (nat-u8)))
        (declare (type u32 f))
        (when (= f 255) (return))
        (setq n (+ n 1))
        (let* ((sup (nat-u16)) (fam (nat-u16)) (size (nat-u16)) (if0 (nat-u16)) (if1 (nat-u16)) (pk (nat-atom cpu)) (nm (nat-atom cpu))
               (rec (cls-rec n)) (e (if (or (= pk 0) (= nm 0)) 0 (isa.avm2:avm2-vt-add cpu dom nm pk)))
               (name (if (= (hle-str-len pk) 0) nm (isa.avm2:avm2-qname-join cpu pk nm))))
          (declare (type u32 sup fam size if0 if1 pk nm rec e name))
          (when (or (= e 0) (= name 0)
                    (= (vm2-fill-builtin cpu rec name (if (= sup 0) 0 (cls-rec sup))
                                         (if (= fam 0) more (cls-rec fam))
                                         (logior (if (/= (logand f 1) 0) isa.avm2:+cf-sealed+ 0)
                                                 (if (/= (logand f 2) 0) isa.avm2:+cf-interface+ 0)
                                                 (if (/= (logand f 4) 0) isa.avm2:+cf-final+ 0)
                                                 (if (/= (logand f 8) 0) isa.avm2:+cf-indexed+ 0)))
                       0))
            (return-from hle-avm2-classes 0))
          (mem-write 32 (+ e isa.avm2:+ve-slot+) rec)
          (mem-write 32 (+ rec isa.avm2:+avm2-cls-if0+) (if (= if0 0) 0 (cls-rec if0)))
          (mem-write 32 (+ rec isa.avm2:+avm2-cls-if1+) (if (= if1 0) 0 (cls-rec if1)))
          (mem-write 32 (+ rec isa.avm2:+avm2-cls-nat+) (logior (ash *nat-pos* 1) 1))
          (setq *nat-pos* (+ *nat-pos* size)))))
    (cls-groups-set)
    (mem-write 32 (+ more isa.avm2:+avm2-cls-sup+) *hle-object-class*)
    (setf (isa.avm2:avm2-array-class cpu) *hle-array-class*)
    (setq isa.avm2:*avm2-dom* (vm2-dom-copy cpu dom))
    (b2i (/= isa.avm2:*avm2-dom* 0))))

(defun nat-member (cpu rec atom static)
  "the entry of the member ATOM of the builtin class REC, or of its superclasses if STATIC is 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec atom static))
  (let ((c rec))
    (declare (type u32 c))
    (loop
      (when (or (= c 0) (= atom 0)) (return 0))
      (let ((vt (hle-avm2-class-load cpu c)))
        (declare (type u32 vt))
        (when (/= vt 0)
          (isa.avm2:do-vt-named (e vt atom)
            (when (= (cls-word e isa.avm2:+ve-ns+) static)
              ;; a class that overrides the setter alone keeps the getter of its superclass
              (when (and (= static 0) (= (cls-word e isa.avm2:+ve-get+) 0))
                (let ((up (nat-member cpu (cls-word c isa.avm2:+avm2-cls-sup+) atom 0)))
                  (declare (type u32 up))
                  (when (/= up 0) (mem-write 32 (+ e isa.avm2:+ve-get+) (cls-word up isa.avm2:+ve-get+)))))
              (return-from nat-member e)))))
      (when (= static 1) (return 0))
      (setq c (cls-word c isa.avm2:+avm2-cls-sup+)))))

(defun hle-avm2-member (cpu tag val atom)
  "the entry of the native member ATOM of (TAG, VAL), or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 atom))
  (cond ((<= tag isa.avm2:+t-null+) 0)
        ((= tag isa.avm2:+t-cls+) (nat-member cpu (wrap 32 val) atom 1))
        (t
         ;; the methods of a core class stand on its prototype too
         (let* ((c (vm2-proto-class cpu tag val)) (m (if (= c 0) 0 (nat-member cpu c atom 0))))
           (declare (type u32 c m))
           (if (and (/= m 0) (= (cls-word m isa.avm2:+ve-kind+) isa.avm2:+vk-method+))
               m
               (nat-member cpu (vm2-value-class cpu tag val) atom 0))))))

(defun nat-call0 (cpu tag val name)
  "call the native method NAME, a string record, of (TAG, VAL) without arguments
   -> 1 with *AVM2-RES-...*, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 name))
  (let ((sp (isa.avm2:avm2-sp cpu)) (h 0))
    (declare (type u16 sp) (type u32 h))
    (avm2-push-rt cpu tag val)
    (setq h (hle-avm2-call cpu tag val (+ name isa.avm2:+avm2-str-data+) (hle-str-len name) 0 1))
    (setf (isa.avm2:avm2-sp cpu) sp)
    (if (= h 1) (res (tag-at sp) (val-at sp)) 0)))

(defun hle-avm2-value-of (cpu tag val)
  "the primitive that a native valueOf gives, into *AVM2-RES-...* -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (if (/= tag isa.avm2:+t-obj+)
      0
      (let ((f (vm2-family (wrap 32 val))))
        (declare (type u32 f))
        (if (and (/= f 0) (or (= f *hle-date-class*) (= f *hle-string-class*)))
            (nat-call0 cpu tag val (lit "valueOf"))
            0))))

(defun hle-avm2-obj-str (cpu o)
  "the string that the native toString of O gives -> a string record, or 0 for a plain object's"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((f (vm2-family o)) (v (wrap 64 o)) (ob isa.avm2:+t-obj+))
    (declare (type u32 f) (type u64 v) (type u8 ob))
    (cond
      ((= (qname-p ob v) 1) (qname-str cpu o))
      ((or (= f 0) (= f *hle-more-class*)) 0)
      ((= f *hle-error-class*)
       (let ((n (if (= (vm2-read cpu ob v (lit "name")) 1)
                    (hle-avm2-val-to-str cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*) 0))
             (m 0))
         (declare (type u32 n m))
         (when (= *vm2-err* 1) (return-from hle-avm2-obj-str 0))
         (when (= (vm2-read cpu ob v (lit "message")) 1)
           (setq m (hle-avm2-val-to-str cpu isa.avm2:*avm2-res-tag* isa.avm2:*avm2-res-val*)))
         (if (= (hle-str-len m) 0) n (vm2-cat cpu (vm2-cat cpu n (lit ": ")) m))))
      ((or (= f *hle-point-class*) (= f *hle-rect-class*) (= f *hle-matrix-class*)
           (= f *hle-regexp-class*) (= f *hle-xml-class*) (= f *hle-xmllist-class*)
           (= f *hle-date-class*) (= f *hle-bytearray-class*) (= f *hle-string-class*))
       (if (and (= (nat-call0 cpu ob v (lit "toString")) 1)
                (= isa.avm2:*avm2-res-tag* isa.avm2:+t-str+))
           (wrap 32 isa.avm2:*avm2-res-val*)
           0))
      (t 0))))

(defun hle-avm2-xml-escape (cpu tag val attr)
  "the text of (TAG, VAL) with the markup characters escaped, for an attribute if ATTR is 1
   (ECMA-357 10.2.1.1, 10.2.1.2)"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 attr))
  (when (and (= attr 0) (= (vm2-xml-p tag val) 1))
    (return-from hle-avm2-xml-escape
      (if (= (nat-call0 cpu tag val (lit "toXMLString")) 1) (wrap 32 isa.avm2:*avm2-res-val*) (lit ""))))
  (let* ((s (hle-avm2-val-to-str cpu tag val)) (n (hle-str-len s)) (from 0) (out (lit "")))
    (declare (type u32 s n from out))
    (dotimes (i n)
      (let* ((c (mem-read 8 (+ s isa.avm2:+avm2-str-data+ i)))
             (r (cond ((= c 60) (lit "&lt;")) ((= c 38) (lit "&amp;"))
                      ((and (= c 62) (= attr 0)) (lit "&gt;"))
                      ((and (= c 34) (= attr 1)) (lit "&quot;"))
                      ((and (= c 10) (= attr 1)) (lit "&#xA;"))
                      ((and (= c 13) (= attr 1)) (lit "&#xD;"))
                      ((and (= c 9) (= attr 1)) (lit "&#x9;"))
                      (t 0))))
        (declare (type u32 c r))
        (when (/= r 0)
          (setq out (vm2-cat cpu (vm2-cat cpu out (isa.avm2:avm2-make-str cpu (+ s isa.avm2:+avm2-str-data+ from)
                                                                         (- i from)))
                             r)
                from (+ i 1)))))
    (if (= from 0)
        s
        (vm2-cat cpu out (isa.avm2:avm2-make-str cpu (+ s isa.avm2:+avm2-str-data+ from) (- n from))))))

(defun hle-avm2-bind-plain-root (cpu)
  "make the main timeline of a movie without a document class, a MovieClip -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu))
  (let ((o (isa.avm2:avm2-make-obj cpu *hle-display-class* 8)))
    (declare (type u32 o))
    (when (/= o 0)
      (setf (aref *mv-obj* 0) o)
      (hle-avm2-bind-root cpu o))
    0))
