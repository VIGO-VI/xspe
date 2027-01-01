;;;; qname.lisp - the AVM2 classes QName and Namespace: names that a script makes.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An object keeps its parts as properties: uri and localName, or uri and prefix ([RUFFLE]
;;;; core/src/avm2/globals/q_name.rs, namespace.rs). A namespace that the bytecode pushes is a value of
;;;; its own kind, whose payload is the atom of the URI with the kind in the low bits.

(in-package :sys.flash)

(defun qname-p (tag val)
  "1 if (TAG, VAL) is a QName"
  (declare (type u8 tag) (type u64 val))
  (b2i (and (= tag isa.avm2:+t-obj+) (/= val 0) (/= *hle-qname-class* 0)
            (= (avm2-obj-cls (wrap 32 val)) *hle-qname-class*))))

(defun ns-p (tag val)
  "1 if (TAG, VAL) is a namespace: a value of the bytecode or a Namespace object"
  (declare (type u8 tag) (type u64 val))
  (b2i (or (= tag isa.avm2:+t-ns+)
           (and (= tag isa.avm2:+t-obj+) (/= val 0) (/= *hle-namespace-class* 0)
                (= (avm2-obj-cls (wrap 32 val)) *hle-namespace-class*)))))

(defun qname-part (o key)
  "the string property KEY of the QName or Namespace O, or 0 for null and undefined"
  (declare (type u32 o key))
  (if (and (= (hle-obj-find o key) 1) (= *rt-find-tag* isa.avm2:+t-str+)) (wrap 32 *rt-find-val*) 0))

(defun name-part (cpu tag val key)
  "the atom of the part KEY of the QName or namespace (TAG, VAL), or 0 if it has none"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 key))
  (if (= tag isa.avm2:+t-ns+)
      (if (= key (lit "uri")) (logand (wrap 32 val) #xFFFFFFF8) 0)
      (let ((s (qname-part (wrap 32 val) key)))
        (declare (type u32 s))
        (if (= s 0) 0 (isa.avm2:avm2-atom cpu s)))))

(defun hle-avm2-ns-uri (cpu tag val)
  "the namespace that the value (TAG, VAL) is as a part of a name, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (cond ((= tag isa.avm2:+t-ns+) (wrap 32 val))
        ((= (ns-p tag val) 1) (name-part cpu tag val (lit "uri")))
        (t 0)))

(defun name-put (cpu o key s none)
  "set the part KEY of the name O to the string S, or to the value with the tag NONE for 0. A script
   enumerates the parts"
  (declare (type isa.avm2:avm2 cpu) (type u32 o key s) (type u8 none))
  (isa.avm2:avm2-ent-put cpu o key (if (= s 0) none isa.avm2:+t-str+) (wrap 64 s))
  nil)

(defun qname-set (cpu o uri name attr)
  "make O the QName of URI, 0 for any namespace, and NAME; ATTR is 1 for the name of an attribute"
  (declare (type isa.avm2:avm2 cpu) (type u32 o uri name attr))
  (name-put cpu o (lit "uri") uri isa.avm2:+t-null+)
  (name-put cpu o (lit "localName") name isa.avm2:+t-null+)
  (xo-set-data o attr isa.avm2:+of-name+)
  nil)

(defun qname-new (cpu uri name attr)
  (declare (type isa.avm2:avm2 cpu) (type u32 uri name attr))
  (let ((o (isa.avm2:avm2-make-obj cpu *hle-qname-class* 4)))
    (declare (type u32 o))
    (if (= o 0) (stop +rt-no-heap+ 0) (qname-set cpu o uri name attr))
    o))

(defun hle-qname-construct (cpu o ridx nargs)
  "the constructor of the QName O, with NARGS arguments above RIDX -> 1, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u16 ridx))
  (let* ((two (b2i (>= nargs 2))) (at (wrap 16 (+ ridx nargs))) (tg (if (= nargs 0) isa.avm2:+t-undef+ (tag-at at)))
         (vl (if (= nargs 0) 0 (val-at at))) (uri (lit "")) (name 0) (attr 0))
    (declare (type u32 two uri name attr) (type u16 at) (type u8 tg) (type u64 vl))
    (when (= two 1) (setq at (wrap 16 (+ ridx 2)) tg (tag-at at) vl (val-at at)))
    (cond
      ((= tg isa.avm2:+t-undef+) (setq name (lit "")))
      ((= (qname-p tg vl) 1)
       (setq name (qname-part (wrap 32 vl) (lit "localName")) uri (qname-part (wrap 32 vl) (lit "uri"))
             attr (xo-data (wrap 32 vl))))
      (t (setq name (hle-avm2-val-to-str cpu tg vl))
         (when (= name 0) (return-from hle-qname-construct 0))
         (when (and (= two 0) (= (isa.avm2:avm2-str-eq name (lit "*")) 1)) (setq uri 0))
         ;; a name alone is in the default XML namespace
         (when (and (= two 0) (/= uri 0) (/= (xq-default) 0)) (setq uri (xq-default)))))
    (when (= two 1)
      (let ((nt (tag-at (+ ridx 1))) (nv (val-at (+ ridx 1))))
        (declare (type u8 nt) (type u64 nv))
        (cond ((= nt isa.avm2:+t-null+) (setq uri 0))
              ((= nt isa.avm2:+t-undef+) (setq uri (lit "")))
              ((or (= (qname-p nt nv) 1) (= (ns-p nt nv) 1)) (setq uri (name-part cpu nt nv (lit "uri"))))
              (t (setq uri (hle-avm2-val-to-str cpu nt nv))
                 (when (= uri 0) (return-from hle-qname-construct 0))))))
    (qname-set cpu o uri name attr)
    1))

(defun qname-str (cpu o)
  "the text of the QName O: its name, after its URI and two colons if it has one"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((uri (qname-part o (lit "uri"))) (name (qname-part o (lit "localName"))))
    (declare (type u32 uri name))
    (cond ((= uri 0) (vm2-cat cpu (lit "*::") name))
          ((= (hle-str-len uri) 0) name)
          (t (vm2-cat cpu (vm2-cat cpu uri (lit "::")) name)))))

(defun hle-avm2-qname-load (cpu tag val)
  "make the QName (TAG, VAL) the loaded name, in its own namespace -> 1, or 0 for another value"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val))
  (when (= (qname-p tag val) 0) (return-from hle-avm2-qname-load 0))
  (let ((uri (qname-part (wrap 32 val) (lit "uri"))) (name (qname-part (wrap 32 val) (lit "localName"))))
    (declare (type u32 uri name))
    (setq isa.avm2:*mn-ns* (if (= uri 0) isa.avm2:+ns-any+ (isa.avm2:avm2-atom cpu uri)) isa.avm2:*mn-set* 0
          isa.avm2:*mn-attr* (logior isa.avm2:*mn-attr* (xo-data (wrap 32 val))))
    (vm2-name-value cpu isa.avm2:+t-str+ (wrap 64 name))
    (if (and (= uri 0) (= isa.avm2:*mn-atom* (lit "*")))
        (setq isa.avm2:*mn-atom* 0)
        (setq isa.avm2:*mn-ktag* tag isa.avm2:*mn-kval* val))
    1))

;;; ---- Namespace --------------------------------------------------------------------------------

(defun ns-set (cpu o prefix uri)
  (declare (type isa.avm2:avm2 cpu) (type u32 o prefix uri))
  (name-put cpu o (lit "uri") uri isa.avm2:+t-null+)
  (name-put cpu o (lit "prefix") prefix isa.avm2:+t-undef+)
  (xo-set-data o 0 isa.avm2:+of-name+)
  nil)

(defun ns-new (cpu prefix uri)
  "the Namespace of the strings PREFIX, 0 if it is not known, and URI"
  (declare (type isa.avm2:avm2 cpu) (type u32 prefix uri))
  (let ((o (isa.avm2:avm2-make-obj cpu *hle-namespace-class* 4)))
    (declare (type u32 o))
    (if (= o 0) (stop +rt-no-heap+ 0) (ns-set cpu o prefix uri))
    o))

(defun ns-fill (cpu o nargs t0 v0 t1 v1)
  "the constructor of the Namespace O with a URI, or a prefix and a URI (ECMA-357 13.2.2)
   -> 1, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u8 t0 t1) (type u64 v0 v1))
  (let* ((two (b2i (>= nargs 2))) (tg (if (= two 1) t1 t0)) (vl (if (= two 1) v1 v0)) (none (lit ""))
         (uri none) (prefix none))
    (declare (type u32 two none uri prefix) (type u8 tg) (type u64 vl))
    (when (= nargs 0) (ns-set cpu o none none) (return-from ns-fill 1))
    (cond
      ((and (= two 0) (= (ns-p tg vl) 1))
       (ns-set cpu o (name-part cpu tg vl (lit "prefix")) (name-part cpu tg vl (lit "uri")))
       (return-from ns-fill 1))
      ((and (= (qname-p tg vl) 1) (/= (name-part cpu tg vl (lit "uri")) 0))
       (setq uri (name-part cpu tg vl (lit "uri"))))
      (t (setq uri (hle-avm2-val-to-str cpu tg vl))
         (when (= *vm2-err* 1) (return-from ns-fill 0))
         (setq uri (isa.avm2:avm2-atom cpu uri))))
    (cond
      ((= two 0) (setq prefix (if (= uri none) none 0)))
      ((<= t0 isa.avm2:+t-null+) (setq prefix 0))
      (t (setq prefix (hle-avm2-val-to-str cpu t0 v0))
         (when (= *vm2-err* 1) (return-from ns-fill 0))
         (setq prefix (isa.avm2:avm2-atom cpu prefix))))
    (when (= two 1)
      (when (and (= uri none) (/= prefix none))
        (when (= prefix 0) (setq prefix (if (= t0 isa.avm2:+t-null+) (lit "null") (lit "undefined"))))
        (return-from ns-fill (xml-error 1098 "Illegal prefix " prefix " for no namespace.")))
      (when (and (/= prefix 0) (/= prefix none) (= (x-name-p prefix) 0)) (setq prefix 0)))
    (ns-set cpu o prefix uri)
    1))

(defun hle-ns-construct (cpu o ridx nargs)
  "the constructor of the Namespace O, with NARGS arguments above RIDX -> 1, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u16 ridx))
  (ns-fill cpu o nargs (if (> nargs 0) (tag-at (+ ridx 1)) isa.avm2:+t-undef+) (if (> nargs 0) (val-at (+ ridx 1)) 0)
           (if (> nargs 1) (tag-at (+ ridx 2)) isa.avm2:+t-undef+) (if (> nargs 1) (val-at (+ ridx 2)) 0)))

(defun ns-from (cpu nargs t0 v0 t1 v1)
  "the Namespace that the constructor makes of its arguments, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 nargs) (type u8 t0 t1) (type u64 v0 v1))
  (let ((o (ns-new cpu (lit "") (lit ""))))
    (declare (type u32 o))
    (if (or (= o 0) (= (ns-fill cpu o nargs t0 v0 t1 v1) 0)) 0 o)))
