;;;; qname.lisp - the AVM2 class QName: names that a script makes.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A QName keeps its two parts as the properties uri and localName ([RUFFLE]
;;;; core/src/avm2/globals/q_name.rs). The value of a Namespace is the atom of its URI.

(in-package :sys.flash)

(defun qname-p (tag val)
  "1 if (TAG, VAL) is a QName"
  (declare (type u8 tag) (type u64 val))
  (b2i (and (= tag isa.avm2:+t-obj+) (/= val 0) (/= *cls-recs* 0) (= (avm2-obj-cls (wrap 32 val)) (api-class "QName")))))

(defun qname-part (o key)
  "the string property KEY of the QName O, or 0 for null"
  (declare (type u32 o key))
  (if (and (= (hle-obj-find o key) 1) (= *rt-find-tag* isa.avm2:+t-str+)) (wrap 32 *rt-find-val*) 0))

(defun hle-qname-construct (cpu o ridx nargs)
  "the constructor of the QName O, with NARGS arguments above RIDX -> 1, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u16 ridx))
  (let* ((two (b2i (>= nargs 2))) (at (wrap 16 (+ ridx nargs))) (tg (if (= nargs 0) isa.avm2:+t-undef+ (tag-at at)))
         (vl (if (= nargs 0) 0 (val-at at))) (uri (lit "")) (name 0))
    (declare (type u32 two uri name) (type u16 at) (type u8 tg) (type u64 vl))
    (when (= two 1) (setq at (wrap 16 (+ ridx 2)) tg (tag-at at) vl (val-at at)))
    (cond
      ((= tg isa.avm2:+t-undef+) (setq name (lit "")))
      ((= (qname-p tg vl) 1)
       (setq name (qname-part (wrap 32 vl) (lit "localName")) uri (qname-part (wrap 32 vl) (lit "uri"))))
      (t (setq name (hle-avm2-val-to-str cpu tg vl))
         (when (= name 0) (return-from hle-qname-construct 0))
         (when (and (= two 0) (= (isa.avm2:avm2-str-eq name (lit "*")) 1)) (setq uri 0))))
    (when (= two 1)
      (let ((nt (tag-at (+ ridx 1))) (nv (val-at (+ ridx 1))))
        (declare (type u8 nt) (type u64 nv))
        (cond ((= nt isa.avm2:+t-null+) (setq uri 0))
              ((= nt isa.avm2:+t-undef+) (setq uri (lit "")))
              ((= (qname-p nt nv) 1) (setq uri (qname-part (wrap 32 nv) (lit "uri"))))
              (t (setq uri (hle-avm2-val-to-str cpu nt nv))
                 (when (= uri 0) (return-from hle-qname-construct 0))))))
    (isa.avm2:avm2-obj-set cpu o (lit "localName") isa.avm2:+t-str+ (wrap 64 name))
    (isa.avm2:avm2-obj-set cpu o (lit "uri") (if (= uri 0) isa.avm2:+t-null+ isa.avm2:+t-str+) (wrap 64 uri))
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
    (setq isa.avm2:*mn-ns* (if (= uri 0) isa.avm2:+ns-any+ (isa.avm2:avm2-atom cpu uri)) isa.avm2:*mn-set* 0)
    (vm2-name-value cpu isa.avm2:+t-str+ (wrap 64 name))))
