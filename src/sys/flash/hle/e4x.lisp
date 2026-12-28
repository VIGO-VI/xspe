;;;; e4x.lisp - the node tree of AVM2's XML: names, namespaces, the parser and the printer.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [ECMA-357] (E4X) with the behaviour of Flash Player, as [RUFFLE] core/src/avm2/e4x.rs has it. A node,
;;;; a list of nodes, a namespace and a name are records of big-endian words in the collected heap. The
;;;; objects that a script sees are in xml.lisp.

(in-package :sys.flash)

(defmacro xn (rec field) `(mem-read 32 (+ ,rec ,field)))
(defmacro set-xn (rec field v) `(mem-write 32 (+ ,rec ,field) ,v))

;;; node
(defconstant +xn-kind+ 0)
(defconstant +xn-parent+ 4)
(defconstant +xn-name+ 8)               ; atom of the local name, or 0
(defconstant +xn-uri+ 12)               ; atom of the namespace's URI, or 0 for no namespace
(defconstant +xn-prefix+ 16)            ; atom of its prefix, or 0 if the prefix is not known
(defconstant +xn-text+ 20)              ; the string of every kind but an element
(defconstant +xn-attrs+ 24)             ; lists of an element
(defconstant +xn-kids+ 28)
(defconstant +xn-spaces+ 32)            ; the namespaces that it declares
(defconstant +xn-obj+ 36)               ; the XML object of the node, or 0 while no script saw it
(defconstant +xn-ntag+ 40)              ; the notification function: tag plus one, and its value
(defconstant +xn-nval+ 44)
(defconstant +xn-size+ 48)

(defconstant +xk-text+ 1)
(defconstant +xk-cdata+ 2)
(defconstant +xk-comment+ 3)
(defconstant +xk-pi+ 4)
(defconstant +xk-attr+ 5)
(defconstant +xk-elem+ 6)

;;; namespace
(defconstant +xs-prefix+ 0)
(defconstant +xs-uri+ 4)

;;; name: what the *MN-...* variables say, kept
(defconstant +xq-atom+ 0)               ; 0 is any name
(defconstant +xq-attr+ 4)
(defconstant +xq-ns+ 8)                 ; as *MN-NS*, if there is no set
(defconstant +xq-set+ 12)
(defconstant +xq-unit+ 16)
(defconstant +xq-pub+ 20)               ; 1 if the public namespace is there too
(defconstant +xq-one+ 24)               ; 1 for a qualified name
(defconstant +xq-size+ 28)

(defconstant +x-none+ #xFFFFFFFF)

;;; ---- lists ---------------------------------------------------------------------------
;;; A list is its length, its room and the items; 0 is an empty one.

(defmacro xv-at (v i) `(mem-read 32 (+ ,v 8 (* 4 ,i))))

(defun xv-n (v)
  (declare (type u32 v))
  (if (= v 0) 0 (mem-read 32 v)))

(defun xv-insert (cpu v at item)
  "put ITEM at place AT of the list V -> the list, which can have moved"
  (declare (type isa.avm2:avm2 cpu) (type u32 v at item))
  (let ((n (xv-n v)) (i 0))
    (declare (type u32 n i))
    (when (>= n (if (= v 0) 0 (mem-read 32 (+ v 4))))
      (let* ((room (max 4 (* 2 n))) (new (isa.avm2:avm2-alloc cpu (wrap 32 (+ 8 (* 4 room))))))
        (declare (type u32 room new))
        (when (= new 0) (stop +rt-no-heap+ 0) (return-from xv-insert v))
        (dotimes (k n) (mem-write 32 (+ new 8 (* 4 k)) (xv-at v k)))
        (mem-write 32 (+ new 4) room)
        (setq v new)))
    (setq i n)
    (loop while (> i at) do
      (mem-write 32 (+ v 8 (* 4 i)) (xv-at v (- i 1)))
      (setq i (- i 1)))
    (mem-write 32 (+ v 8 (* 4 at)) item)
    (mem-write 32 v (+ n 1))
    v))

(defun xv-push (cpu v item)
  (declare (type isa.avm2:avm2 cpu) (type u32 v item))
  (xv-insert cpu v (xv-n v) item))

(defun xv-remove (v at)
  (declare (type u32 v at))
  (let ((n (xv-n v)) (i at))
    (declare (type u32 n i))
    (when (< at n)
      (loop while (< (+ i 1) n) do
        (mem-write 32 (+ v 8 (* 4 i)) (xv-at v (+ i 1)))
        (setq i (+ i 1)))
      (mem-write 32 (+ v 8 (* 4 i)) 0)
      (mem-write 32 v (- n 1))))
  nil)

(defun xv-find (v item)
  "the place of ITEM in the list V, or +X-NONE+"
  (declare (type u32 v item))
  (dotimes (i (xv-n v) +x-none+)
    (when (= (xv-at v i) item) (return i))))

;;; ---- text ------------------------------------------------------------------------------

(declaim (type u32 *xb-ea* *xb-n* *xb-cap*))
(defparameter *xb-ea* 0)                ; the text that is being made
(defparameter *xb-n* 0)
(defparameter *xb-cap* 0)

(defun xb-bytes (cpu ea n)
  (declare (type isa.avm2:avm2 cpu) (type u32 ea n))
  (when (> (+ *xb-n* n) *xb-cap*)
    (let* ((cap (max 256 (* 2 *xb-cap*) (+ *xb-n* n))) (new (isa.avm2:avm2-alloc-bytes cpu (wrap 32 cap))))
      (declare (type u32 new) (type u64 cap))
      (when (= new 0) (stop +rt-no-heap+ 0) (return-from xb-bytes nil))
      (dotimes (i *xb-n*) (mem-write 8 (+ new i) (mem-read 8 (+ *xb-ea* i))))
      (setq *xb-ea* new *xb-cap* (wrap 32 cap))))
  (dotimes (i n) (mem-write 8 (+ *xb-ea* *xb-n* i) (mem-read 8 (+ ea i))))
  (setq *xb-n* (+ *xb-n* n))
  nil)

(defun xb-str (cpu s)
  (declare (type isa.avm2:avm2 cpu) (type u32 s))
  (when (/= s 0) (xb-bytes cpu (+ s isa.avm2:+avm2-str-data+) (hle-str-len s)))
  nil)

(defmacro xb-lit (s) `(xb-str cpu (lit ,s)))

(defun xb-spaces (cpu n)
  (declare (type isa.avm2:avm2 cpu) (type u32 n))
  (dotimes (i n) (xb-lit " "))
  nil)

(defun xb-esc (cpu s attr)
  "add the string S with the markup characters escaped, for an attribute if ATTR is 1
   (ECMA-357 10.2.1.1, 10.2.1.2)"
  (declare (type isa.avm2:avm2 cpu) (type u32 s attr))
  (let ((n (hle-str-len s)) (from 0) (ea (+ s isa.avm2:+avm2-str-data+)))
    (declare (type u32 n from ea))
    (dotimes (i n)
      (let* ((c (mem-read 8 (+ ea i)))
             (r (cond ((and (> c 62)) 0)
                      ((= c 60) (lit "&lt;")) ((= c 38) (lit "&amp;")) ((= c 0) (lit "&#x0;"))
                      ((and (= c 62) (= attr 0)) (lit "&gt;"))
                      ((= attr 0) 0)
                      ((= c 34) (lit "&quot;")) ((= c 10) (lit "&#xA;"))
                      ((= c 13) (lit "&#xD;")) ((= c 9) (lit "&#x9;"))
                      (t 0))))
        (declare (type u32 c r))
        (when (/= r 0)
          (xb-bytes cpu (+ ea from) (- i from))
          (xb-str cpu r)
          (setq from (+ i 1)))))
    (when (/= s 0) (xb-bytes cpu (+ ea from) (- n from))))
  nil)

(defun xb-code (cpu c)
  "add the character C as UTF-8"
  (declare (type isa.avm2:avm2 cpu) (type u32 c))
  (let ((b (isa.avm2:avm2-str-tmp cpu)) (n 1))
    (declare (type u32 b n))
    (when (= b 0) (return-from xb-code nil))
    (cond ((< c #x80) (mem-write 8 b c))
          ((< c #x800) (mem-write 8 b (logior #xC0 (ash c -6))) (setq n 2))
          ((< c #x10000) (mem-write 8 b (logior #xE0 (ash c -12))) (setq n 3))
          (t (mem-write 8 b (logior #xF0 (ash c -18))) (setq n 4)))
    (let ((k 1))
      (declare (type u32 k))
      (loop while (< k n) do
        (mem-write 8 (+ b k) (logior #x80 (logand (ash c (- (* 6 (- n 1 k)))) #x3F)))
        (setq k (+ k 1))))
    (xb-bytes cpu b n))
  nil)

(defun xb-start ()
  (setq *xb-n* 0)
  (when (> *xb-cap* 65536) (setq *xb-ea* 0 *xb-cap* 0))
  nil)

(defun xb-done (cpu)
  "the text that was made, as a string record"
  (declare (type isa.avm2:avm2 cpu))
  (if (= *xb-n* 0) (lit "") (isa.avm2:avm2-make-str cpu *xb-ea* *xb-n*)))

(defmacro x-space-p (c) `(member-code ,c 9 10 13 32))
(defmacro member-code (c &rest codes)
  (let ((v (gensym "C"))) `(let ((,v ,c)) (declare (type u32 ,v)) (or ,@(loop for k in codes collect `(= ,v ,k))))))

(defun x-white-p (s)
  "1 if the string S has only white characters"
  (declare (type u32 s))
  (dotimes (i (hle-str-len s) 1)
    (when (not (x-space-p (mem-read 8 (+ s isa.avm2:+avm2-str-data+ i)))) (return 0))))

(defun x-name-start-cp-p (cp)
  "1 if Unicode code point CP is an XML 1.0 NameStartChar excluding ':' [ECMA-357]"
  (declare (type u32 cp))
  (b2i (or (<= 65 cp 90) (<= 97 cp 122) (= cp 95)
           (<= #xC0 cp #xD6) (<= #xD8 cp #xF6) (<= #xF8 cp #x2FF)
           (<= #x370 cp #x37D) (<= #x37F cp #x1FFF)
           (<= #x200C cp #x200D) (<= #x2070 cp #x218F) (<= #x2C00 cp #x2FEF)
           (<= #x3001 cp #xD7FF) (<= #xF900 cp #xFDCF)
           (<= #xFDF0 cp #xFFFD) (<= #x10000 cp #xEFFFF))))

(defun x-name-char-cp-p (cp)
  "1 if Unicode code point CP is an XML 1.0 NameChar excluding ':' [ECMA-357]"
  (declare (type u32 cp))
  (b2i (or (= (x-name-start-cp-p cp) 1)
           (= cp 45) (= cp 46) (<= 48 cp 57) (= cp #xB7)
           (<= #x300 cp #x36F) (<= #x203F cp #x2040))))

(defun x-name-p (s)
  "1 if UTF-8 string S is an XML NCName (XML 1.0 5th ed. without ':') [ECMA-357, RUFFLE]"
  (declare (type u32 s))
  (let ((n (hle-str-len s)) (pos 0) (first 1))
    (declare (type u32 n pos) (type u8 first))
    (when (= n 0) (return-from x-name-p 0))
    (loop while (< pos n) do
      (let* ((b0 (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos)))
             (cp 0) (step 1))
        (declare (type u32 b0 cp step))
        (cond
          ((< b0 #x80) (setq cp b0 step 1))
          ((and (= (logand b0 #xE0) #xC0) (<= (+ pos 2) n)
                (= (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 1)) #xC0) #x80))
           (setq cp (logior (ash (logand b0 #x1F) 6)
                            (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 1)) #x3F))
                 step 2))
          ((and (= (logand b0 #xF0) #xE0) (<= (+ pos 3) n)
                (= (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 1)) #xC0) #x80)
                (= (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 2)) #xC0) #x80))
           (setq cp (logior (ash (logand b0 #x0F) 12)
                            (ash (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 1)) #x3F) 6)
                            (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 2)) #x3F))
                 step 3))
          ((and (= (logand b0 #xF8) #xF0) (<= (+ pos 4) n)
                (= (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 1)) #xC0) #x80)
                (= (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 2)) #xC0) #x80)
                (= (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 3)) #xC0) #x80))
           (setq cp (logior (ash (logand b0 #x07) 18)
                            (ash (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 1)) #x3F) 12)
                            (ash (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 2)) #x3F) 6)
                            (logand (mem-read 8 (+ s isa.avm2:+avm2-str-data+ pos 3)) #x3F))
                 step 4))
          (t (return-from x-name-p 0)))
        (when (= (if (= first 1) (x-name-start-cp-p cp) (x-name-char-cp-p cp)) 0)
          (return-from x-name-p 0))
        (setq pos (+ pos step) first 0)))
    1))

;;; ---- errors of the natives ---------------------------------------------------------------

(defun xml-throw (cpu id msg)
  "leave a TypeError, or an ArgumentError for a wrong count, for the caller of the native -> 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 id msg))
  (let ((o (vm2-make-error cpu (if (= id 1063) (lit "ArgumentError") (lit "TypeError"))
                           (vm2-cat cpu (vm2-cat cpu (vm2-cat cpu (lit "Error #") (isa.avm2:avm2-index-str cpu id))
                                                 (lit ": "))
                                    msg)
                           id)))
    (declare (type u32 o))
    (setf (isa.avm2:avm2-xtag cpu) isa.avm2:+t-obj+ (isa.avm2:avm2-xval cpu) (wrap 64 o))
    (setq *vm2-err* 1)
    0))

(defmacro xml-error (id &rest parts) `(xml-throw cpu ,id ,(cat-form parts)))

;;; ---- nodes -----------------------------------------------------------------------------------

(defun xn-new (cpu kind name uri prefix text)
  (declare (type isa.avm2:avm2 cpu) (type u32 kind name uri prefix text))
  (let ((n (isa.avm2:avm2-alloc cpu +xn-size+)))
    (declare (type u32 n))
    (when (= n 0) (stop +rt-no-heap+ 0) (return-from xn-new 0))
    (set-xn n +xn-kind+ kind)
    (set-xn n +xn-name+ name)
    (set-xn n +xn-uri+ uri)
    (set-xn n +xn-prefix+ prefix)
    (set-xn n +xn-text+ text)
    n))

(defmacro xn-elem-p (n) `(= (xn ,n +xn-kind+) +xk-elem+))
(defmacro xn-text-p (n) `(<= (xn ,n +xn-kind+) +xk-cdata+))

(defun xs-new (cpu prefix uri)
  (declare (type isa.avm2:avm2 cpu) (type u32 prefix uri))
  (let ((s (isa.avm2:avm2-alloc cpu 8)))
    (declare (type u32 s))
    (when (= s 0) (stop +rt-no-heap+ 0) (return-from xs-new 0))
    (set-xn s +xs-prefix+ prefix)
    (set-xn s +xs-uri+ uri)
    s))

(defun xs-in (v prefix uri)
  "1 if the list V has the namespace of PREFIX and URI"
  (declare (type u32 v prefix uri))
  (dotimes (i (xv-n v) 0)
    (let ((s (xv-at v i)))
      (declare (type u32 s))
      (when (and (= (xn s +xs-prefix+) prefix) (= (xn s +xs-uri+) uri)) (return 1)))))

(defun xs-of-uri (v uri)
  "the first namespace of the list V that has URI, or 0"
  (declare (type u32 v uri))
  (dotimes (i (xv-n v) 0)
    (when (= (xn (xv-at v i) +xs-uri+) uri) (return (xv-at v i)))))

(defun xs-of-prefix (v prefix)
  "the first namespace of the list V that has PREFIX, or 0"
  (declare (type u32 v prefix))
  (dotimes (i (xv-n v) 0)
    (when (= (xn (xv-at v i) +xs-prefix+) prefix) (return (xv-at v i)))))

(defun xn-scope (cpu node)
  "the namespaces in scope at NODE, the nearest first"
  (declare (type isa.avm2:avm2 cpu) (type u32 node))
  (let ((out 0))
    (declare (type u32 out))
    (loop while (/= node 0) do
      (let ((v (xn node +xn-spaces+)))
        (declare (type u32 v))
        (dotimes (i (xv-n v))
          (let ((s (xv-at v i)))
            (declare (type u32 s))
            (when (= (if (/= (xn s +xs-prefix+) 0)
                         (xs-of-prefix out (xn s +xs-prefix+))
                         (xs-of-uri out (xn s +xs-uri+)))
                     0)
              (setq out (xv-push cpu out s))))))
      (setq node (xn node +xn-parent+)))
    out))

(defun xn-equal (a b)
  "1 if the nodes A and B have the same name and content (ECMA-357 9.1.1.9)"
  (declare (type u32 a b))
  (let ((ka (xn a +xn-kind+)) (kb (xn b +xn-kind+)))
    (declare (type u32 ka kb))
    (when (= a b) (return-from xn-equal 1))
    (when (= ka +xk-cdata+) (setq ka +xk-text+))
    (when (= kb +xk-cdata+) (setq kb +xk-text+))
    (when (or (/= ka kb) (/= (xn a +xn-name+) (xn b +xn-name+)) (/= (xn a +xn-uri+) (xn b +xn-uri+)))
      (return-from xn-equal 0))
    (when (/= ka +xk-elem+) (return-from xn-equal (isa.avm2:avm2-str-eq (xn a +xn-text+) (xn b +xn-text+))))
    (let ((ca (xn a +xn-kids+)) (cb (xn b +xn-kids+)) (ta (xn a +xn-attrs+)) (tb (xn b +xn-attrs+)))
      (declare (type u32 ca cb ta tb))
      (when (or (/= (xv-n ca) (xv-n cb)) (/= (xv-n ta) (xv-n tb))) (return-from xn-equal 0))
      (dotimes (i (xv-n ta))
        (let ((hit 0))
          (declare (type u32 hit))
          (dotimes (k (xv-n tb))
            (when (= (xn-equal (xv-at ta i) (xv-at tb k)) 1) (setq hit 1) (return)))
          (when (= hit 0) (return-from xn-equal 0))))
      (dotimes (i (xv-n ca) 1)
        (when (= (xn-equal (xv-at ca i) (xv-at cb i)) 0) (return 0))))))

(defun xn-copy (cpu node)
  "a copy of NODE and all below it, without a parent"
  (declare (type isa.avm2:avm2 cpu) (type u32 node))
  (let ((n (xn-new cpu (xn node +xn-kind+) (xn node +xn-name+) (xn node +xn-uri+) (xn node +xn-prefix+)
                   (xn node +xn-text+)))
        (at (xn node +xn-attrs+)) (ks (xn node +xn-kids+)) (ss (xn node +xn-spaces+)))
    (declare (type u32 n at ks ss))
    (when (= n 0) (return-from xn-copy 0))
    (dotimes (i (xv-n at)) (xn-add cpu n +xn-attrs+ (xn-copy cpu (xv-at at i))))
    (dotimes (i (xv-n ks)) (xn-add cpu n +xn-kids+ (xn-copy cpu (xv-at ks i))))
    (dotimes (i (xv-n ss)) (set-xn n +xn-spaces+ (xv-push cpu (xn n +xn-spaces+) (xv-at ss i))))
    n))

(defun xn-add-at (cpu node field at child)
  "put CHILD at place AT of the attributes or children of NODE"
  (declare (type isa.avm2:avm2 cpu) (type u32 node field at child))
  (when (/= child 0)
    (set-xn child +xn-parent+ node)
    (set-xn node field (xv-insert cpu (xn node field) at child)))
  nil)

(defun xn-add (cpu node field child)
  (declare (type isa.avm2:avm2 cpu) (type u32 node field child))
  (xn-add-at cpu node field (xv-n (xn node field)) child))

(defun xn-drop-at (node field at)
  "take the attribute or child at place AT from NODE"
  (declare (type u32 node field at))
  (when (< at (xv-n (xn node field)))
    (set-xn (xv-at (xn node field) at) +xn-parent+ 0)
    (xv-remove (xn node field) at))
  nil)

(defun xn-put-at (cpu node at child)
  "put CHILD in the place of child AT of NODE, or after the last one"
  (declare (type isa.avm2:avm2 cpu) (type u32 node at child))
  (let ((v (xn node +xn-kids+)))
    (declare (type u32 v))
    (cond ((>= at (xv-n v)) (xn-add cpu node +xn-kids+ child))
          (t (set-xn (xv-at v at) +xn-parent+ 0)
             (set-xn child +xn-parent+ node)
             (mem-write 32 (+ v 8 (* 4 at)) child))))
  nil)

(defun xn-simple-p (node)
  "1 if NODE has simple content (ECMA-357 13.4.4.16)"
  (declare (type u32 node))
  (let ((k (xn node +xn-kind+)) (v (xn node +xn-kids+)))
    (declare (type u32 k v))
    (cond ((= k +xk-elem+) (dotimes (i (xv-n v) 1) (when (xn-elem-p (xv-at v i)) (return 0))))
          (t (b2i (or (<= k +xk-cdata+) (= k +xk-attr+)))))))

(defun xn-inside-p (node other)
  "1 if NODE is OTHER or lies below it"
  (declare (type u32 node other))
  (loop
    (when (= node 0) (return 0))
    (when (= node other) (return 1))
    (setq node (xn node +xn-parent+))))

(defun xn-join-text (cpu node)
  "join the neighbouring texts below NODE and drop the white ones (XML.normalize)"
  (declare (type isa.avm2:avm2 cpu) (type u32 node))
  (let ((v (xn node +xn-kids+)) (i 0))
    (declare (type u32 v i))
    (loop while (< i (xv-n v)) do
      (let ((c (xv-at v i)))
        (declare (type u32 c))
        (cond
          ((xn-elem-p c) (xn-join-text cpu c) (setq i (+ i 1)))
          ((xn-text-p c)
           (loop while (and (< (+ i 1) (xv-n v)) (xn-text-p (xv-at v (+ i 1)))) do
             (set-xn c +xn-text+ (vm2-cat cpu (xn c +xn-text+) (xn (xv-at v (+ i 1)) +xn-text+)))
             (xn-drop-at node +xn-kids+ (+ i 1)))
           (if (= (x-white-p (xn c +xn-text+)) 1)
               (xn-drop-at node +xn-kids+ i)
               (setq i (+ i 1))))
          (t (setq i (+ i 1)))))))
  nil)

(defun xn-declare (cpu node prefix uri)
  "add the namespace of PREFIX and URI to those of the element NODE (ECMA-357 9.1.1.13)"
  (declare (type isa.avm2:avm2 cpu) (type u32 node prefix uri))
  (when (or (not (xn-elem-p node)) (= prefix 0)
            (and (= prefix (lit "")) (or (= (xn node +xn-uri+) 0) (= (xn node +xn-uri+) (lit "")))))
    (return-from xn-declare nil))
  (let* ((v (xn node +xn-spaces+)) (s (xs-of-prefix v prefix)) (at (xn node +xn-attrs+)))
    (declare (type u32 v s at))
    (when (and (/= s 0) (/= (xn s +xs-uri+) uri)) (xv-remove v (xv-find v s)))
    (set-xn node +xn-spaces+ (xv-push cpu v (xs-new cpu prefix uri)))
    ;; a name that had this prefix finds another one when it is printed
    (when (= (xn node +xn-prefix+) prefix) (set-xn node +xn-prefix+ 0))
    (dotimes (i (xv-n at))
      (when (= (xn (xv-at at i) +xn-prefix+) prefix) (set-xn (xv-at at i) +xn-prefix+ 0))))
  nil)

;;; ---- names ------------------------------------------------------------------------------------

(defun xq-new (cpu atom attr ns)
  "the name ATOM, or any name for 0, in the namespace NS alone"
  (declare (type isa.avm2:avm2 cpu) (type u32 atom attr ns))
  (let ((q (isa.avm2:avm2-alloc cpu +xq-size+)))
    (declare (type u32 q))
    (when (= q 0) (stop +rt-no-heap+ 0) (return-from xq-new 0))
    (set-xn q +xq-atom+ atom)
    (set-xn q +xq-attr+ attr)
    (set-xn q +xq-ns+ ns)
    q))

(defmacro xq-any () `(xq-new cpu 0 0 isa.avm2:+ns-any+))

(defun xq-loaded (cpu)
  "the loaded name"
  (declare (type isa.avm2:avm2 cpu))
  (let ((q (xq-new cpu (vm2-atom cpu) isa.avm2:*mn-attr* isa.avm2:*mn-ns*)) (set isa.avm2:*mn-set*))
    (declare (type u32 q set))
    (when (= q 0) (return-from xq-loaded 0))
    (cond
      ((= set 0) (set-xn q +xq-one+ 1))
      ((= (abc-u30-at set #xFFFFFFFF) 1)
       (set-xn q +xq-ns+ (isa.avm2:avm2-ns-id cpu isa.avm2:*mn-unit* (abc-u30-at *abc-pos* #xFFFFFFFF))))
      (t (set-xn q +xq-set+ set) (set-xn q +xq-unit+ isa.avm2:*mn-unit*)))
    q))

(defmacro xq-any-ns-p (q) `(and (= (xn ,q +xq-set+) 0) (= (xn ,q +xq-pub+) 0) (= (xn ,q +xq-ns+) isa.avm2:+ns-any+)))

(defun xq-ns-hit (cpu q uri)
  "bit 0: a namespace of the name Q is public; bit 1: one of them has URI, or no URI for 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 q uri))
  (let ((none (lit "")) (r 0) (set (xn q +xq-set+)) (n 1) (p 0))
    (declare (type u32 none r set n p))
    (when (= uri 0) (setq uri none))
    (when (= (xn q +xq-pub+) 1) (setq r (if (= uri none) 3 1)))
    (when (/= set 0) (setq n (abc-u30-at set #xFFFFFFFF) p *abc-pos*))
    (dotimes (i n r)
      (let ((ns (xn q +xq-ns+)))
        (declare (type u32 ns))
        (when (/= set 0)
          (setq ns (abc-u30-at p #xFFFFFFFF) p *abc-pos*
                ns (isa.avm2:avm2-ns-id cpu (xn q +xq-unit+) ns)))
        (when (= (logand ns 7) 0) (setq r (logior r 1)))
        ;; the kinds 1 and 2 have a URI too
        (when (and (<= (logand ns 7) 2) (= (logand ns #xFFFFFFF8) uri)) (setq r (logior r 2)))))))

(defun xq-uri (cpu q)
  "the URI that the name Q gives explicitly, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 q))
  (let ((ns (xn q +xq-ns+)))
    (declare (type u32 ns))
    (if (or (/= (xn q +xq-set+) 0) (= (xn q +xq-pub+) 1) (/= (logand ns 7) 0) (= ns (lit ""))) 0 ns)))

(defun xq-default ()
  "the default XML namespace of the running method, or 0"
  (let ((cpu *rt-avm2*))
    (declare (type isa.avm2:avm2 cpu))
    (wrap 32 (link-at isa.avm2:+link-dxns+))))

(defun xq-new-uri (cpu q)
  "the namespace of an element that the name Q makes, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 q))
  (let ((u (xq-uri cpu q)))
    (declare (type u32 u))
    (if (/= u 0) u (xq-default))))

(defun xq-index (q)
  "the index that the name Q spells, or +X-NONE+"
  (declare (type u32 q))
  (let ((a (xn q +xq-atom+)))
    (declare (type u32 a))
    (if (= a 0) +x-none+ (isa.avm2:avm2-bytes-index (+ a isa.avm2:+avm2-str-data+) (hle-str-len a)))))

(defun xq-text (cpu s)
  "the name that the string S spells: @name, @*, * or a name in no namespace"
  (declare (type isa.avm2:avm2 cpu) (type u32 s))
  (let* ((ea (+ s isa.avm2:+avm2-str-data+)) (n (hle-str-len s)) (at (b2i (and (> n 0) (= (mem-read 8 ea) 64)))))
    (declare (type u32 ea n at))
    (if (and (= (- n at) 1) (= (mem-read 8 (+ ea at)) 42))
        (xq-new cpu 0 at isa.avm2:+ns-any+)
        (xq-new cpu (isa.avm2:avm2-atom-bytes cpu (+ ea at) (- n at)) at (lit "")))))

(defun xq-input (cpu q)
  "the name Q as XML looks it up: with the default namespace, or the public one too"
  (declare (type isa.avm2:avm2 cpu) (type u32 q))
  (when (or (= q 0) (= (xn q +xq-atom+) 0) (= (xn q +xq-attr+) 1) (xq-any-ns-p q) (/= (xq-uri cpu q) 0))
    (return-from xq-input q))
  (let ((r (xq-text cpu (xn q +xq-atom+))) (d (xq-default)))
    (declare (type u32 r d))
    (when (or (= r 0) (xq-any-ns-p r)) (return-from xq-input r))
    (cond ((/= d 0) (set-xn r +xq-ns+ d))
          (t (set-xn r +xq-ns+ (xn q +xq-ns+))
             (set-xn r +xq-set+ (xn q +xq-set+))
             (set-xn r +xq-unit+ (xn q +xq-unit+))
             (set-xn r +xq-pub+ 1)))
    r))

(defun xq-value (cpu tag val attr)
  "the name that the value (TAG, VAL) of a method's argument gives, an attribute's if ATTR is 1
   -> a name, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 attr))
  (let ((q 0))
    (declare (type u32 q))
    (cond
      ((<= tag isa.avm2:+t-null+)
       (return-from xq-value (xml-error 1010 "A term is undefined and has no properties.")))
      ((= (qname-p tag val) 1)
       (let ((uri (qname-part (wrap 32 val) (lit "uri"))) (name (qname-part (wrap 32 val) (lit "localName"))))
         (declare (type u32 uri name))
         (setq name (isa.avm2:avm2-atom cpu name))
         (setq q (xq-new cpu (if (and (= uri 0) (= name (lit "*"))) 0 name) (xo-data (wrap 32 val))
                         (if (= uri 0) isa.avm2:+ns-any+ (isa.avm2:avm2-atom cpu uri))))
         (when (/= q 0) (set-xn q +xq-one+ (b2i (/= uri 0))))))
      (t (let ((s (hle-avm2-val-to-str cpu tag val)))
           (declare (type u32 s))
           (when (or (= s 0) (= *vm2-err* 1)) (return-from xq-value 0))
           (setq q (xq-text cpu s)))))
    (when (and (= attr 1) (/= q 0)) (set-xn q +xq-attr+ 1))
    q))

(defun xn-match (cpu node q)
  "1 if NODE has the name Q"
  (declare (type isa.avm2:avm2 cpu) (type u32 node q))
  (let ((name (xn node +xn-name+)) (a (xn q +xq-atom+)))
    (declare (type u32 name a))
    (cond
      ((/= (b2i (= (xn node +xn-kind+) +xk-attr+)) (xn q +xq-attr+)) 0)
      ((and (= a 0) (= (xn q +xq-one+) 0)) 1)
      ((or (= name 0) (and (/= a 0) (/= a name))) 0)
      ((xq-any-ns-p q) 1)
      (t (let ((h (xq-ns-hit cpu q (xn node +xn-uri+))))
           (declare (type u32 h))
           (if (= (logand h 1) 0)
               (b2i (or (= (xn node +xn-uri+) 0) (= (xn node +xn-uri+) (lit ""))))
               (ash h -1)))))))

(defun xn-has (cpu node q)
  "1 if NODE has an attribute or a child of the name Q"
  (declare (type isa.avm2:avm2 cpu) (type u32 node q))
  (when (/= (xq-uri cpu q) 0) (return-from xn-has 0))
  (when (/= (xq-index q) +x-none+) (return-from xn-has (b2i (= (xq-index q) 0))))
  (let ((v (if (= (xn q +xq-attr+) 1) (xn node +xn-attrs+) (xn node +xn-kids+))))
    (declare (type u32 v))
    (dotimes (i (xv-n v) 0)
      (when (= (xn-match cpu (xv-at v i) q) 1) (return 1)))))

;;; ---- printing --------------------------------------------------------------------------------------

(defun x-prefix (cpu node outer own)
  "print the prefix that the namespace of NODE has in the lists OUTER and OWN"
  (declare (type isa.avm2:avm2 cpu) (type u32 node outer own))
  (let ((uri (xn node +xn-uri+)) (s 0))
    (declare (type u32 uri s))
    (when (/= uri 0)
      (setq s (xs-of-uri outer uri))
      (when (= s 0) (setq s (xs-of-uri own uri)))
      (when (and (/= s 0) (> (hle-str-len (xn s +xs-prefix+)) 0))
        (xb-str cpu (xn s +xs-prefix+))
        (xb-lit ":"))))
  nil)

(defun x-need-space (cpu node outer own)
  "the list OWN with the namespace of NODE, if neither list has its URI"
  (declare (type isa.avm2:avm2 cpu) (type u32 node outer own))
  (let ((uri (xn node +xn-uri+)))
    (declare (type u32 uri))
    (if (or (= uri 0) (/= (xs-of-uri outer uri) 0) (/= (xs-of-uri own uri) 0))
        own
        (xv-push cpu own (xs-new cpu (xn node +xn-prefix+) uri)))))

(defun xn-print (cpu node outer in step)
  "add the markup of NODE (ECMA-357 10.2.1) inside the namespaces OUTER, behind IN spaces if STEP, the
   spaces of a level, is not +X-NONE+"
  (declare (type isa.avm2:avm2 cpu) (type u32 node outer in step))
  (let ((k (xn node +xn-kind+)) (s (xn node +xn-text+)) (name (xn node +xn-name+)) (own 0)
        (kids (xn node +xn-kids+)) (at (xn node +xn-attrs+)) (deep 0))
    (declare (type u32 k s name own kids at deep))
    (when (/= step +x-none+) (xb-spaces cpu in))
    (when (/= k +xk-elem+)
      (cond ((= k +xk-text+) (xb-esc cpu s 0))
            ((= k +xk-attr+) (xb-esc cpu s 1))
            ((= k +xk-cdata+) (xb-lit "<![CDATA[") (xb-str cpu s) (xb-lit "]]>"))
            ((= k +xk-comment+) (xb-lit "<!--") (xb-str cpu s) (xb-lit "-->"))
            (t (xb-lit "<?") (xb-str cpu name) (xb-lit " ") (xb-str cpu s) (xb-lit "?>")))
      (return-from xn-print nil))
    (let ((v (xn-scope cpu node)))
      (declare (type u32 v))
      (dotimes (i (xv-n v))
        (when (= (xs-in outer (xn (xv-at v i) +xs-prefix+) (xn (xv-at v i) +xs-uri+)) 0)
          (setq own (xv-push cpu own (xv-at v i))))))
    (setq own (x-need-space cpu node outer own))
    (dotimes (i (xv-n at)) (setq own (x-need-space cpu (xv-at at i) outer own)))
    (xb-lit "<")
    (x-prefix cpu node outer own)
    (xb-str cpu name)
    (dotimes (i (xv-n at))
      (xb-lit " ")
      (x-prefix cpu (xv-at at i) outer own)
      (xb-str cpu (xn (xv-at at i) +xn-name+))
      (xb-lit "=\"")
      (xb-esc cpu (xn (xv-at at i) +xn-text+) 1)
      (xb-lit "\""))
    (dotimes (i (xv-n own))
      (xb-lit " xmlns")
      (when (> (hle-str-len (xn (xv-at own i) +xs-prefix+)) 0)
        (xb-lit ":")
        (xb-str cpu (xn (xv-at own i) +xs-prefix+)))
      (xb-lit "=\"")
      (xb-esc cpu (xn (xv-at own i) +xs-uri+) 1)
      (xb-lit "\""))
    (when (= (xv-n kids) 0) (xb-lit "/>") (return-from xn-print nil))
    (xb-lit ">")
    ;; one text stays on the line of its element
    (setq deep (b2i (and (/= step +x-none+)
                         (or (> (xv-n kids) 1) (not (xn-text-p (xv-at kids 0)))))))
    (let ((all outer))
      (declare (type u32 all))
      (when (> (xv-n own) 0)
        (setq all 0)
        (dotimes (i (xv-n outer)) (setq all (xv-push cpu all (xv-at outer i))))
        (dotimes (i (xv-n own)) (setq all (xv-push cpu all (xv-at own i)))))
      (dotimes (i (xv-n kids))
        (when (= deep 1) (xb-lit "
"))
        (xn-print cpu (xv-at kids i) all (if (= deep 1) (+ in step) 0) (if (= deep 1) step +x-none+))))
    (when (= deep 1) (xb-lit "
") (xb-spaces cpu in))
    (xb-lit "</")
    (x-prefix cpu node outer own)
    (xb-str cpu name)
    (xb-lit ">"))
  nil)

(defmacro xml-setting (name default) `(xml-setting-at cpu (lit ,name) ,default))

(defun xml-setting-at (cpu a default)
  "the static property A of XML, a Boolean or an int, or DEFAULT if no script set it"
  (declare (type isa.avm2:avm2 cpu) (type u32 a default))
  (let* ((o (isa.avm2:avm2-holder cpu isa.avm2:+t-cls+ (wrap 64 *hle-xml-class*)))
         (e (if (= o 0) 0 (isa.avm2:avm2-obj-ent o a))))
    (declare (type u32 o e))
    (cond ((= e 0) default)
          (t (vm2-ent-read e) (wrap 32 isa.avm2:*avm2-res-val*)))))

(defun xn-markup-add (cpu node)
  (declare (type isa.avm2:avm2 cpu) (type u32 node))
  (let ((in (xml-setting "prettyIndent" 2)))
    (declare (type u32 in))
    (xn-print cpu node 0 0 (if (or (= (xml-setting "prettyPrinting" 1) 0) (>= in #x80000000)) +x-none+ in)))
  nil)

(defun xn-markup (cpu node)
  "the string of toXMLString"
  (declare (type isa.avm2:avm2 cpu) (type u32 node))
  (xb-start)
  (xn-markup-add cpu node)
  (xb-done cpu))

(defun xn-str (cpu node)
  "the string of toString: the text of simple content, or the markup"
  (declare (type isa.avm2:avm2 cpu) (type u32 node))
  (let ((k (xn node +xn-kind+)) (v (xn node +xn-kids+)) (out (lit "")))
    (declare (type u32 k v out))
    (cond
      ((or (<= k +xk-cdata+) (= k +xk-attr+)) (xn node +xn-text+))
      ((= (xn-simple-p node) 0) (xn-markup cpu node))
      (t (dotimes (i (xv-n v) out)
           (when (xn-text-p (xv-at v i))
             (setq out (if (= (hle-str-len out) 0)
                           (xn (xv-at v i) +xn-text+)
                           (vm2-cat cpu out (xn (xv-at v i) +xn-text+))))))))))

;;; ---- parsing ------------------------------------------------------------------------------------------

(defun xp-find (ea n from pat len)
  "the place from FROM of the LEN bytes PAT, the last one lowest, in the N bytes at EA, or +X-NONE+"
  (declare (type u32 ea n from pat len))
  (let ((w 0) (mask (if (= len 3) #xFFFFFF (if (= len 2) #xFFFF #xFF))) (i from))
    (declare (type u32 w mask i))
    (loop
      (when (>= i n) (return +x-none+))
      (setq w (logand (logior (wrap 32 (ash w 8)) (mem-read 8 (+ ea i))) mask) i (+ i 1))
      (when (and (= w pat) (>= (- i from) len)) (return (- i len))))))

(defun xp-entity (ea n)
  "the character of the entity, N bytes at EA between & and ;, or +X-NONE+ for one that is not known"
  (declare (type u32 ea n))
  (cond
    ((and (= n 2) (bytes= ea "lt")) 60)
    ((and (= n 2) (bytes= ea "gt")) 62)
    ((and (= n 3) (bytes= ea "amp")) 38)
    ((and (= n 4) (bytes= ea "quot")) 34)
    ((and (= n 4) (bytes= ea "apos")) 39)
    ((and (> n 1) (= (mem-read 8 ea) 35))
     (let* ((hex (b2i (= (mem-read 8 (+ ea 1)) 120))) (i (+ 1 hex)) (v 0))
       (declare (type u32 hex i v))
       (when (= i n) (return-from xp-entity +x-none+))
       (loop while (< i n) do
         (let* ((c (mem-read 8 (+ ea i)))
                (d (cond ((<= 48 c 57) (- c 48))
                         ((and (= hex 1) (<= 97 (logior c 32) 102)) (- (logior c 32) 87))
                         (t 99))))
           (declare (type u32 c d))
           (when (= d 99) (return-from xp-entity +x-none+))
           (setq v (+ (* v (if (= hex 1) 16 10)) d) i (+ i 1))
           (when (> v #x10FFFF) (return-from xp-entity +x-none+))))
       (if (<= #xD800 v #xDFFF) +x-none+ v)))
    (t +x-none+)))

(defun xp-text (cpu ea n trim)
  "the string of the N bytes at EA with the entities replaced, without white ends if TRIM is 1. The
   text from an & to the next ; is one entity [RUFFLE]"
  (declare (type isa.avm2:avm2 cpu) (type u32 ea n trim))
  (let ((i 0) (from 0) (a 0) (b 0))
    (declare (type u32 i from a b))
    (xb-start)
    (loop while (< i n) do
      (when (= (mem-read 8 (+ ea i)) 38)
        (let ((e (xp-find ea n i 59 1)) (c +x-none+))
          (declare (type u32 e c))
          (when (= e +x-none+) (return))
          (setq c (xp-entity (+ ea i 1) (- e i 1)))
          (when (/= c +x-none+)
            (xb-bytes cpu (+ ea from) (- i from))
            (xb-code cpu c)
            (setq from (+ e 1)))
          (setq i e)))
      (setq i (+ i 1)))
    (xb-bytes cpu (+ ea from) (- n from))
    (setq b *xb-n*)
    (when (= trim 1)
      (loop while (and (< a b) (x-space-p (mem-read 8 (+ *xb-ea* a)))) do (setq a (+ a 1)))
      (loop while (and (< a b) (x-space-p (mem-read 8 (+ *xb-ea* (- b 1))))) do (setq b (- b 1))))
    (if (= a b) (lit "") (isa.avm2:avm2-make-str cpu (+ *xb-ea* a) (- b a)))))

(defun xp-colon (ea n)
  "the place of the first colon in the N bytes at EA, or N"
  (declare (type u32 ea n))
  (dotimes (i n n) (when (= (mem-read 8 (+ ea i)) 58) (return i))))

(defun xp-uri (cpu up own prefix)
  "the URI that PREFIX has for an element that declares OWN inside UP, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 up own prefix))
  (when (= prefix (lit "xml")) (return-from xp-uri (lit "http://www.w3.org/XML/1998/namespace")))
  (let ((s (xs-of-prefix own prefix)))
    (declare (type u32 s))
    (loop while (and (= s 0) (/= up 0)) do
      (setq s (xs-of-prefix (xn up +xn-spaces+) prefix) up (xn up +xn-parent+)))
    (if (= s 0) 0 (xn s +xs-uri+))))

(defun xp-unbound (cpu prefix name)
  (declare (type isa.avm2:avm2 cpu) (type u32 prefix name))
  (when (= (hle-str-len prefix) 0)
    (return-from xp-unbound
      (xml-error 1084 "Element or attribute (\":" name
                 "\") does not match QName production: QName::=(NCName':')?NCName.")))
  (xml-error 1083 "The prefix \"" prefix "\" for element \"" name "\" is not bound."))

(defmacro xp-bad () `(xml-error 1090 "XML parser failure: element is malformed."))

(defun xp-element (cpu ea n up)
  "the element whose tag is the N bytes at EA, inside the element UP -> a node, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 ea n up))
  (let ((i 0) (tn 0) (raw 0) (own 0) (node 0) (none (lit "")))
    (declare (type u32 i tn raw own node none))
    (loop while (and (< i n) (not (x-space-p (mem-read 8 (+ ea i))))) do (setq i (+ i 1)))
    (setq tn i)
    ;; the attributes: the place and the length of each key, and its value
    (loop
      (loop while (and (< i n) (x-space-p (mem-read 8 (+ ea i)))) do (setq i (+ i 1)))
      (when (>= i n) (return))
      (let ((k i) (kn 0) (q 0) (e 0))
        (declare (type u32 k kn q e))
        (loop while (and (< i n) (/= (mem-read 8 (+ ea i)) 61) (not (x-space-p (mem-read 8 (+ ea i))))) do
          (setq i (+ i 1)))
        (setq kn (- i k))
        (loop while (and (< i n) (x-space-p (mem-read 8 (+ ea i)))) do (setq i (+ i 1)))
        (when (or (= kn 0) (>= i n) (/= (mem-read 8 (+ ea i)) 61)) (return-from xp-element (xp-bad)))
        (setq i (+ i 1))
        (loop while (and (< i n) (x-space-p (mem-read 8 (+ ea i)))) do (setq i (+ i 1)))
        (when (>= i n) (return-from xp-element (xp-bad)))
        (setq q (mem-read 8 (+ ea i)))
        (when (and (/= q 34) (/= q 39)) (return-from xp-element (xp-bad)))
        (setq e (xp-find ea n (+ i 1) q 1))
        (when (= e +x-none+) (return-from xp-element (xp-bad)))
        (let ((key (isa.avm2:avm2-atom-bytes cpu (+ ea k) kn)) (m 0))
          (declare (type u32 key m))
          (loop while (< m (xv-n raw)) do
            (when (= (xv-at raw m) key)
              (let ((tag (isa.avm2:avm2-atom-bytes cpu ea tn)))
                (declare (type u32 tag))
                (return-from xp-element
                  (xml-error 1104 "Attribute \"" key "\" was already specified for element \"" tag "\"."))))
            (setq m (+ m 2)))
          (setq raw (xv-push cpu raw key)
                raw (xv-push cpu raw (xp-text cpu (+ ea i 1) (- e i 1) 0))))
        (setq i (+ e 1))))
    ;; the declarations come first, as they hold for the whole tag
    (setq i 0)
    (loop while (< i (xv-n raw)) do
      (let* ((key (xv-at raw i)) (kea (+ key isa.avm2:+avm2-str-data+)) (kn (hle-str-len key)))
        (declare (type u32 key kea kn))
        (when (and (>= kn 5) (bytes= kea "xmlns") (or (= kn 5) (= (mem-read 8 (+ kea 5)) 58)))
          (setq own (xv-push cpu own
                             (xs-new cpu (if (= kn 5) none (isa.avm2:avm2-atom-bytes cpu (+ kea 6) (- kn 6)))
                                     (isa.avm2:avm2-atom cpu (xv-at raw (+ i 1))))))
          (mem-write 32 (+ raw 8 (* 4 i)) 0)))
      (setq i (+ i 2)))
    (setq node (xn-new cpu +xk-elem+ 0 0 0 0))
    (when (= node 0) (return-from xp-element 0))
    (set-xn node +xn-spaces+ own)
    (setq i 0)
    (loop while (< i (xv-n raw)) do
      (when (/= (xv-at raw i) 0)
        (let* ((key (xv-at raw i)) (kea (+ key isa.avm2:+avm2-str-data+)) (kn (hle-str-len key))
               (c (xp-colon kea kn)) (name key) (prefix 0) (uri 0))
          (declare (type u32 key kea kn c name prefix uri))
          (when (< c kn)
            (setq prefix (isa.avm2:avm2-atom-bytes cpu kea c)
                  name (isa.avm2:avm2-atom-bytes cpu (+ kea c 1) (- kn c 1))
                  uri (xp-uri cpu up own prefix))
            (when (or (= uri 0) (= uri none)) (return-from xp-element (xp-unbound cpu prefix name))))
          (xn-add cpu node +xn-attrs+ (xn-new cpu +xk-attr+ name uri prefix (xv-at raw (+ i 1))))))
      (setq i (+ i 2)))
    (let* ((c (xp-colon ea tn)) (prefix 0) (uri 0) (name 0))
      (declare (type u32 c prefix uri name))
      (cond
        ((< c tn)
         (setq prefix (isa.avm2:avm2-atom-bytes cpu ea c)
               name (isa.avm2:avm2-atom-bytes cpu (+ ea c 1) (- tn c 1))
               uri (xp-uri cpu up own prefix))
         (when (or (= uri 0) (= uri none)) (return-from xp-element (xp-unbound cpu prefix name))))
        (t (setq name (isa.avm2:avm2-atom-bytes cpu ea tn)
                 uri (xp-uri cpu up own none))
           (when (or (= uri 0) (and (= uri none) (= (xs-of-prefix own none) 0))) (setq uri (xq-default)))))
      (set-xn node +xn-name+ name)
      (set-xn node +xn-uri+ uri)
      (set-xn node +xn-prefix+ prefix))
    node))

(defun xp-tag-end (ea n from)
  "the place from FROM of the > that ends a tag, past the quoted values, or +X-NONE+"
  (declare (type u32 ea n from))
  (let ((q 0) (i from))
    (declare (type u32 q i))
    (loop
      (when (>= i n) (return +x-none+))
      (let ((c (mem-read 8 (+ ea i))))
        (declare (type u32 c))
        (cond ((/= q 0) (when (= c q) (setq q 0)))
              ((or (= c 34) (= c 39)) (setq q c))
              ((= c 62) (return i))))
      (setq i (+ i 1)))))

(defun xp-parse (cpu s)
  "parse the markup S -> the list of its top nodes, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 s))
  (let ((ea (+ s isa.avm2:+avm2-str-data+)) (n (hle-str-len s)) (i 0) (top (isa.avm2:avm2-alloc cpu 24))
        (open 0) (cur 0) (white (xml-setting "ignoreWhitespace" 1)))
    (declare (type u32 ea n i top open cur white))
    (when (= top 0) (stop +rt-no-heap+ 0) (return-from xp-parse 0))
    (mem-write 32 (+ top 4) 4)
    (macrolet ((leaf (form)
                 `(let ((x ,form))
                    (declare (type u32 x))
                    (if (= cur 0) (setq top (xv-push cpu top x)) (xn-add cpu cur +xn-kids+ x))))
               (starts (k str) `(and (<= (+ i ,k) n) (bytes= (+ ea i) ,str)))
               (close-tag ()
                 `(let ((up (xn cur +xn-parent+)))
                    (declare (type u32 up))
                    (when (= up 0) (setq top (xv-push cpu top cur)))
                    (xv-remove open (- (xv-n open) 1))
                    (setq cur up))))
      (loop while (< i n) do
        (cond
          ((/= (mem-read 8 (+ ea i)) 60)
           (let ((e (xp-find ea n i 60 1)) (x 0))
             (declare (type u32 e x))
             (when (= e +x-none+) (setq e n))
             (setq x (xp-text cpu (+ ea i) (- e i) white))
             (when (or (= white 0) (> (hle-str-len x) 0)) (leaf (xn-new cpu +xk-text+ 0 0 0 x)))
             (setq i e)))
          ((starts 4 "<!--")
           (let ((e (xp-find ea n (+ i 4) #x2D2D3E 3)))
             (declare (type u32 e))
             (when (= e +x-none+)
               (return-from xp-parse (xml-error 1094 "XML parser failure: Unterminated comment.")))
             (when (= (xml-setting "ignoreComments" 1) 0)
               (leaf (xn-new cpu +xk-comment+ 0 0 0 (isa.avm2:avm2-make-str cpu (+ ea i 4) (- e i 4)))))
             (setq i (+ e 3))))
          ((starts 9 "<![CDATA[")
           (let ((e (xp-find ea n (+ i 9) #x5D5D3E 3)))
             (declare (type u32 e))
             (when (= e +x-none+)
               (return-from xp-parse (xml-error 1091 "XML parser failure: Unterminated CDATA section.")))
             (leaf (xn-new cpu +xk-cdata+ 0 0 0 (isa.avm2:avm2-make-str cpu (+ ea i 9) (- e i 9))))
             (setq i (+ e 3))))
          ((and (<= (+ i 9) n) (bytes-ci= (+ ea i) "<!DOCTYPE"))
           (let ((level 0))
             (declare (type u32 level))
             (loop
               (when (>= i n)
                 (return-from xp-parse
                   (xml-error 1093 "XML parser failure: Unterminated DOCTYPE declaration.")))
               (let ((c (mem-read 8 (+ ea i))))
                 (declare (type u32 c))
                 (setq i (+ i 1))
                 (cond ((= c 60) (setq level (+ level 1)))
                       ((= c 62) (setq level (- level 1)) (when (= level 0) (return))))))))
          ((starts 2 "<!") (return-from xp-parse (xp-bad)))
          ((starts 2 "<?")
           (let ((e (xp-find ea n (+ i 2) #x3F3E 2)) (k (+ i 2))
                 (decl (b2i (and (starts 5 "<?xml") (< (+ i 5) n)
                                 (member-code (mem-read 8 (+ ea i 5)) 9 10 13 32 63)))))
             (declare (type u32 e k decl))
             (when (= e +x-none+)
               (return-from xp-parse
                 (if (= decl 1)
                     (xml-error 1092 "XML parser failure: Unterminated XML declaration.")
                     (xml-error 1097 "XML parser failure: Unterminated processing instruction."))))
             (when (and (= decl 0) (= (xml-setting "ignoreProcessingInstructions" 1) 0))
               (loop while (and (< k e) (/= (mem-read 8 (+ ea k)) 32)) do (setq k (+ k 1)))
               (let ((name (isa.avm2:avm2-atom-bytes cpu (+ ea i 2) (- k i 2))))
                 (declare (type u32 name))
                 (loop while (and (< k e) (x-space-p (mem-read 8 (+ ea k)))) do (setq k (+ k 1)))
                 (leaf (xn-new cpu +xk-pi+ name 0 0 (isa.avm2:avm2-make-str cpu (+ ea k) (- e k))))))
             (setq i (+ e 2))))
          ((starts 2 "</")
           (let ((e (xp-find ea n (+ i 2) 62 1)) (want 0) (wn 0))
             (declare (type u32 e want wn))
             (when (= e +x-none+) (return-from xp-parse (xp-bad)))
             (when (= cur 0)
               (return-from xp-parse
                 (xml-error 1088 "The markup in the document following the root element must be well-formed.")))
             (setq want (xv-at open (- (xv-n open) 1)) wn (hle-str-len want))
             ;; what follows the name after a space or a slash does not count
             (when (or (> wn (- e i 2))
                       (= (isa.avm2:avm2-bytes-same (+ ea i 2) (+ want isa.avm2:+avm2-str-data+) wn) 0)
                       (and (< wn (- e i 2)) (not (member-code (mem-read 8 (+ ea i 2 wn)) 9 10 13 32 47))))
               (return-from xp-parse (xp-unclosed cpu want)))
             (close-tag)
             (setq i (+ e 1))))
          (t
           (let* ((e (xp-tag-end ea n (+ i 1))) (len 0) (empty 0) (node 0) (tn 0))
             (declare (type u32 e len empty node tn))
             (when (= e +x-none+) (return-from xp-parse (xp-bad)))
             (setq len (- e i 1))
             (when (and (> len 0) (= (mem-read 8 (+ ea (- e 1))) 47)) (setq empty 1 len (- len 1)))
             (setq node (xp-element cpu (+ ea i 1) len cur))
             (when (= node 0) (return-from xp-parse 0))
             (cond
               ((= empty 1) (leaf node))
               (t (when (/= cur 0) (xn-add cpu cur +xn-kids+ node))
                  (loop while (and (< tn len) (not (x-space-p (mem-read 8 (+ ea i 1 tn))))) do (setq tn (+ tn 1)))
                  (setq open (xv-push cpu open (isa.avm2:avm2-atom-bytes cpu (+ ea i 1) tn))
                        cur node)))
             (setq i (+ e 1)))))))
    (if (= cur 0) top (xp-unclosed cpu (xn cur +xn-name+)))))

(defun xp-unclosed (cpu name)
  (declare (type isa.avm2:avm2 cpu) (type u32 name))
  (xml-error 1085 "The element type \"" name "\" must be terminated by the matching end-tag \"</" name ">\"."))
