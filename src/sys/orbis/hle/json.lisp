;;;; json.lisp - libSceJson2: sce::Json's values, strings, arrays and objects, its parser and serializer.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The library's C++ classes as the game's code holds them: a Value is 32
;;;; bytes the game keeps inline (its parent at 0, a pointer the library
;;;; keeps at 8, the payload at 16: a bool's byte, an int64, a uint64, a
;;;; double, or a pointer to a String, Array or Object; its type, a u32, at
;;;; 28: 0 null, 1 boolean, 2 integer, 3 unsigned integer, 4 real, 5 string,
;;;; 6 array, 7 object); a String, an Array and an Object are 8 bytes each,
;;;; a pointer to what the library keeps. Sizes, offsets, types and results
;;;; as [ANYPS5] (core/libs/prx/libSceJson2/include/Api.hpp, Export.cpp) and
;;;; [KYTYPS5] (src/libs/libJson2.cpp) have them.
;;;;
;;;; What the library keeps lies in guest memory, from the C library's heap
;;;; (libc.lisp's heap-alloc). A game may give the library its allocator (a
;;;; MemAllocator, a C++ object of its own, through InitParameter2 and
;;;; Initializer::initialize); the library is then initialized, but the
;;;; allocator is not called: the HLE does not call back into the game for
;;;; memory, so the C library's heap is used still:
;;;;
;;;;   text (24 bytes): its bytes (NUL-terminated) at 0, its length (u32) at
;;;;     8, its capacity at 12; an empty text's bytes are one shared NUL
;;;;   container (24 bytes): its items at 0, their count (u32) at 8, its
;;;;     capacity at 12, the Value that holds it at 16 (0 for an Array or
;;;;     Object of the game's own); an array's items are Value pointers, an
;;;;     object's are pointers to its members' Pairs, sorted by their keys'
;;;;     bytes, as the library's tree keeps them
;;;;   Pair (48 bytes, what an object's iterator gives): the key (a String:
;;;;     its text) at 0, the Value at 16
;;;;   object iterator: a pointer to 16 bytes, the container at 0 and the
;;;;     index at 8 (an index past the last member: the end)
;;;;
;;;; so a Value a getter returns stays where it is while its container
;;;; grows. A getter of the wrong type gives the library's shared default
;;;; (false, 0, 0.0, an empty string, array or object), a missing element
;;;; its shared null value; an object's operator[] adds the key. The parser
;;;; reads one value (RFC 8259 [RFC8259]: whitespace, literals, numbers,
;;;; strings with their escapes and surrogate pairs as UTF-8, nesting up to
;;;; 512); a negative integer is type 2, a non-negative one type 3, one that
;;;; overflows 64 bits or has a fraction or exponent is a real, computed
;;;; digit by digit in doubles as the library does. The serializer writes
;;;; no whitespace, an object's members in key order, '/' escaped as "\/"
;;;; and the control bytes and DEL as \u00xx; a real as the library writes it
;;;; without a float format set: as a float, its integer part, then six
;;;; decimals when one is not 0.

(in-package :sys.orbis)

(defconstant +json-error-parse+ #x80848101)
(defconstant +json-max-depth+ 512)

;; Value
(defmacro jv-type (v) `(mem-read 32 (+ ,v 28) :le))
(defmacro jv-payload (v) `(mem-read 64 (+ ,v 16) :le))

;;; ---- the library's shared defaults --------------------------------------------------------------
;;; One block: the null Value at 0, false at 32, 0 at 40, 0.0 at 48, the empty text's NUL at 56; the
;;; empty String at 64 (its text at 72), the empty Array at 96 (its container at 104), the empty
;;; Object at 128 (its container at 136), the null Pair at 160 (an end iterator's)

(declaim (type u64 *json-statics*))
(defparameter *json-statics* 0)

(defun json-statics ()
  (when (= *json-statics* 0)
    (let ((s (heap-alloc 208 16)))
      (kmem-zero s 208)
      (mem-write 64 (+ s 160) (+ s 72) :le)        ; the null Pair, its key the empty text
      (mem-write 64 (+ s 64) (+ s 72) :le)
      (mem-write 64 (+ s 72) (+ s 56) :le)
      (mem-write 64 (+ s 96) (+ s 104) :le)
      (mem-write 64 (+ s 128) (+ s 136) :le)
      (setq *json-statics* s)))
  *json-statics*)

(defun json-null () (json-statics))
(defun json-empty-bytes () (+ (json-statics) 56))

;;; ---- texts ------------------------------------------------------------------------------------

(defmacro jtext-bytes (tx) `(mem-read 64 ,tx :le))
(defmacro jtext-len (tx) `(mem-read 32 (+ ,tx 8) :le))
(defmacro jtext-cap (tx) `(mem-read 32 (+ ,tx 12) :le))

(defun jtext-new ()
  "an empty text -> its address"
  (let ((tx (heap-alloc 24 16)))
    (mem-write 64 tx (json-empty-bytes) :le)
    (mem-write 64 (+ tx 8) 0 :le)
    (mem-write 64 (+ tx 16) 0 :le)
    tx))

(defun jtext-release (tx)
  (declare (type u64 tx))
  (let ((b (jtext-bytes tx)))
    (unless (= b (json-empty-bytes)) (heap-free b)))
  nil)

(defun jtext-free (tx)
  (declare (type u64 tx))
  (when (/= tx 0) (jtext-release tx) (heap-free tx))
  nil)

(defun jtext-clear (tx)
  (declare (type u64 tx))
  (jtext-release tx)
  (mem-write 64 tx (json-empty-bytes) :le)
  (mem-write 64 (+ tx 8) 0 :le)
  nil)

(defun jtext-reserve (tx need)
  "room in text TX for NEED bytes, its NUL among them"
  (declare (type u64 tx need))
  (let ((cap (jtext-cap tx)))
    (when (> need cap)
      (let ((ncap (max need (max 16 (* 2 cap)))) (len (jtext-len tx)) (old (jtext-bytes tx)))
        (let ((m (heap-alloc ncap 16)))
          (guest-move (wrap 32 m) (wrap 32 old) len)
          (mem-write 8 (+ m len) 0)
          (jtext-release tx)
          (mem-write 64 tx m :le)
          (mem-write 32 (+ tx 12) ncap :le)))))
  nil)

(defun jtext-append (tx src n)
  "the N bytes at SRC (which may lie in TX's own bytes) after text TX's"
  (declare (type u64 tx src n))
  (when (> n 0)
    (let* ((b (jtext-bytes tx)) (alias (and (>= src b) (< src (+ b (jtext-cap tx)))))
           (off (if alias (- src b) 0)) (len (jtext-len tx)))
      (jtext-reserve tx (+ len n 1))
      (let ((s (if alias (+ (jtext-bytes tx) off) src)) (d (+ (jtext-bytes tx) len)))
        (dotimes (i n) (mem-write 8 (+ d i) (mem-read 8 (+ s i))))
        (mem-write 8 (+ d n) 0)
        (mem-write 32 (+ tx 8) (+ len n) :le))))
  nil)

(defun jtext-push (tx c)
  "the byte C after text TX's"
  (declare (type u64 tx c))
  (let ((len (jtext-len tx)))
    (jtext-reserve tx (+ len 2))
    (mem-write 8 (+ (jtext-bytes tx) len) c)
    (mem-write 8 (+ (jtext-bytes tx) len 1) 0)
    (mem-write 32 (+ tx 8) (+ len 1) :le))
  nil)

(defmacro jtext-literal (tx s)
  "the bytes of the string literal S after text TX's"
  `(progn ,@(loop for c across s collect `(jtext-push ,tx ,(char-code c))) nil))

(defun jtext-assign (tx src n)
  "text TX the N bytes at SRC (not its own)"
  (declare (type u64 tx src n))
  (unless (= src (jtext-bytes tx))
    (jtext-clear tx)
    (jtext-append tx src n))
  nil)

(declaim (type (simple-array u8 (32)) *json-digits*))
(defparameter *json-digits* (make-array 32 :element-type 'u8 :initial-element 0))   ; 0-19, 24-29: a real's decimals

(defun jtext-udec (tx n)
  "the decimal digits of N after text TX's"
  (declare (type u64 tx n))
  (let ((k 0) (x n) (more 1))
    (declare (type u32 k more) (type u64 x))
    (loop while (= more 1)
          do (setf (aref *json-digits* k) (+ 48 (mod x 10)))
             (setq x (floor x 10) k (+ k 1))
             (when (= x 0) (setq more 0)))
    (loop while (> k 0) do (setq k (- k 1)) (jtext-push tx (aref *json-digits* k))))
  nil)

;;; ---- strings (a String: a pointer to its text) -------------------------------------------------

(defun jstring-new (src n)
  "a String (allocated) of the N bytes at SRC -> its address"
  (declare (type u64 src n))
  (let ((h (heap-alloc 8 16)) (tx (jtext-new)))
    (jtext-append tx src n)
    (mem-write 64 h tx :le)
    h))

(defun jcstr-len (p)
  "the length of the C string at P (0 for a null P)"
  (declare (type u64 p))
  (if (= p 0) 0 (cstr-len (wrap 32 p) #x7FFFFFFF)))

;;; ---- containers ---------------------------------------------------------------------------------

(defmacro jc-items (s) `(mem-read 64 ,s :le))
(defmacro jc-count (s) `(mem-read 32 (+ ,s 8) :le))

(defun jc-new (owner)
  "an empty container held by Value OWNER (0: none) -> its address"
  (declare (type u64 owner))
  (let ((s (heap-alloc 24 16)))
    (mem-write 64 s 0 :le) (mem-write 64 (+ s 8) 0 :le) (mem-write 64 (+ s 16) owner :le)
    s))

(defun jc-handle (owner)
  "an Array or Object (allocated) of an empty container held by OWNER -> its address"
  (declare (type u64 owner))
  (let ((h (heap-alloc 8 16)))
    (mem-write 64 h (jc-new owner) :le)
    h))

(defun jc-reserve (s w need)
  "room in container S for NEED items of W bytes"
  (declare (type u64 s w need))
  (let ((cap (mem-read 32 (+ s 12) :le)))
    (when (> need cap)
      (let ((ncap (max need (max 4 (* 2 cap)))) (old (jc-items s)))
        (let ((m (heap-alloc (* ncap w) 16)))
          (when (/= old 0)
            (guest-move (wrap 32 m) (wrap 32 old) (* (jc-count s) w))
            (heap-free old))
          (mem-write 64 s m :le)
          (mem-write 32 (+ s 12) ncap :le)))))
  nil)

(defun jc-count-of (h)
  "the items of the Array or Object at H"
  (declare (type u64 h))
  (if (= h 0) 0 (let ((s (mem-read 64 h :le))) (if (= s 0) 0 (jc-count s)))))

(defmacro jo-pair (s i) `(mem-read 64 (+ (jc-items ,s) (* 8 ,i)) :le))
(defmacro jo-key (s i) `(mem-read 64 (jo-pair ,s ,i) :le))
(defmacro jo-value (s i) `(+ (jo-pair ,s ,i) 16))
(defmacro ja-value (s i) `(mem-read 64 (+ (jc-items ,s) (* 8 ,i)) :le))

;;; ---- values ---------------------------------------------------------------------------------------

(defun jv-init (v)
  "V a null Value with no parent"
  (declare (type u64 v))
  (dotimes (i 4) (mem-write 64 (+ v (* 8 i)) 0 :le))
  nil)

(defun jv-new (parent)
  "a null Value (allocated) of PARENT -> its address"
  (declare (type u64 parent))
  (let ((v (heap-alloc 32 16)))
    (jv-init v)
    (mem-write 64 v parent :le)
    v))

(defun jv-set (v type payload)
  (declare (type u64 v type payload))
  (mem-write 64 (+ v 16) payload :le)
  (mem-write 32 (+ v 24) 0 :le)
  (mem-write 32 (+ v 28) type :le)
  nil)

(defun jc-destroy (s kind)
  "free container S of an array (KIND 6) or object (7) and all it holds"
  (declare (type u64 s kind))
  (when (/= s 0)
    (jc-clear s kind)
    (when (/= (jc-items s) 0) (heap-free (jc-items s)))
    (heap-free s))
  nil)

(defun jc-clear (s kind)
  "container S empty: its values and keys freed"
  (declare (type u64 s kind))
  (dotimes (i (jc-count s))
    (if (= kind 6)
        (let ((v (ja-value s i))) (jv-release v) (heap-free v))
        (let ((pr (jo-pair s i))) (jv-release (+ pr 16)) (jtext-free (mem-read 64 pr :le)) (heap-free pr))))
  (mem-write 32 (+ s 8) 0 :le)
  nil)

(defun jv-release (v)
  "free what Value V holds; V is then null (its parent kept)"
  (declare (type u64 v))
  (let ((ty (jv-type v)) (p (jv-payload v)))
    (when (and (>= ty 5) (<= ty 7) (/= p 0))
      (if (= ty 5)
          (jtext-free (mem-read 64 p :le))
          (jc-destroy (mem-read 64 p :le) ty))
      (heap-free p)))
  (jv-set v 0 0)
  nil)

(defun jv-text (v)
  "the text of string Value V"
  (declare (type u64 v))
  (mem-read 64 (jv-payload v) :le))

(defun jv-make (v type)
  "null Value V an empty value of TYPE (0 to 7)"
  (declare (type u64 v type))
  (case type
    (5 (jv-set v 5 (jstring-new 0 0)))
    ((6 7) (jv-set v type (jc-handle v)))
    (otherwise (jv-set v type 0)))
  nil)

(defun jo-pair-new (tx owner)
  "a Pair (allocated) of key text TX and a null Value of OWNER -> its address"
  (declare (type u64 tx owner))
  (let ((pr (heap-alloc 48 16)))
    (mem-write 64 pr tx :le)
    (mem-write 64 (+ pr 8) 0 :le)
    (jv-init (+ pr 16))
    (mem-write 64 (+ pr 16) owner :le)
    pr))

(defun jc-copy (src kind owner)
  "a copy of container SRC (0: none, then an empty one) of KIND held by OWNER -> its address"
  (declare (type u64 src kind owner))
  (let* ((n (if (= src 0) 0 (jc-count src))) (s (jc-new owner)))
    (jc-reserve s 8 n)
    (dotimes (i n)
      (if (= kind 6)
          (let ((v (jv-new owner)))
            (jv-copy v (ja-value src i))
            (mem-write 64 (+ (jc-items s) (* 8 i)) v :le))
          (let* ((k (jo-key src i)) (tx (jtext-new)) (pr (jo-pair-new tx owner)))
            (jtext-append tx (jtext-bytes k) (jtext-len k))
            (jv-copy (+ pr 16) (jo-value src i))
            (mem-write 64 (+ (jc-items s) (* 8 i)) pr :le))))
    (mem-write 32 (+ s 8) n :le)
    s))

(defun jv-copy (dst src)
  "null Value DST a deep copy of SRC (DST's parent kept)"
  (declare (type u64 dst src))
  (let ((ty (jv-type src)) (p (jv-payload src)))
    (case ty
      (5 (let ((tx (if (= p 0) 0 (mem-read 64 p :le))))
           (jv-set dst 5 (if (= tx 0) (jstring-new 0 0) (jstring-new (jtext-bytes tx) (jtext-len tx))))))
      ((6 7) (let ((h (heap-alloc 8 16)))
               (mem-write 64 h (jc-copy (if (= p 0) 0 (mem-read 64 p :le)) ty dst) :le)
               (jv-set dst ty h)))
      (otherwise (jv-set dst (if (> ty 7) 0 ty) p))))
  nil)

(defun jv-bind (v)
  "the values Value V holds (an array's or object's) know V as their parent"
  (declare (type u64 v))
  (let ((ty (jv-type v)))
    (when (or (= ty 6) (= ty 7))
      (let ((s (mem-read 64 (jv-payload v) :le)))
        (mem-write 64 (+ s 16) v :le)
        (dotimes (i (jc-count s))
          (mem-write 64 (if (= ty 6) (ja-value s i) (jo-value s i)) v :le)))))
  nil)

(defun jv-assign (dst src)
  "Value DST a deep copy of SRC, which may lie inside DST"
  (declare (type u64 dst src))
  (unless (= dst src)
    (let ((tmp (jv-new 0)))
      (jv-copy tmp src)
      (jv-release dst)
      (jv-set dst (jv-type tmp) (jv-payload tmp))
      (jv-bind dst)
      (heap-free tmp)))
  nil)

;;; ---- objects: keys in order ------------------------------------------------------------------------

(defun jkey-cmp (a alen tx)
  "the ALEN bytes at A against text TX's: -1, 0 or 1 (bytes unsigned, a prefix first)"
  (declare (type u64 a alen tx))
  (let ((b (jtext-bytes tx)) (blen (jtext-len tx)) (r 0) (i 0))
    (declare (type (signed-byte 32) r) (type u64 i))
    (loop while (and (= r 0) (< i (min alen blen)))
          do (let ((x (mem-read 8 (+ a i))) (y (mem-read 8 (+ b i))))
               (cond ((< x y) (setq r -1)) ((> x y) (setq r 1)))
               (setq i (+ i 1))))
    (cond ((/= r 0) r) ((< alen blen) -1) ((> alen blen) 1) (t 0))))

(defun jo-find (s k klen)
  "where key (KLEN bytes at K) is or goes in object container S -> its index * 2, plus 1 when found"
  (declare (type u64 s k klen))
  (let ((lo 0) (hi (jc-count s)) (found 0))
    (declare (type u64 lo hi found))
    (loop while (and (= found 0) (< lo hi))
          do (let* ((mid (floor (+ lo hi) 2)) (c (jkey-cmp k klen (jo-key s mid))))
               (cond ((= c 0) (setq lo mid found 1))
                     ((< c 0) (setq hi mid))
                     (t (setq lo (+ mid 1))))))
    (+ (* 2 lo) found)))

(defun jo-access (s k klen)
  "the Value of key (KLEN bytes at K) in object container S, a null one added when there is none"
  (declare (type u64 s k klen))
  (let* ((f (jo-find s k klen)) (i (floor f 2)))
    (if (= (logand f 1) 1)
        (jo-value s i)
        (let* ((n (jc-count s)) (tx (jtext-new)) (pr (jo-pair-new tx (mem-read 64 (+ s 16) :le))))
          (jtext-append tx k klen)
          (jc-reserve s 8 (+ n 1))
          (let ((j n))
            (declare (type u64 j))
            (loop while (> j i)
                  do (mem-write 64 (+ (jc-items s) (* 8 j)) (jo-pair s (- j 1)) :le)
                     (setq j (- j 1))))
          (mem-write 64 (+ (jc-items s) (* 8 i)) pr :le)
          (mem-write 32 (+ s 8) (+ n 1) :le)
          (+ pr 16)))))

(defun jo-lookup (v k klen)
  "the Value of key (KLEN bytes at K) of Value V, the shared null one when V is no object or lacks it"
  (declare (type u64 v k klen))
  (if (/= (jv-type v) 7)
      (json-null)
      (let* ((s (mem-read 64 (jv-payload v) :le)) (f (if (= s 0) 0 (jo-find s k klen))))
        (if (= (logand f 1) 1) (jo-value s (floor f 2)) (json-null)))))

(defun ja-push (s src)
  "a copy of Value SRC after array container S's items"
  (declare (type u64 s src))
  (let ((v (jv-new (mem-read 64 (+ s 16) :le))) (n (jc-count s)))
    (jv-copy v src)
    (jc-reserve s 8 (+ n 1))
    (mem-write 64 (+ (jc-items s) (* 8 n)) v :le)
    (mem-write 32 (+ s 8) (+ n 1) :le)
    v))

;;; ---- the parser -------------------------------------------------------------------------------------

(declaim (type u64 *jp-pos* *jp-end* *jp-key*) (type u32 *jp-depth*))
(defparameter *jp-pos* 0)
(defparameter *jp-end* 0)
(defparameter *jp-depth* 0)
(defparameter *jp-key* 0)                     ; a key's text while it is read

(defun jp-peek ()
  "the next byte, 256 at the end"
  (if (< *jp-pos* *jp-end*) (mem-read 8 *jp-pos*) 256))

(defun jp-take-if (c)
  (declare (type u64 c))
  (if (= (jp-peek) c) (progn (setq *jp-pos* (+ *jp-pos* 1)) t) nil))

(defmacro jp-word (s) `(and ,@(loop for c across s collect `(jp-take-if ,(char-code c)))))

(defun jp-skip ()
  (loop while (let ((c (jp-peek))) (or (= c 32) (= c 9) (= c 10) (= c 13)))
        do (setq *jp-pos* (+ *jp-pos* 1)))
  nil)

(defun jp-digit-p (c) (declare (type u64 c)) (and (>= c 48) (<= c 57)))

(defun jp-hex4 ()
  "four hex digits -> their value, or #x10000 when they are not"
  (let ((code 0) (bad 0))
    (declare (type u32 code bad))
    (dotimes (i 4)
      (let ((c (jp-peek)))
        (setq *jp-pos* (+ *jp-pos* 1))
        (setq code (logior (ash code 4)
                           (cond ((jp-digit-p c) (- c 48))
                                 ((and (>= c 97) (<= c 102)) (- c 87))
                                 ((and (>= c 65) (<= c 70)) (- c 55))
                                 (t (setq bad 1) 0))))))
    (if (= bad 1) #x10000 code)))

(defun jtext-utf8 (tx code)
  "code point CODE as UTF-8 after text TX's (nothing for 0)"
  (declare (type u64 tx code))
  (cond ((= code 0))
        ((< code #x80) (jtext-push tx code))
        ((< code #x800) (jtext-push tx (logior #xC0 (ash code -6))) (jtext-push tx (logior #x80 (logand code #x3F))))
        ((< code #x10000)
         (jtext-push tx (logior #xE0 (ash code -12))) (jtext-push tx (logior #x80 (logand (ash code -6) #x3F)))
         (jtext-push tx (logior #x80 (logand code #x3F))))
        (t (jtext-push tx (logior #xF0 (ash code -18))) (jtext-push tx (logior #x80 (logand (ash code -12) #x3F)))
           (jtext-push tx (logior #x80 (logand (ash code -6) #x3F))) (jtext-push tx (logior #x80 (logand code #x3F)))))
  nil)

(defun jp-string (tx)
  "a string's bytes, unescaped, after text TX's -> T, NIL when it is not one"
  (declare (type u64 tx))
  (unless (jp-take-if 34) (return-from jp-string nil))
  (loop
    (let ((c (jp-peek)))
      (cond ((= c 256) (return-from jp-string nil))
            ((= c 34) (setq *jp-pos* (+ *jp-pos* 1)) (return-from jp-string t))
            ((< c #x20) (return-from jp-string nil))
            ((/= c 92) (setq *jp-pos* (+ *jp-pos* 1)) (jtext-push tx c))
            (t (setq *jp-pos* (+ *jp-pos* 1))
               (let ((e (jp-peek)))
                 (setq *jp-pos* (+ *jp-pos* 1))
                 (case e
                   (34 (jtext-push tx 34)) (92 (jtext-push tx 92)) (47 (jtext-push tx 47))
                   (98 (jtext-push tx 8)) (102 (jtext-push tx 12)) (110 (jtext-push tx 10))
                   (114 (jtext-push tx 13)) (116 (jtext-push tx 9))
                   (117 (let ((code (jp-hex4)))
                          (when (= code #x10000) (return-from jp-string nil))
                          (cond ((and (>= code #xD800) (< code #xDC00))
                                 (unless (jp-word "\\u") (return-from jp-string nil))
                                 (let ((low (jp-hex4)))
                                   (unless (and (>= low #xDC00) (< low #xE000)) (return-from jp-string nil))
                                   (jtext-utf8 tx (+ #x10000 (ash (- code #xD800) 10) (- low #xDC00)))))
                                ((and (>= code #xDC00) (< code #xE000)) (return-from jp-string nil))
                                (t (jtext-utf8 tx code)))))
                   (otherwise (return-from jp-string nil)))))))))

(defconstant +f64-ten+ #x4024000000000000)

(defun jp-decimal (a end)
  "the number of the bytes A..END as the library computes it: digit by digit in doubles -> its bits"
  (declare (type u64 a end))
  (let ((m 0) (neg 0) (i a))
    (declare (type u64 m neg i))
    (when (and (< i end) (= (mem-read 8 i) 45)) (setq neg 1 i (+ i 1)))
    (loop while (and (< i end) (jp-digit-p (mem-read 8 i)))
          do (setq m (fadd :f64 :rne (fmul :f64 :rne m +f64-ten+) (int-to-f :f64 :rne (- (mem-read 8 i) 48)))
                   i (+ i 1)))
    (when (and (< i end) (= (mem-read 8 i) 46))
      (setq i (+ i 1))
      (let ((div +f64-ten+))
        (declare (type u64 div))
        (loop while (and (< i end) (jp-digit-p (mem-read 8 i)))
              do (setq m (fadd :f64 :rne m (fdiv :f64 :rne (int-to-f :f64 :rne (- (mem-read 8 i) 48)) div))
                       div (fmul :f64 :rne div +f64-ten+) i (+ i 1)))))
    (when (and (< i end) (or (= (mem-read 8 i) 101) (= (mem-read 8 i) 69)))
      (setq i (+ i 1))
      (let ((down 0) (e 0))
        (declare (type u32 down e))
        (when (and (< i end) (or (= (mem-read 8 i) 43) (= (mem-read 8 i) 45)))
          (when (= (mem-read 8 i) 45) (setq down 1))
          (setq i (+ i 1)))
        (loop while (and (< i end) (jp-digit-p (mem-read 8 i)))
              do (setq e (wrap 32 (+ (* e 10) (- (mem-read 8 i) 48))) i (+ i 1)))
        (loop while (and (> e 0) (not (fzero-p :f64 m)) (not (finf-p :f64 m)))
              do (setq m (if (= down 1) (fdiv :f64 :rne m +f64-ten+) (fmul :f64 :rne m +f64-ten+)) e (- e 1)))))
    (if (= neg 1) (fneg :f64 m) m)))

(defun jp-number (v)
  "a number into null Value V -> T, NIL when it is not one"
  (declare (type u64 v))
  (let ((a *jp-pos*) (integral 1))
    (declare (type u64 a integral))
    (jp-take-if 45)
    (unless (jp-digit-p (jp-peek)) (return-from jp-number nil))
    (loop while (jp-digit-p (jp-peek)) do (setq *jp-pos* (+ *jp-pos* 1)))
    (when (jp-take-if 46)
      (setq integral 0)
      (unless (jp-digit-p (jp-peek)) (return-from jp-number nil))
      (loop while (jp-digit-p (jp-peek)) do (setq *jp-pos* (+ *jp-pos* 1))))
    (when (or (jp-take-if 101) (jp-take-if 69))
      (setq integral 0)
      (unless (jp-take-if 43) (jp-take-if 45))
      (unless (jp-digit-p (jp-peek)) (return-from jp-number nil))
      (loop while (jp-digit-p (jp-peek)) do (setq *jp-pos* (+ *jp-pos* 1))))
    ;; an integer: int64 when negative, uint64 when not, while it fits (strtoll / strtoull)
    (when (= integral 1)
      (let ((neg (if (= (mem-read 8 a) 45) 1 0)) (m 0) (over 0))
        (declare (type u64 neg over) (type (unsigned-byte 64) m))
        (loop for i from (+ a neg) below *jp-pos*
              do (let ((d (- (mem-read 8 i) 48)))
                   (if (> m (floor (- #xFFFFFFFFFFFFFFFF d) 10))
                       (setq over 1)
                       (when (= over 0) (setq m (+ (* m 10) d))))))
        (cond ((and (= over 0) (= neg 0)) (jv-set v 3 m) (return-from jp-number t))
              ((and (= over 0) (<= m #x8000000000000000)) (jv-set v 2 (wrap 64 (- m))) (return-from jp-number t)))))
    (jv-set v 4 (jp-decimal a *jp-pos*))
    t))

(defun jp-array (v)
  "an array into null Value V -> T, NIL when it is not one"
  (declare (type u64 v))
  (when (= *jp-depth* +json-max-depth+) (return-from jp-array nil))
  (jp-take-if 91)
  (setq *jp-depth* (+ *jp-depth* 1))
  (jv-make v 6)
  (jp-skip)
  (when (jp-take-if 93) (setq *jp-depth* (- *jp-depth* 1)) (return-from jp-array t))
  (let ((s (mem-read 64 (jv-payload v) :le)))
    (loop
      (let ((e (jv-new v)) (n (jc-count s)))
        (jc-reserve s 8 (+ n 1))
        (mem-write 64 (+ (jc-items s) (* 8 n)) e :le)
        (mem-write 32 (+ s 8) (+ n 1) :le)
        (unless (jp-value e) (return-from jp-array nil))
        (jp-skip)
        (cond ((jp-take-if 44) nil)
              ((jp-take-if 93) (setq *jp-depth* (- *jp-depth* 1)) (return-from jp-array t))
              (t (return-from jp-array nil)))))))

(defun jp-object (v)
  "an object into null Value V -> T, NIL when it is not one; a key given twice keeps its last value"
  (declare (type u64 v))
  (when (= *jp-depth* +json-max-depth+) (return-from jp-object nil))
  (jp-take-if 123)
  (setq *jp-depth* (+ *jp-depth* 1))
  (jv-make v 7)
  (jp-skip)
  (when (jp-take-if 125) (setq *jp-depth* (- *jp-depth* 1)) (return-from jp-object t))
  (when (= *jp-key* 0) (setq *jp-key* (jtext-new)))
  (let ((s (mem-read 64 (jv-payload v) :le)))
    (loop
      (jp-skip)
      (jtext-clear *jp-key*)
      (unless (jp-string *jp-key*) (return-from jp-object nil))
      (jp-skip)
      (unless (jp-take-if 58) (return-from jp-object nil))
      (let ((e (jo-access s (jtext-bytes *jp-key*) (jtext-len *jp-key*))))
        (jv-release e)
        (unless (jp-value e) (return-from jp-object nil)))
      (jp-skip)
      (cond ((jp-take-if 44) nil)
            ((jp-take-if 125) (setq *jp-depth* (- *jp-depth* 1)) (return-from jp-object t))
            (t (return-from jp-object nil))))))

(defun jp-value (v)
  "a value into null Value V -> T, NIL when the text is not one"
  (declare (type u64 v))
  (jp-skip)
  (let ((c (jp-peek)))
    (cond ((= c 110) (jp-word "null"))
          ((= c 116) (when (jp-word "true") (jv-set v 1 1) t))
          ((= c 102) (when (jp-word "false") (jv-set v 1 0) t))
          ((= c 34) (jv-make v 5) (jp-string (jv-text v)))
          ((= c 91) (jp-array v))
          ((= c 123) (jp-object v))
          ((or (= c 45) (jp-digit-p c)) (jp-number v))
          (t nil))))

(defun json-parse (out text size)
  "parse the SIZE bytes at TEXT into Value OUT -> 0 or the parse error (OUT then null)"
  (declare (type u64 out text size))
  (jv-release out)
  (setq *jp-pos* text *jp-end* (+ text size) *jp-depth* 0)
  (if (and (> size 0) (jp-value out))
      0
      (progn (jv-release out) +json-error-parse+)))

;;; ---- the serializer ---------------------------------------------------------------------------------

(defconstant +f32-ten+ #x41200000)
(defconstant +f32-two-31+ #x4F000000)        ; 2147483648.0f

(defun jser-real (tx bits)
  "the double BITS as the library writes a real without a float format: as a float, its integer part
   (2147483647 past 2^31), then six decimals when one is not 0"
  (declare (type u64 tx bits))
  (let* ((f (fcvt :f32 :f64 :rne bits)) (neg (flt :f32 f 0)) (m (if (= neg 1) (fneg :f32 f) f))
         (nan (fnan-p :f32 m)) (big (and (not nan) (= (fle :f32 m +f32-two-31+) 0)))
         (ip (cond (nan #x8000000000000000) (big 2147483647) (t (fcvt-to-int :f32 :rtz m 0 #xFFFFFFFF))))
         (fr (if (or nan big) 0 (fsub :f32 :rne m (int-to-f :f32 :rne (wrap 32 ip)))))
         (nonzero 0))
    (declare (type u32 nonzero))
    (dotimes (i 6)
      (setq fr (fmul :f32 :rne fr +f32-ten+))
      (let ((d (mod (fcvt-to-int :f32 :rtz fr 0 #xFFFFFFFF) 10)))
        (setf (aref *json-digits* (+ 24 i)) (+ 48 d))
        (when (/= d 0) (setq nonzero 1))))
    (when (= neg 1) (jtext-push tx 45))
    (jtext-udec tx ip)
    (when (= nonzero 1)
      (jtext-push tx 46)
      (dotimes (i 6) (jtext-push tx (aref *json-digits* (+ 24 i))))))
  nil)

(defun jser-escaped (tx src n)
  "the N bytes at SRC as a JSON string after text TX's"
  (declare (type u64 tx src n))
  (jtext-push tx 34)
  (dotimes (i n)
    (let ((c (mem-read 8 (+ src i))))
      (case c
        (8 (jtext-literal tx "\\b")) (9 (jtext-literal tx "\\t")) (10 (jtext-literal tx "\\n"))
        (12 (jtext-literal tx "\\f")) (13 (jtext-literal tx "\\r")) (34 (jtext-literal tx "\\\""))
        (47 (jtext-literal tx "\\/")) (92 (jtext-literal tx "\\\\"))
        (otherwise
         (if (or (< c #x20) (= c #x7F))
             (progn (jtext-literal tx "\\u00")
                    (jtext-push tx (+ 48 (ash c -4)))
                    (let ((lo (logand c 15))) (jtext-push tx (if (< lo 10) (+ 48 lo) (+ 87 lo)))))
             (jtext-push tx c))))))
  (jtext-push tx 34)
  nil)

(defun jser (v tx)
  "Value V as JSON text after text TX's"
  (declare (type u64 v tx))
  (let ((p (jv-payload v)))
    (case (jv-type v)
      (1 (if (= (logand p #xFF) 0) (jtext-literal tx "false") (jtext-literal tx "true")))
      (2 (if (logbitp 63 p) (progn (jtext-push tx 45) (jtext-udec tx (wrap 64 (- p)))) (jtext-udec tx p)))
      (3 (jtext-udec tx p))
      (4 (jser-real tx p))
      (5 (let ((s (mem-read 64 p :le))) (jser-escaped tx (jtext-bytes s) (jtext-len s))))
      (6 (let ((s (mem-read 64 p :le)))
           (jtext-push tx 91)
           (dotimes (i (jc-count s))
             (when (> i 0) (jtext-push tx 44))
             (jser (ja-value s i) tx))
           (jtext-push tx 93)))
      (7 (let ((s (mem-read 64 p :le)))
           (jtext-push tx 123)
           (dotimes (i (jc-count s))
             (when (> i 0) (jtext-push tx 44))
             (let ((k (jo-key s i))) (jser-escaped tx (jtext-bytes k) (jtext-len k)))
             (jtext-push tx 58)
             (jser (jo-value s i) tx))
           (jtext-push tx 125)))
      (otherwise (jtext-literal tx "null"))))
  nil)

;;; ---- sce::Json::String -------------------------------------------------------------------------------

(defhle "libSceJson2" "_ZN3sce4Json6StringC1Ev" :ret :void :args ((self :addr))
  (mem-write 64 self (jtext-new) :le)
  self)
(defhle "libSceJson2" "_ZN3sce4Json6StringC1EPKc" :ret :void :args ((self :addr) (s :addr))
  (let ((tx (jtext-new)))
    (jtext-append tx s (jcstr-len s))
    (mem-write 64 self tx :le))
  self)
(defhle "libSceJson2" "_ZN3sce4Json6StringC1ERKS1_" :ret :void :args ((self :addr) (other :addr))
  (let ((tx (jtext-new)) (o (mem-read 64 other :le)))
    (when (/= o 0) (jtext-append tx (jtext-bytes o) (jtext-len o)))
    (mem-write 64 self tx :le))
  self)
(defhle "libSceJson2" "_ZN3sce4Json6StringD1Ev" :ret :void :args ((self :addr))
  (jtext-free (mem-read 64 self :le))
  (mem-write 64 self 0 :le)
  0)
(defhle "libSceJson2" "_ZN3sce4Json6StringaSERKS1_" :ret :addr :args ((self :addr) (other :addr))
  (let ((tx (mem-read 64 self :le)) (o (mem-read 64 other :le)))
    (when (and (/= tx 0) (/= o 0) (/= tx o)) (jtext-assign tx (jtext-bytes o) (jtext-len o))))
  self)
(defhle "libSceJson2" "_ZNK3sce4Json6String5c_strEv" :ret :addr :args ((self :addr))
  (let ((tx (mem-read 64 self :le))) (if (= tx 0) (json-empty-bytes) (jtext-bytes tx))))
(defhle "libSceJson2" "_ZNK3sce4Json6String6lengthEv" :ret :usize :args ((self :addr))
  (let ((tx (mem-read 64 self :le))) (if (= tx 0) 0 (jtext-len tx))))

;;; ---- sce::Json::Array and Object ------------------------------------------------------------------

(defhle "libSceJson2" "_ZN3sce4Json5ArrayC1Ev" :ret :void :args ((self :addr)) (mem-write 64 self (jc-new 0) :le) self)
(defhle "libSceJson2" "_ZN3sce4Json5ArrayD1Ev" :ret :void :args ((self :addr))
  (jc-destroy (mem-read 64 self :le) 6)
  (mem-write 64 self 0 :le)
  0)
(defhle "libSceJson2" "_ZNK3sce4Json5Array4sizeEv" :ret :usize :args ((self :addr)) (jc-count-of self))
(defhle "libSceJson2" "_ZNK3sce4Json5Array4backEv" :ret :addr :args ((self :addr))
  (let ((n (jc-count-of self)))
    (if (= n 0) (json-null) (ja-value (mem-read 64 self :le) (- n 1)))))
(defhle "libSceJson2" "_ZN3sce4Json5Array9push_backERKNS0_5ValueE" :ret :void :args ((self :addr) (value :addr))
  (let ((s (mem-read 64 self :le)))
    (when (/= s 0) (ja-push s value)))
  0)

(defhle "libSceJson2" "_ZN3sce4Json6ObjectC1Ev" :ret :void :args ((self :addr)) (mem-write 64 self (jc-new 0) :le) self)
(defhle "libSceJson2" "_ZN3sce4Json6ObjectC1ERKS1_" :ret :void :args ((self :addr) (other :addr))
  (mem-write 64 self (jc-copy (mem-read 64 other :le) 7 0) :le)
  self)
(defhle "libSceJson2" "_ZN3sce4Json6ObjectD1Ev" :ret :void :args ((self :addr))
  (jc-destroy (mem-read 64 self :le) 7)
  (mem-write 64 self 0 :le)
  0)
;; a copy of OTHER made before SELF's items go: OTHER may be one of them
(defhle "libSceJson2" "_ZN3sce4Json6ObjectaSERKS1_" :ret :addr :args ((self :addr) (other :addr))
  (unless (= self other)
    (let* ((old (mem-read 64 self :le)) (owner (if (= old 0) 0 (mem-read 64 (+ old 16) :le)))
           (s (jc-copy (mem-read 64 other :le) 7 owner)))
      (mem-write 64 self s :le)
      (when (/= owner 0)
        (dotimes (i (jc-count s)) (mem-write 64 (jo-value s i) owner :le)))
      (jc-destroy old 7)))
  self)
(defhle "libSceJson2" "_ZN3sce4Json6Object5clearEv" :ret :void :args ((self :addr))
  (let ((s (mem-read 64 self :le))) (when (/= s 0) (jc-clear s 7)))
  0)
(defhle "libSceJson2" "_ZN3sce4Json6ObjectixERKNS0_6StringE" :ret :addr :args ((self :addr) (key :addr))
  (let ((s (mem-read 64 self :le)) (tx (if (= key 0) 0 (mem-read 64 key :le))))
    (if (or (= s 0) (= tx 0)) (json-null) (jo-access s (jtext-bytes tx) (jtext-len tx)))))

;;; ---- sce::Json::Value ---------------------------------------------------------------------------------

(defhle "libSceJson2" "_ZN3sce4Json5ValueC1Ev" :ret :void :args ((self :addr)) (jv-init self) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1Eb" :ret :void :args ((self :addr) (b :bool))
  (jv-init self) (jv-set self 1 (if (= (logand b #xFF) 0) 0 1)) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1El" :ret :void :args ((self :addr) (i :i64)) (jv-init self) (jv-set self 2 i) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1Em" :ret :void :args ((self :addr) (u :u64)) (jv-init self) (jv-set self 3 u) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1Ed" :ret :void :args ((self :addr) (d :f64))
  (jv-init self) (jv-set self 4 d) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1EPKc" :ret :void :args ((self :addr) (s :addr))
  (jv-init self) (jv-set self 5 (jstring-new s (jcstr-len s))) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1ERKNS0_6StringE" :ret :void :args ((self :addr) (str :addr))
  (jv-init self)
  (let ((tx (if (= str 0) 0 (mem-read 64 str :le))))
    (when (/= tx 0) (jv-set self 5 (jstring-new (jtext-bytes tx) (jtext-len tx)))))
  self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1ERKNS0_5ArrayE" :ret :void :args ((self :addr) (array :addr))
  (jv-init self)
  (let ((s (mem-read 64 array :le)))
    (when (/= s 0)
      (let ((h (heap-alloc 8 16))) (mem-write 64 h (jc-copy s 6 self) :le) (jv-set self 6 h))))
  self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1ERKNS0_6ObjectE" :ret :void :args ((self :addr) (object :addr))
  (jv-init self)
  (let ((s (mem-read 64 object :le)))
    (when (/= s 0)
      (let ((h (heap-alloc 8 16))) (mem-write 64 h (jc-copy s 7 self) :le) (jv-set self 7 h))))
  self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1ERKS1_" :ret :void :args ((self :addr) (other :addr)) (jv-init self) (jv-copy self other) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueC1ENS0_9ValueTypeE" :ret :void :args ((self :addr) (type :i32))
  (jv-init self) (when (<= (wrap 32 type) 7) (jv-make self (wrap 32 type))) self)
(defhle "libSceJson2" "_ZN3sce4Json5ValueD1Ev" :ret :void :args ((self :addr)) (jv-release self) 0)
(defhle "libSceJson2" "_ZN3sce4Json5ValueaSERKS1_" :ret :addr :args ((self :addr) (other :addr)) (jv-assign self other) self)
;; set(ValueType): a value of that type already is left as it is; another becomes the type's empty value
(defhle "libSceJson2" "_ZN3sce4Json5Value3setENS0_9ValueTypeE" :ret :void :args ((self :addr) (type :i32))
  (let ((ty (wrap 32 type)))
    (cond ((> ty 7) (say 1 "json: Value::set of type " (udec ty) " refused"))
          ((/= ty (jv-type self)) (jv-release self) (jv-make self ty))))
  0)
(defhle "libSceJson2" "_ZNK3sce4Json5Value7getTypeEv" :ret :i32 :args ((self :addr)) (jv-type self))
(defhle "libSceJson2" "_ZNK3sce4Json5Value5countEv" :ret :usize :args ((self :addr))
  (let ((ty (jv-type self))) (if (or (= ty 6) (= ty 7)) (jc-count-of (jv-payload self)) 0)))
(defhle "libSceJson2" "_ZNK3sce4Json5Value10getBooleanEv" :ret :addr :args ((self :addr))
  (if (= (jv-type self) 1) (+ self 16) (+ (json-statics) 32)))
(defhle "libSceJson2" "_ZNK3sce4Json5Value10getIntegerEv" :ret :addr :args ((self :addr))
  (let ((ty (jv-type self))) (if (or (= ty 2) (= ty 3)) (+ self 16) (+ (json-statics) 40))))
(defhle "libSceJson2" "_ZNK3sce4Json5Value11getUIntegerEv" :ret :addr :args ((self :addr))
  (let ((ty (jv-type self))) (if (or (= ty 2) (= ty 3)) (+ self 16) (+ (json-statics) 40))))
(defhle "libSceJson2" "_ZNK3sce4Json5Value7getRealEv" :ret :addr :args ((self :addr))
  (if (= (jv-type self) 4) (+ self 16) (+ (json-statics) 48)))
(defhle "libSceJson2" "_ZNK3sce4Json5Value9getStringEv" :ret :addr :args ((self :addr))
  (if (= (jv-type self) 5) (jv-payload self) (+ (json-statics) 64)))
(defhle "libSceJson2" "_ZNK3sce4Json5Value8getArrayEv" :ret :addr :args ((self :addr))
  (if (= (jv-type self) 6) (jv-payload self) (+ (json-statics) 96)))
(defhle "libSceJson2" "_ZNK3sce4Json5Value9getObjectEv" :ret :addr :args ((self :addr))
  (if (= (jv-type self) 7) (jv-payload self) (+ (json-statics) 128)))
(defhle "libSceJson2" "_ZNK3sce4Json5ValueixEPKc" :ret :addr :args ((self :addr) (key :addr))
  (jo-lookup self key (jcstr-len key)))
;; [i]: an array's item i, or an object's member i in key order
(defhle "libSceJson2" "_ZNK3sce4Json5ValueixEm" :ret :addr :args ((self :addr) (index :usize))
  (let* ((ty (jv-type self)) (h (if (or (= ty 6) (= ty 7)) (jv-payload self) 0)))
    (if (>= index (jc-count-of h))
        (json-null)
        (let ((s (mem-read 64 h :le))) (if (= ty 6) (ja-value s index) (jo-value s index))))))
;; referArray / referObject: a null value becomes an empty one of the type; a value of another type is
;; refused (the library throws), the shared empty one given
(defmacro define-json-refer (name type static)
  `(defhle "libSceJson2" ,name (self)
     (let ((ty (jv-type self)))
       (when (= ty 0) (jv-make self ,type))
       (if (= (jv-type self) ,type)
           (jv-payload self)
           (progn (say 1 ,(format nil "json: ~A of a value of type " name) (udec ty) " refused")
                  (+ (json-statics) ,static))))))
(define-json-refer "_ZN3sce4Json5Value10referArrayEv" 6 96)
(define-json-refer "_ZN3sce4Json5Value11referObjectEv" 7 128)
;; serialize(String&): the text after OUT's
(defhle "libSceJson2" "_ZN3sce4Json5Value9serializeERNS0_6StringE" :ret :i32 :args ((self :addr) (out :addr))
  (let ((tx (if (= out 0) 0 (mem-read 64 out :le))))
    (when (/= tx 0) (jser self tx)))
  0)
(defhle "libSceJson2" "_ZN3sce4Json6Parser5parseERNS0_5ValueEPKcm" :ret :i32 :args ((out :addr) (text :addr) (size :usize))
  (if (or (= out 0) (= text 0)) +json-error-parse+ (json-parse out text size)))

;;; ---- Object's size and iterator ------------------------------------------------------------------------

(defhle "libSceJson2" "_ZNK3sce4Json6Object4sizeEv" :ret :usize :args ((self :addr)) (jc-count-of self))

(defun jo-iter-new (result self index)
  "the iterator at RESULT at member INDEX of Object SELF -> RESULT"
  (declare (type u64 result self index))
  (let ((st (heap-alloc 16 16)))
    (mem-write 64 st (if (= self 0) 0 (mem-read 64 self :le)) :le)
    (mem-write 64 (+ st 8) index :le)
    (mem-write 64 result st :le)
    result))
;; begin() and end() return their iterator in the caller's memory (its address the hidden first
;; argument)
(defhle "libSceJson2" "_ZNK3sce4Json6Object5beginEv" :ret :addr :args ((result :addr) (self :addr)) (jo-iter-new result self 0))
(defhle "libSceJson2" "_ZNK3sce4Json6Object3endEv" :ret :addr :args ((result :addr) (self :addr)) (jo-iter-new result self (jc-count-of self)))
(defhle "libSceJson2" "_ZN3sce4Json6Object8iteratorD1Ev" :ret :void :args ((self :addr))
  (let ((st (mem-read 64 self :le))) (when (/= st 0) (heap-free st)))
  (mem-write 64 self 0 :le)
  0)
(defhle "libSceJson2" "_ZN3sce4Json6Object8iteratorppEv" :ret :addr :args ((self :addr))
  (let ((st (mem-read 64 self :le)))
    (when (/= st 0) (mem-write 64 (+ st 8) (+ (mem-read 64 (+ st 8) :le) 1) :le)))
  self)
;; *it: the member's Pair; the end's (or a member gone) the shared null Pair
(defhle "libSceJson2" "_ZNK3sce4Json6Object8iteratordeEv" :ret :addr :args ((self :addr))
  (let* ((st (mem-read 64 self :le)) (s (if (= st 0) 0 (mem-read 64 st :le)))
         (i (if (= st 0) 0 (mem-read 64 (+ st 8) :le))))
    (if (or (= s 0) (>= i (jc-count s))) (+ (json-statics) 160) (jo-pair s i))))
(defhle "libSceJson2" "_ZNK3sce4Json6Object8iteratorneERKS2_" :ret :bool :args ((self :addr) (other :addr))
  (let ((a (mem-read 64 self :le)) (b (mem-read 64 other :le)))
    (if (or (= a 0) (= b 0))
        0
        (if (and (= (mem-read 64 a :le) (mem-read 64 b :le)) (= (mem-read 64 (+ a 8) :le) (mem-read 64 (+ b 8) :le))) 0 1))))

;;; ---- initialization --------------------------------------------------------------------------------------
;;; InitParameter2 (40 bytes): the allocator (a MemAllocator*) at 0, its user data at 8, the file
;;; buffer's size at 16, the special float format (s32: 2 by default) at 24. An Initializer's first byte
;;; says whether it initialized the library. MemAllocator is the game's class: its base constructor and
;;; destructor have nothing of the library's to set (the game's own constructor sets its vtable). As
;;; [ANYPS5] core/libs/prx/libSceJson2

(defconstant +json-error-already-initialized+ #x80848111)
(defconstant +json-error-invalid-argument+ #x80848120)
(declaim (type u32 *json-initialized*))
(defparameter *json-initialized* 0)

(defhle "libSceJson2" "_ZN3sce4Json12MemAllocatorC2Ev" :ret :void :args ((self :addr)) 0)
(defhle "libSceJson2" "_ZN3sce4Json12MemAllocatorD2Ev" :ret :void :args ((self :addr)) 0)
(defhle "libSceJson2" "_ZN3sce4Json14InitParameter2C1Ev" :ret :void :args ((self :addr))
  (dotimes (i 5) (mem-write 64 (+ self (* 8 i)) 0 :le))
  (mem-write 32 (+ self 24) 2 :le)
  self)
(defhle "libSceJson2" "_ZN3sce4Json14InitParameter212setAllocatorEPNS0_12MemAllocatorEPv" :ret :void :args ((self :addr) (allocator :addr) (data :addr))
  (mem-write 64 self allocator :le)
  (mem-write 64 (+ self 8) data :le)
  0)
(defhle "libSceJson2" "_ZN3sce4Json14InitParameter217setFileBufferSizeEm" :ret :void :args ((self :addr) (size :usize))
  (mem-write 64 (+ self 16) size :le)
  0)
(defhle "libSceJson2" "_ZN3sce4Json11InitializerC1Ev" :ret :void :args ((self :addr)) (mem-write 8 self 0) self)
(defhle "libSceJson2" "_ZN3sce4Json11Initializer10initializeEPKNS0_14InitParameter2E" :ret :i32 :args ((self :addr) (param :addr))
  (cond ((or (= *json-initialized* 1) (/= (mem-read 8 self) 0)) +json-error-already-initialized+)
        ((or (= param 0) (= (mem-read 64 param :le) 0) (> (mem-read 32 (+ param 24) :le) 2))
         +json-error-invalid-argument+)
        (t (setq *json-initialized* 1)
           (mem-write 8 self 1)
           (say 1 "json: initialized; the game's allocator at " (hex (mem-read 64 param :le) 8)
                " is not called (the C library's heap is used)")
           0)))
;; the destructor terminates what this Initializer initialized
(defhle "libSceJson2" "_ZN3sce4Json11InitializerD1Ev" :ret :void :args ((self :addr))
  (when (/= (mem-read 8 self) 0) (setq *json-initialized* 0) (mem-write 8 self 0))
  0)
