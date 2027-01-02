;;;; tree.lisp - the AVM2 display tree: timeline children and script children in one list of each parent.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each character that a timeline places is a display object of the script [RUFFLE
;;;; core/src/display_object/container.rs]. A placed sprite has a movie slot (*MV-OBJ*). Any other
;;;; character has no slot: its display entry names its object (+DL-OBJ+), and the object keeps its
;;;; character, its parent's slot and its depth in hidden properties. A symbol that a script makes
;;;; with NEW gets a slot without a parent. The picture and the pointer walk this one tree.
;;;;
;;;; Not described: a blend mode, a filter that a PlaceObject3 tag gives, and a sprite in a button
;;;; state.

(in-package :sys.flash)

(declaim (type s32 *loc-a* *loc-b* *loc-c* *loc-d* *loc-tx* *loc-ty*) (type u32 *tree-kid* *tree-loose*))
(defparameter *loc-a* 0)
(defparameter *loc-b* 0)
(defparameter *loc-c* 0)
(defparameter *loc-d* 0)
(defparameter *loc-tx* 0)
(defparameter *loc-ty* 0)
(defparameter *tree-kid* 0)             ; the object whose character is drawn
(defparameter *tree-loose* 0)

(defconstant +chr-dict+ 65536)

;;; ---- the entry and the character of an object ---------------------------------------------

(defun tree-obj-p (o ty)
  "1 if O is an instance of the class TY"
  (declare (type u32 o ty))
  (if (= o 0) 0 (sys-child-of (avm2-obj-cls o) ty)))

(defun tree-place-note (cpu o mid depth)
  "remember that the timeline of movie MID placed O at DEPTH"
  (declare (type isa.avm2:avm2 cpu) (type u32 o) (type u16 mid depth))
  (hle-obj-set-int cpu o (lit "tl movie") (+ mid 1))
  (hle-obj-set-int cpu o (lit "tl depth") depth))

(defun hle-avm2-dl-entry (o)
  "the display entry of the timeline that placed O, or #xFFFFFFFF"
  (declare (type u32 o))
  (let* ((cpu *rt-avm2*) (mid (if (= o 0) 0 (hle-obj-get-int o (lit "tl movie")))))
    (declare (type isa.avm2:avm2 cpu) (type u32 mid))
    (when (or (= mid 0) (> mid +mv-max+) (/= (aref *mv-used* (- mid 1)) 1))
      (return-from hle-avm2-dl-entry #xFFFFFFFF))
    (let ((i (dl-find (wrap 16 (- mid 1)) (wrap 16 (hle-obj-get-int o (lit "tl depth"))))))
      (declare (type u32 i))
      (if (= i #xFFFFFFFF)
          i
          (let ((e (+ (dl-base (wrap 16 (- mid 1))) (* i +dl-size+))))
            (declare (type u32 e))
            (if (= (aref *dl* (+ e +dl-obj+)) o) e #xFFFFFFFF))))))

(defun tree-char-slot (o)
  "make the dictionary of O's character current -> its slot there, or #xFFFFFFFF"
  (declare (type u32 o))
  (let* ((cpu *rt-avm2*) (c (hle-obj-get-int o (lit "chr"))))
    (declare (type isa.avm2:avm2 cpu) (type u32 c))
    (if (or (= c 0) (= (hle-obj-get-int o (lit "has parts")) 1))
        #xFFFFFFFF
        (progn (setq *mv-cur-dict* (floor c +chr-dict+))
               (dict-find (wrap 16 (logand c #xFFFF)))))))

(defun tree-char-class (cpu tt)
  "the builtin class of a character that tag TT defines and that is no sprite, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u16 tt) (ignorable cpu))
  (cond ((or (= tt swf-tag-define-button) (= tt swf-tag-define-button2)) (api-class "SimpleButton"))
        ((= tt swf-tag-define-edit-text) (api-class "TextField"))
        ((or (= tt swf-tag-define-text) (= tt swf-tag-define-text2)) (api-class "StaticText"))
        ((or (= tt swf-tag-define-shape) (= tt swf-tag-define-shape2) (= tt swf-tag-define-shape3)
             (= tt swf-tag-define-shape4))
         (api-class "Shape"))
        (t 0)))

;;; ---- text fields that a DefineEditText tag makes --------------------------------------------

(defun tree-plain-text (cpu ea len html)
  "the text that a script reads for the LEN initial bytes at EA, which are markup if HTML is 1"
  (declare (type isa.avm2:avm2 cpu) (type u32 ea len html))
  (when (= html 0) (return-from tree-plain-text (isa.avm2:avm2-make-str cpu ea len)))
  (let ((buf (rt-alloc (+ len 1))) (n 0) (i 0))
    (declare (type u32 buf n i))
    (when (= buf 0) (return-from tree-plain-text 0))
    (loop while (< i len) do
      (let ((c (mem-read 8 (+ ea i))))
        (declare (type u32 c))
        (cond
          ((= c 60)                     ; a tag: the end of a paragraph and a break are a line end
           (let ((c1 (if (< (+ i 1) len) (edit-text-lc (mem-read 8 (+ ea i 1))) 0))
                 (c2 (if (< (+ i 2) len) (edit-text-lc (mem-read 8 (+ ea i 2))) 0)))
             (declare (type u32 c1 c2))
             (when (or (and (= c1 47) (= c2 112)) (and (= c1 98) (= c2 114)))
               (mem-write 8 (+ buf n) 13)
               (setq n (+ n 1)))
             (loop while (and (< i len) (/= (mem-read 8 (+ ea i)) 62)) do (setq i (+ i 1)))
             (setq i (+ i 1))))
          ((and (= c 38) (= (edit-text-entity ea i len) 1))
           (mem-write 8 (+ buf n) (logand *et-ent-code* 255))
           (setq n (+ n 1) i *et-ent-end*))
          (t (mem-write 8 (+ buf n) c)
             (setq n (+ n 1) i (+ i 1))))))
    ;; the last paragraph ends without a line end
    (when (and (> n 0) (= (mem-read 8 (+ buf (- n 1))) 13)) (setq n (- n 1)))
    (isa.avm2:avm2-make-str cpu buf n)))

(defun tree-edit-init (cpu o s)
  "give the TextField O the properties of the DefineEditText character in slot S [SWF19]"
  (declare (type isa.avm2:avm2 cpu) (type u32 o s))
  (let* ((ea (aref *ch-ea* s)) (end (+ ea (aref *ch-len* s))) (p (+ ea 2))
         (nb (ash (mem-read 8 p) -3)) (text (lit "")) (html 0))
    (declare (type u32 ea end p nb text html))
    (when (< (aref *ch-len* s) 12) (return-from tree-edit-init nil))
    (hle-mtx-setf cpu o *hle-bw-str*
                  (fdiv :f64 :rne (int-to-f :f64 :rne (- (sext 32 (swf-read-sbits p (+ 5 nb) nb))
                                                         (sext 32 (swf-read-sbits p 5 nb))))
                        (fconst :f64 20.0)))
    (hle-mtx-setf cpu o *hle-bh-str*
                  (fdiv :f64 :rne (int-to-f :f64 :rne (- (sext 32 (swf-read-sbits p (+ 5 (* 3 nb)) nb))
                                                         (sext 32 (swf-read-sbits p (+ 5 (* 2 nb)) nb))))
                        (fconst :f64 20.0)))
    (setq p (+ p (ash (+ 5 (* 4 nb) 7) -3)))
    (let ((f1 (mem-read 8 p)) (f2 (mem-read 8 (+ p 1))) (color 0))
      (declare (type u32 f1 f2 color))
      (setq p (+ p 2) html (logand (ash f2 -1) 1))
      (when (/= (logand f1 1) 0) (setq p (+ p 2)))
      (when (/= (logand f2 #x80) 0)     ; the name of a font class
        (setq p (+ p (edit-text-cstr-len p end) 1)))
      (when (/= (logand (logior f1 (ash f2 -7)) 1) 0) (setq p (+ p 2)))
      (when (/= (logand f1 4) 0)
        (setq color (logior (ash (mem-read 8 p) 16) (ash (mem-read 8 (+ p 1)) 8) (mem-read 8 (+ p 2)))
              p (+ p 4)))
      (when (/= (logand f1 2) 0)
        (hle-obj-set-int cpu o (lit "maxChars") (le16 p))
        (setq p (+ p 2)))
      (when (/= (logand f2 #x20) 0) (setq p (+ p 9)))
      (setq p (+ p (edit-text-cstr-len p end) 1))
      (when (and (/= (logand f1 #x80) 0) (< p end))
        (setq text (tree-plain-text cpu p (edit-text-cstr-len p end) html)))
      (hle-obj-set-int cpu o *hle-textcolor-str* color)
      (isa.avm2:avm2-obj-set cpu o (lit "type") isa.avm2:+t-str+
                             (wrap 64 (if (/= (logand f1 8) 0) (lit "dynamic") (lit "input"))))
      (isa.avm2:avm2-obj-set cpu o (lit "wordWrap") isa.avm2:+t-bool+ (wrap 64 (logand (ash f1 -6) 1)))
      (isa.avm2:avm2-obj-set cpu o (lit "multiline") isa.avm2:+t-bool+ (wrap 64 (logand (ash f1 -5) 1)))
      (isa.avm2:avm2-obj-set cpu o (lit "displayAsPassword") isa.avm2:+t-bool+ (wrap 64 (logand (ash f1 -4) 1)))
      (isa.avm2:avm2-obj-set cpu o (lit "selectable") isa.avm2:+t-bool+ (wrap 64 (logxor (logand (ash f2 -4) 1) 1)))
      (isa.avm2:avm2-obj-set cpu o *hle-text-str* isa.avm2:+t-str+ (wrap 64 text))
      ;; the tag's own layout draws until a script gives other text
      (isa.avm2:avm2-obj-set cpu o (lit "tag text") isa.avm2:+t-str+ (wrap 64 text))))
  nil)

(defun tree-edit-text (o)
  "leave the text that a script gave the text field O of a tag in *HLE-EDIT-TEXT-EA* -> 1, or 0"
  (declare (type u32 o))
  (let ((cpu *rt-avm2*) (now (if (= o 0) 0 (hle-obj-ref-str o *hle-text-str*))))
    (declare (type isa.avm2:avm2 cpu) (type u32 now))
    (if (or (= now 0) (= now (hle-obj-ref-str o (lit "tag text"))))
        0
        (progn (setq *hle-edit-text-ea* (+ now isa.avm2:+avm2-str-data+)
                     *hle-edit-text-len* (hle-str-len now))
               1))))

(defun hle-obj-ref-str (o key)
  "the string property KEY of O, or 0"
  (declare (type u32 o key))
  (if (and (= (hle-obj-find o key) 1) (= *rt-find-tag* isa.avm2:+t-str+)) (wrap 32 *rt-find-val*) 0))

;;; ---- children in depth order ----------------------------------------------------------------

(defun tree-place-index (parentobj depth)
  "the index of a new timeline child at DEPTH: below the first child that has a greater depth"
  (declare (type u32 parentobj) (type u16 depth))
  (let ((kid (hle-obj-ref parentobj *hle-first-str*)) (k 0))
    (declare (type u32 kid k))
    (loop
      (when (= kid 0) (return k))
      (let ((e (hle-avm2-dl-entry kid)))
        (declare (type u32 e))
        (when (and (/= e #xFFFFFFFF) (> (aref *dl* (+ e +dl-depth+)) depth)) (return k)))
      (setq kid (hle-obj-ref kid *hle-next-str*) k (+ k 1)))))

(declaim (type u32 *tree-names*))
(defparameter *tree-names* 0)           ; the display objects that have a name of their own number

(defun tree-default-name (cpu o)
  "the display object O has no name yet: it is instanceN, and gets its text when a script asks [RUFFLE
   core/src/display_object.rs, set_default_instance_name]"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (when (and (= (hle-obj-find o (lit "name")) 0) (= (hle-obj-get-int o (lit "own number")) 0))
    (setq *tree-names* (+ *tree-names* 1))
    (hle-obj-set-int cpu o (lit "own number") *tree-names*))
  nil)

(defun tree-name (cpu o)
  "the name of the display object O that has no property for it -> a string, or 0 for the stage"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((n (hle-obj-get-int o (lit "own number"))))
    (declare (type u32 n))
    (if (= n 0) 0 (vm2-cat cpu (lit "instance") (isa.avm2:avm2-index-str cpu n)))))

(defun tree-link (cpu mid e parentobj o)
  "make O the object of entry E of movie MID, a child of PARENTOBJ at the depth and name of E"
  (declare (type isa.avm2:avm2 cpu) (type u16 mid) (type u32 e parentobj o))
  (let ((depth (wrap 16 (aref *dl* (+ e +dl-depth+)))) (n (aref *dl* (+ e +dl-name-len+))) (at 0))
    (declare (type u16 depth) (type u32 n at))
    (setq at (tree-place-index parentobj depth))
    (tree-place-note cpu o mid depth)
    (setf (aref *dl* (+ e +dl-obj+)) o)
    (hle-avm2-child-insert cpu parentobj o at)
    (when (= n 0) (tree-default-name cpu o))
    (when (> n 0)
      (let ((s (isa.avm2:avm2-make-str cpu (aref *dl* (+ e +dl-name-ea+)) n)))
        (declare (type u32 s))
        (isa.avm2:avm2-obj-set cpu o (lit "name") isa.avm2:+t-str+ (wrap 64 s))
        (hle-obj-set-int cpu o (lit "tl named") 1)
        (vm2-put-public cpu parentobj s isa.avm2:+t-obj+ (wrap 64 o)))))
  nil)

(defun tree-bind-char (cpu mid e parentobj)
  "make the object of entry E of movie MID, whose character is no sprite"
  (declare (type isa.avm2:avm2 cpu) (type u16 mid) (type u32 e parentobj))
  (let ((old *mv-cur-dict*) (cid (wrap 16 (aref *dl* (+ e +dl-char+)))) (s 0) (own 0) (rec 0))
    (declare (type u32 old s own rec) (type u16 cid))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
    (setq s (dict-find cid))
    (when (/= s #xFFFFFFFF)
      (setq own (tree-char-class cpu (aref *ch-type* s))
            rec (rt-sym-class-rec cpu *mv-cur-dict* cid))
      (if (= (bitmap-tag-p (aref *ch-type* s)) 1)
          (let ((o (symbits-place cpu rec s)))
            (declare (type u32 o))
            (when (/= o 0) (tree-link cpu mid e parentobj o))
            (setq rec 0))
          (when (or (= rec 0) (= own 0)) (setq rec own)))
      (when (/= rec 0)
        (let ((o (avm2-make-instance cpu rec)))
          (declare (type u32 o))
          (when (/= o 0)
            (hle-obj-set-int cpu o (lit "chr") (+ cid (* *mv-cur-dict* +chr-dict+)))
            (when (= (aref *ch-type* s) swf-tag-define-edit-text) (tree-edit-init cpu o s))
            (tree-link cpu mid e parentobj o)
            (hle-avm2-clip-queue rec o)))))
    (setq *mv-cur-dict* old))
  nil)

(defun hle-avm2-bind-tree (cpu mid parentobj level)
  "make the objects that the display list of movie MID lacks, below PARENTOBJ"
  (declare (type isa.avm2:avm2 cpu) (type u16 mid) (type u32 parentobj level))
  (when (or (= parentobj 0) (>= mid +mv-max+) (> level 32) (= (aref *mv-used* mid) 0))
    (return-from hle-avm2-bind-tree nil))
  (dotimes (i (aref *mv-count* mid))
    (let* ((e (+ (dl-base mid) (* i +dl-size+))) (child (aref *dl* (+ e +dl-child+)))
           (o (aref *dl* (+ e +dl-obj+))))
      (declare (type u32 e child o))
      (cond
        ((and (/= child +mv-none+) (< child +mv-max+))
         (when (= (aref *mv-obj* child) 0)
           (let ((rec (rt-sym-class-rec cpu (wrap 32 (aref *mv-dict* mid)) (wrap 16 (aref *dl* (+ e +dl-char+))))))
             (declare (type u32 rec))
             (when (= rec 0) (setq rec (api-class "MovieClip")))
             (setq o (avm2-make-instance cpu rec))
             (when (/= o 0)
               (setf (aref *mv-obj* child) o
                     (aref *hle-fs-last-clip* child) 0)
               (hle-obj-set-int cpu o (lit "mid") (+ child 1))
               (tree-link cpu mid e parentobj o)
               (hle-avm2-clip-queue rec o))))
         (when (/= o 0) (hle-avm2-bind-tree cpu (wrap 16 child) o (+ level 1))))
        ((= o 0) (tree-bind-char cpu mid e parentobj)))
      ;; a transform that a script gave stays when the timeline moves the entry
      (when (and (/= o 0) (= (hle-obj-get-int o (lit "own place")) 1)) (hle-avm2-sync-entry o e))))
  nil)

(defun hle-avm2-entry-free (o e)
  "the timeline takes O, the object of one of its entries, away. E is the entry if the clip around O
   goes with it: such a clip keeps its children and their names, as a script can still hold it"
  (declare (type u32 o e))
  (when (or (= o 0) (/= *rt-vm* +vm-avm2+)) (return-from hle-avm2-entry-free nil))
  (let* ((cpu *rt-avm2*) (p (hle-obj-ref o *hle-parent-str*)))
    (declare (type isa.avm2:avm2 cpu) (type u32 p))
    (hle-obj-set-int cpu o (lit "tl movie") 0)
    (when (/= e #xFFFFFFFF)
      (tree-keep-place cpu o e)
      (return-from hle-avm2-entry-free nil))
    (when (/= p 0)
      (when (= (hle-obj-get-int o (lit "tl named")) 1)
        (let ((s (hle-obj-ref-str o (lit "name"))))
          (declare (type u32 s))
          (when (/= s 0) (vm2-put-public cpu p s isa.avm2:+t-null+ 0))))
      (hle-avm2-child-remove cpu p o)
      (hle-avm2-focus-cleanup cpu)))
  nil)

(defun hle-avm2-movie-unbind (mid)
  "movie MID ends: its object has no timeline any more"
  (declare (type u16 mid))
  (when (and (= *rt-vm* +vm-avm2+) (> mid 0) (< mid +mv-max+))
    (let ((o (aref *mv-obj* mid)) (cpu *rt-avm2*))
      (declare (type u32 o) (type isa.avm2:avm2 cpu))
      (when (/= o 0)
        (hle-avm2-snap-save cpu o mid)
        (hle-obj-set-int cpu o (lit "mid") 0)))
    (setf (aref *mv-obj* mid) 0
          (aref *hle-fs-last-clip* mid) 0))
  1)

(defun avm2-mov-of-obj (o)
  "the movie slot of the AVM2 object O, or #xFFFF"
  (declare (type u32 o))
  (when (= o 0) (return-from avm2-mov-of-obj #xFFFF))
  (when (= (aref *mv-obj* 0) o) (return-from avm2-mov-of-obj 0))
  (let* ((cpu *rt-avm2*) (m (hle-obj-get-int o (lit "mid"))))
    (declare (type isa.avm2:avm2 cpu) (type u32 m))
    (if (or (= m 0) (> m +mv-max+) (/= (aref *mv-obj* (- m 1)) o)) #xFFFF (wrap 16 (- m 1)))))

;;; ---- symbols that a script makes ------------------------------------------------------------

(defun tree-loose-slot ()
  "free the movie slot of one object that a script removed from the tree -> 1, or 0"
  (dotimes (k (- +mv-max+ 1) 0)
    (let ((m (+ (mod (+ *tree-loose* k) (- +mv-max+ 1)) 1)))
      (declare (type u32 m))
      (when (and (= (aref *mv-used* m) 1) (= (aref *mv-parent* m) +mv-none+) (/= (aref *mv-obj* m) 0)
                 (= (hle-obj-get-int (aref *mv-obj* m) (let ((cpu *rt-avm2*)) (lit "left"))) 1))
        (setq *tree-loose* m)
        (mv-free (wrap 16 m))
        (return 1)))))

(defparameter *tree-sym-dict* 0)

(defun tree-symbol-char (cpu rec)
  "the character that the class REC, or the nearest superclass that has one, names in the SWF
   that defines the class -> its id with the dictionary in *TREE-SYM-DICT*, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (loop
    (when (or (= rec 0) (= (cls-word rec isa.avm2:+avm2-cls-inst+) 0)) (return 0))
    (let ((s (vm2-dotted cpu (cls-word rec isa.avm2:+avm2-cls-name+)))
          (dom (mem-read 32 (+ (cls-word rec isa.avm2:+avm2-cls-unit+) abc-ix-dom))))
      (declare (type u32 s dom))
      (when (/= s 0)
        (dotimes (d +mv-dict-max+)
          (when (= (aref *ld-dom* d) dom)
            (let ((c (rt-sym-char-exact (wrap 32 d) (+ s isa.avm2:+avm2-str-data+) (hle-str-len s))))
              (declare (type u32 c))
              (when (/= c 0)
                (setq *tree-sym-dict* d)
                (return-from tree-symbol-char c)))))))
    (setq rec (cls-word rec isa.avm2:+avm2-cls-sup+))))

(defun tree-symbol-slot (cpu rec)
  "the dictionary slot of the character of the class REC (TREE-SYMBOL-CHAR), or #xFFFFFFFF"
  (declare (type isa.avm2:avm2 cpu) (type u32 rec))
  (let ((cid (tree-symbol-char cpu rec)) (old *mv-cur-dict*) (s #xFFFFFFFF))
    (declare (type u32 cid old s))
    (when (/= cid 0)
      (setq *mv-cur-dict* *tree-sym-dict* s (dict-find (wrap 16 cid)) *mv-cur-dict* old))
    s))

(defun tree-binary (cpu o)
  "give the ByteArray O the bytes of the DefineBinaryData tag that its class names [SWF19]"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((s (tree-symbol-slot cpu (avm2-obj-cls o))))
    (declare (type u32 s))
    (when (and (/= s #xFFFFFFFF) (= (aref *ch-type* s) swf-tag-define-binary) (> (aref *ch-len* s) 6))
      (let* ((n (- (aref *ch-len* s) 6)) (from (+ (aref *ch-ea* s) 6)) (to (hle-ba-ensure cpu o n)))
        (declare (type u32 n from to))
        (when (= to 0) (stop +rt-no-heap+ n) (return-from tree-binary nil))
        (dotimes (i n) (mem-write 8 (+ to i) (mem-read 8 (+ from i))))
        (hle-obj-set-int cpu o (lit "length") n))))
  nil)

(defun tree-give-char (cpu o cid)
  "give O the timeline or the picture of the character CID of the current dictionary"
  (declare (type isa.avm2:avm2 cpu) (type u32 o cid))
  (let ((s (dict-find (wrap 16 cid))))
    (declare (type u32 s))
    (when (= s #xFFFFFFFF) (return-from tree-give-char nil))
    (if (= (aref *ch-type* s) swf-tag-define-sprite)
        (let* ((ea (aref *ch-ea* s)) (end (+ ea (aref *ch-len* s))) (total (le16 (+ ea 2)))
               (m (mv-alloc +mv-none+ 0 (wrap 16 cid) (+ ea 4) end total)))
          (declare (type u32 ea end) (type u16 total m))
          (when (and (= m +mv-none+) (= (tree-loose-slot) 1))
            (setq m (mv-alloc +mv-none+ 0 (wrap 16 cid) (+ ea 4) end total)))
          (when (/= m +mv-none+)
            (setf (aref *mv-obj* m) o
                  (aref *mv-dict* m) (wrap 8 *mv-cur-dict*)
                  (aref *hle-fs-last-clip* m) 0)
            (hle-obj-set-int cpu o (lit "mid") (+ m 1))
            (movie-step m 0)
            (hle-avm2-bind-tree cpu m o 0)))
        (when (/= (tree-char-class cpu (aref *ch-type* s)) 0)
          (hle-obj-set-int cpu o (lit "chr") (+ cid (* *mv-cur-dict* +chr-dict+)))
          (when (= (aref *ch-type* s) swf-tag-define-edit-text) (tree-edit-init cpu o s)))))
  nil)

(defun hle-avm2-symbol-attach (cpu o)
  "give O, which a script makes, the timeline or the character of its symbol"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (when (and (/= o 0) (/= *rt-sym-n* 0) (= (tree-obj-p o *hle-bytearray-class*) 1))
    (tree-binary cpu o)
    (return-from hle-avm2-symbol-attach nil))
  (when (and (/= o 0) (= (tree-obj-p o (api-class "DisplayObject")) 1)) (tree-default-name cpu o))
  (when (or (= o 0) (= *rt-sym-n* 0) (= (tree-obj-p o (api-class "DisplayObject")) 0)
            (/= (avm2-mov-of-obj o) #xFFFF) (/= (hle-obj-get-int o (lit "chr")) 0))
    (return-from hle-avm2-symbol-attach nil))
  (let ((cid (tree-symbol-char cpu (avm2-obj-cls o))) (old *mv-cur-dict*))
    (declare (type u32 cid old))
    (when (= cid 0) (return-from hle-avm2-symbol-attach nil))
    (setq *mv-cur-dict* *tree-sym-dict*)
    (tree-give-char cpu o cid)
    (setq *mv-cur-dict* old))
  nil)

(defun tree-char-object (cpu cid)
  "a new object, in no timeline, of the character CID of the current dictionary, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 cid))
  (let ((s (dict-find (wrap 16 cid))) (rec 0) (own 0))
    (declare (type u32 s rec own))
    (when (= s #xFFFFFFFF) (return-from tree-char-object 0))
    (setq rec (rt-sym-class-rec cpu *mv-cur-dict* (wrap 16 cid))
          own (if (= (aref *ch-type* s) swf-tag-define-sprite)
                  (api-class "MovieClip")
                  (tree-char-class cpu (aref *ch-type* s))))
    (when (= (bitmap-tag-p (aref *ch-type* s)) 1) (return-from tree-char-object (symbits-place cpu rec s)))
    (when (= own 0) (return-from tree-char-object 0))
    (when (= rec 0) (setq rec own))
    (let ((o (avm2-make-instance cpu rec)))
      (declare (type u32 o))
      (when (/= o 0)
        (tree-default-name cpu o)
        (tree-give-char cpu o cid)
        (hle-avm2-clip-queue rec o))
      o)))

(defun hle-avm2-loose-step ()
  "one frame of each timeline that a script made"
  (let ((m 1))
    (declare (type u32 m))
    (loop while (< m +mv-max+) do
      (when (and (= (aref *mv-used* m) 1) (= (aref *mv-parent* m) +mv-none+) (/= (aref *mv-obj* m) 0))
        (movie-step (wrap 16 m) 0)
        ;; the new frame can place characters that have no object yet
        (when (= (aref *mv-used* m) 1) (hle-avm2-bind-tree *rt-avm2* (wrap 16 m) (aref *mv-obj* m) 0)))
      (setq m (+ m 1))))
  nil)

;;; ---- a script changes the children ----------------------------------------------------------

(defun tree-set-place (cpu o a b c d tx ty)
  "give O the matrix, 16.16 with its translation in twips, as its own properties"
  (declare (type isa.avm2:avm2 cpu) (type u32 o) (type s32 a b c d tx ty))
  (let ((af (int-to-f :f64 :rne a)) (bf (int-to-f :f64 :rne b)) (cf (int-to-f :f64 :rne c))
        (df (int-to-f :f64 :rne d)) (k (fconst :f64 65536.0)))
    (declare (type u64 af bf cf df k))
    (hle-mtx-setf cpu o *hle-x-str* (fdiv :f64 :rne (int-to-f :f64 :rne tx) (fconst :f64 20.0)))
    (hle-mtx-setf cpu o *hle-y-str* (fdiv :f64 :rne (int-to-f :f64 :rne ty) (fconst :f64 20.0)))
    (hle-mtx-setf cpu o *hle-scalex-str*
                  (fdiv :f64 :rne (fsqrt :f64 :rne (fadd :f64 :rne (fmul :f64 :rne af af) (fmul :f64 :rne bf bf))) k))
    (hle-mtx-setf cpu o *hle-scaley-str*
                  (fdiv :f64 :rne (fsqrt :f64 :rne (fadd :f64 :rne (fmul :f64 :rne cf cf) (fmul :f64 :rne df df))) k))
    (hle-mtx-setf cpu o *hle-rot-str*
                  (fmul :f64 :rne (hle-f64-atan2 bf af)
                        (fdiv :f64 :rne (fconst :f64 180.0) (fconst :f64 3.141592653589793))))
    (hle-mtx-setf cpu o (lit "own skew") (xform-skew af bf cf df)))
  nil)

(defun tree-keep-place (cpu o e)
  "give O the transform of its entry E as its own properties"
  (declare (type isa.avm2:avm2 cpu) (type u32 o e))
  (macrolet ((m (i) `(sext 32 (aref *dl* (+ e +dl-mat+ ,i)))))
    (tree-set-place cpu o (m 0) (m 1) (m 2) (m 3) (m 4) (m 5)))
  (hle-mtx-setf cpu o *hle-alpha-str*
                (fdiv :f64 :rne (int-to-f :f64 :rne (sext 32 (aref *dl* (+ e +dl-cx+ 3)))) (fconst :f64 256.0)))
  (isa.avm2:avm2-obj-set cpu o *hle-visible-str* isa.avm2:+t-bool+
                         (if (= (aref *dl* (+ e +dl-visible+)) 0) 0 1))
  nil)

(defun tree-detach (cpu o)
  "a script takes O: the timeline that placed it forgets it, and O keeps its place and its frames"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((e (hle-avm2-dl-entry o)) (m (avm2-mov-of-obj o)) (par 0) (depth 0))
    (declare (type u32 e par depth) (type u16 m))
    (when (/= e #xFFFFFFFF)
      (setq par (- (hle-obj-get-int o (lit "tl movie")) 1) depth (aref *dl* (+ e +dl-depth+)))
      (tree-keep-place cpu o e)
      (xform-set-color cpu o (xform-color cpu o))
      (hle-obj-set-int cpu o (lit "tl movie") 0)
      (setf (aref *dl* (+ e +dl-obj+)) 0
            (aref *dl* (+ e +dl-child+)) +mv-none+)
      (when (and (/= m #xFFFF) (/= m 0)) (setf (aref *mv-parent* m) +mv-none+))
      (mv-remove-depth (wrap 16 par) (wrap 16 depth))))
  nil)

(defun tree-on-stage-p (o)
  "1 if O is below the stage"
  (declare (type u32 o))
  (hle-avm2-inside o *hle-stage*))

(defun tree-fire (cpu o target typ phase ev)
  "call the listeners of O for the event EV of type TYP on TARGET, now -> 1, or 0 after a throw"
  (declare (type isa.avm2:avm2 cpu) (type u32 o target typ phase ev))
  (do-listeners (fn cap o typ)
    (when (= cap 0)
      (when (= ev 0) (setq ev (hle-avm2-make-event cpu typ target)))
      (hle-avm2-event-set-current cpu ev o phase)
      (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 o))
      (avm2-push-rt cpu isa.avm2:+t-obj+ (wrap 64 ev))
      (when (= (vm2-sync cpu 0 isa.avm2:+t-fn+ fn 1) 0) (return-from tree-fire 0))))
  1)

(defun tree-fire-stage (cpu o typ level)
  "the event TYP of the stage, addedToStage or removedFromStage, on O and each object below it"
  (declare (type isa.avm2:avm2 cpu) (type u32 o typ level))
  (when (or (= o 0) (> level 32)) (return-from tree-fire-stage nil))
  (when (= (tree-fire cpu o o typ 2 0) 0) (return-from tree-fire-stage nil))
  (let ((kid (hle-obj-ref o *hle-first-str*)))
    (declare (type u32 kid))
    (loop while (and (/= kid 0) (= *vm2-err* 0)) do
      (let ((next (hle-obj-ref kid *hle-next-str*)))
        (declare (type u32 next))
        (tree-fire-stage cpu kid typ (+ level 1))
        (setq kid next))))
  nil)

(defun tree-fire-up (cpu o typ)
  "the bubbling event TYP, added or removed, on O and each object above it"
  (declare (type isa.avm2:avm2 cpu) (type u32 o typ))
  (let ((cur o) (n 0))
    (declare (type u32 cur n))
    (loop while (and (/= cur 0) (< n 64) (= *vm2-err* 0)) do
      (tree-fire cpu cur o typ (if (= cur o) 2 3) 0)
      (setq cur (hle-obj-ref cur *hle-parent-str*) n (+ n 1))))
  nil)

(declaim (type u32 *tree-new*))
(defparameter *tree-new* 0)             ; the timeline object whose constructor runs, or 0

(defun tree-made (cpu o)
  "the constructor of the timeline object O has run: O is on the display list from now on [RUFFLE]"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (when (= *listen-any* 1)
    (tree-fire-up cpu o (lit "added"))
    (when (and (= *vm2-err* 0) (= (tree-on-stage-p o) 1)) (tree-fire cpu o o (lit "addedToStage") 2 0)))
  nil)

(defun tree-new-made (cpu)
  "do TREE-MADE for the object whose constructor was the last script"
  (declare (type isa.avm2:avm2 cpu))
  (let ((o *tree-new*))
    (declare (type u32 o))
    (setq *tree-new* 0)
    (when (/= o 0)
      (tree-made cpu o)
      (when (= *vm2-err* 1) (vm2-report-uncaught cpu))))
  nil)

(defun hle-avm2-tree-remove (cpu p o)
  "removeChild: O leaves P"
  (declare (type isa.avm2:avm2 cpu) (type u32 p o))
  (when (= *listen-any* 1)
    (tree-fire-up cpu o (lit "removed"))
    (when (= (tree-on-stage-p o) 1) (tree-fire-stage cpu o (lit "removedFromStage") 0)))
  (tree-detach cpu o)
  (hle-avm2-child-remove cpu p o)
  (hle-obj-set-int cpu o (lit "left") 1)
  (hle-avm2-focus-cleanup cpu)
  nil)

(defun hle-avm2-tree-add (cpu p o at)
  "addChildAt: O becomes the child AT of P"
  (declare (type isa.avm2:avm2 cpu) (type u32 p o at))
  (let ((old (hle-obj-ref o *hle-parent-str*)))
    (declare (type u32 old))
    (cond
      ((= old p)                        ; a child of P only moves
       (tree-detach cpu o)
       (hle-avm2-child-insert cpu p o at))
      (t (when (/= old 0) (hle-avm2-tree-remove cpu old o))
         (hle-obj-set-int cpu o (lit "left") 0)
         (hle-avm2-child-insert cpu p o at)
         (when (= *listen-any* 1)
           (tree-fire-up cpu o (lit "added"))
           (when (= (tree-on-stage-p o) 1) (tree-fire-stage cpu o (lit "addedToStage") 0))))))
  nil)

(defun tree-index-of (p o)
  "the index of O among the children of P, or #xFFFFFFFF"
  (declare (type u32 p o))
  (let ((kid (hle-obj-ref p *hle-first-str*)) (k 0))
    (declare (type u32 kid k))
    (loop
      (when (= kid 0) (return #xFFFFFFFF))
      (when (= kid o) (return k))
      (setq kid (hle-obj-ref kid *hle-next-str*) k (+ k 1)))))

(defun hle-avm2-tree-call (cpu tag val a nargs retp)
  "the method named by the atom A of the container (TAG, VAL), one that changes or looks for
   children -> 1, or 0 for another name"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a nargs retp))
  (when (or (/= tag isa.avm2:+t-obj+) (= val 0) (= a 0))
    (return-from hle-avm2-tree-call 0))
  (let ((c0 (mem-read 8 (+ a isa.avm2:+avm2-str-data+))))
    (declare (type u8 c0))
    (when (and (/= c0 97) (/= c0 114) (/= c0 103) (/= c0 115) (/= c0 99)) ; a, r, g, s, c
      (return-from hle-avm2-tree-call 0)))
  (let* ((p (wrap 32 val)) (base (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1)))
         (o (if (and (> nargs 0) (= (tag-at (+ base 1)) isa.avm2:+t-obj+)) (wrap 32 (val-at (+ base 1))) 0))
         (n 0) (i 0) (rt isa.avm2:+t-undef+) (rv 0)
         (add (b2i (or (= a (lit "addChild")) (= a (lit "addChildAt")))))
         (named (b2i (or (= a (lit "removeChild")) (= a (lit "getChildIndex")) (= a (lit "setChildIndex"))
                         (= a (lit "swapChildren"))))))
    (declare (type u32 p o n i add named) (type u16 base) (type u8 rt) (type u64 rv))
    (when (or (and (= add 0) (= named 0) (/= a (lit "removeChildAt")) (/= a (lit "getChildAt"))
                   (/= a (lit "contains")) (/= a (lit "removeChildren")) (/= a (lit "swapChildrenAt")))
              (= (tree-obj-p p (api-class "DisplayObjectContainer")) 0))
      (return-from hle-avm2-tree-call 0))
    (setq n (hle-obj-uint p *hle-count-str*))
    (when (and (or (= add 1) (= named 1)) (= o 0))
      (setf (isa.avm2:avm2-sp cpu) base)
      (return-from hle-avm2-tree-call (throw-type 2007 "Parameter child must be non-null.")))
    (when (= named 1)
      (setq i (tree-index-of p o))
      (when (= i #xFFFFFFFF)
        (setf (isa.avm2:avm2-sp cpu) base)
        (return-from hle-avm2-tree-call
          (vm2-throw cpu (lit "ArgumentError") 2025
                     (lit "The supplied DisplayObject must be a child of the caller.")))))
    (when (and (= add 1) (or (= o p) (= (hle-avm2-inside p o) 1)))
      (setf (isa.avm2:avm2-sp cpu) base)
      (return-from hle-avm2-tree-call
        (if (= o p)
            (vm2-throw cpu (lit "ArgumentError") 2024
                       (lit "An object cannot be added as a child of itself."))
            (vm2-throw cpu (lit "ArgumentError") 2150
                       (lit "An object cannot be added as a child to one of it's children (or children's children, etc.).")))))
    ;; the methods that take an index
    (let ((k (cond ((or (= a (lit "addChildAt")) (= a (lit "setChildIndex"))) 2)
                   ((or (= a (lit "getChildAt")) (= a (lit "removeChildAt"))) 1)
                   (t 0))))
      (declare (type u32 k))
      (when (and (> k 0) (>= nargs k))
        (let ((at (hle-as-i32 (tag-at (+ base k)) (val-at (+ base k)))))
          (declare (type s32 at))
          (when (or (< at 0) (> at (sext 32 (if (= a (lit "addChildAt")) n (- n 1)))) (and (= n 0) (= add 0)))
            (setf (isa.avm2:avm2-sp cpu) base)
            (return-from hle-avm2-tree-call (throw-range 2006 "The supplied index is out of bounds.")))
          (setq i (wrap 32 at)))))
    (cond
      ((= add 1)
       (hle-avm2-tree-add cpu p o (if (= a (lit "addChild")) #x7FFFFFFF i))
       (setq rt isa.avm2:+t-obj+ rv (wrap 64 o)))
      ((or (= a (lit "removeChild")) (= a (lit "removeChildAt")))
       (when (= named 0) (setq o (hle-avm2-child-at p i)))
       (hle-avm2-tree-remove cpu p o)
       (setq rt isa.avm2:+t-obj+ rv (wrap 64 o)))
      ((= a (lit "removeChildren"))
       (let ((from (if (> nargs 0) (hle-as-u32 (tag-at (+ base 1)) (val-at (+ base 1))) 0))
             (to (if (> nargs 1) (hle-as-u32 (tag-at (+ base 2)) (val-at (+ base 2))) #x7FFFFFFF)))
         (declare (type u32 from to))
         (loop while (and (<= from to) (= *vm2-err* 0)) do
           (let ((kid (hle-avm2-child-at p from)))
             (declare (type u32 kid))
             (when (= kid 0) (return))
             (hle-avm2-tree-remove cpu p kid)
             (when (= to 0) (return))
             (setq to (- to 1))))))
      ((= a (lit "getChildAt")) (setq rt isa.avm2:+t-obj+ rv (wrap 64 (hle-avm2-child-at p i))))
      ((= a (lit "getChildIndex")) (setq rt isa.avm2:+t-int+ rv (wrap 64 i)))
      ((= a (lit "setChildIndex")) (hle-avm2-tree-add cpu p o i))
      ((= a (lit "contains"))
       (setq rt isa.avm2:+t-bool+ rv (if (and (/= o 0) (or (= o p) (= (hle-avm2-inside o p) 1))) 1 0)))
      (t                                ; swapChildren, swapChildrenAt
       (let ((o2 (if (> nargs 1) (wrap 32 (val-at (+ base 2))) 0)) (j 0))
         (declare (type u32 o2 j))
         (if (= named 1)
             (setq j (tree-index-of p o2))
             (setq i (hle-as-u32 (tag-at (+ base 1)) (val-at (+ base 1)))
                   j (hle-as-u32 (tag-at (+ base 2)) (val-at (+ base 2)))
                   o (hle-avm2-child-at p i)
                   o2 (hle-avm2-child-at p j)))
         (when (and (/= i j) (/= o 0) (/= o2 0) (< j n))
           (when (> i j)
             (let ((ti i) (to o)) (declare (type u32 ti to)) (setq i j j ti o o2 o2 to)))
           ;; the upper child goes first, so the lower index still holds
           (hle-avm2-tree-add cpu p o2 i)
           (hle-avm2-tree-add cpu p o j)))))
    (when (= *vm2-err* 1) (return-from hle-avm2-tree-call 1))
    (setf (isa.avm2:avm2-sp cpu) base)
    (when (/= retp 0) (avm2-push-rt cpu rt rv))
    1))

;;; ---- the transform of one object ------------------------------------------------------------

(defun hle-avm2-local-mat (o)
  "the 16.16 matrix of O in its parent, with its translation in pixels, in *LOC-A*..*LOC-TY*"
  (declare (type u32 o))
  (let ((e (hle-avm2-dl-entry o)))
    (declare (type u32 e))
    (if (/= e #xFFFFFFFF)
        (setq *loc-a* (sext 32 (aref *dl* (+ e +dl-mat+ 0)))
              *loc-b* (sext 32 (aref *dl* (+ e +dl-mat+ 1)))
              *loc-c* (sext 32 (aref *dl* (+ e +dl-mat+ 2)))
              *loc-d* (sext 32 (aref *dl* (+ e +dl-mat+ 3)))
              *loc-tx* (hle-m32 (floor (* (sext 32 (aref *dl* (+ e +dl-mat+ 4))) 65536) 20))
              *loc-ty* (hle-m32 (floor (* (sext 32 (aref *dl* (+ e +dl-mat+ 5))) 65536) 20)))
        (let* ((one (fconst :f64 1.0))
               (sx (hle-f64-or (hle-avm2-obj-prop-f64 o *hle-scalex-str* one) one))
               (sy (hle-f64-or (hle-avm2-obj-prop-f64 o *hle-scaley-str* one) one))
               (rad (fdiv :f64 :rne (fmul :f64 :rne (hle-f64-or (hle-avm2-obj-prop-f64 o *hle-rot-str* 0) 0)
                                          (fconst :f64 3.141592653589793))
                          (fconst :f64 180.0)))
               (rady (fadd :f64 :rne rad (hle-avm2-obj-prop-f64 o (let ((cpu *rt-avm2*)) (lit "own skew")) 0)))
               (co (fcos :f64 rad)) (si (fsin :f64 rad)) (coy (fcos :f64 rady)) (siy (fsin :f64 rady)))
          (declare (type u64 one sx sy rad rady co si coy siy))
          (setq *loc-a* (hle-fix16 (fmul :f64 :rne sx co))
                *loc-b* (hle-fix16 (fmul :f64 :rne sx si))
                *loc-c* (hle-fix16 (fneg :f64 (fmul :f64 :rne sy siy)))
                *loc-d* (hle-fix16 (fmul :f64 :rne sy coy))
                *loc-tx* (hle-fix16 (hle-f64-or (hle-avm2-obj-prop-f64 o *hle-x-str* 0) 0))
                *loc-ty* (hle-fix16 (hle-f64-or (hle-avm2-obj-prop-f64 o *hle-y-str* 0) 0))))))
  nil)

(defun tree-char-matrix (a b c d tx ty)
  "make the 16.16 matrix, whose translation is in pixels, the current one of the character code"
  (declare (type s32 a b c d tx ty))
  (setf (aref *mx-stack* 0) (wrap 32 a) (aref *mx-stack* 1) (wrap 32 b)
        (aref *mx-stack* 2) (wrap 32 c) (aref *mx-stack* 3) (wrap 32 d)
        (aref *mx-stack* 4) (wrap 32 (floor (+ (* tx 20) 32768) 65536))
        (aref *mx-stack* 5) (wrap 32 (floor (+ (* ty 20) 32768) 65536)))
  (setq *mx-base* 0)
  nil)

(declaim (type u32 *tree-point* *tree-area*))
(defparameter *tree-point* 0)           ; the byte of TREE-CHAR-POINT's mask
(defparameter *tree-area* 0)            ; 1 while a button draws its area for the mouse

(defun tree-char-point (o a b c d tx ty px py)
  "1 if the character of O covers the stage point (PX, PY): a mask of one pixel with the point at its centre"
  (declare (type u32 o) (type s32 a b c d tx ty px py))
  (when (= *tree-point* 0) (setq *tree-point* (rt-alloc 16)))
  (when (= *tree-point* 0) (return-from tree-char-point 0))
  (let ((w *fb-w*) (h *fb-h*) (ok *fb-ok*) (mode *clip-mode*) (ea *clip-mask-ea*) (cur *clip-cur*))
    (declare (type u32 w h ok mode ea cur))
    (mem-write 8 *tree-point* 0)
    (setq *fb-w* 1 *fb-h* 1 *fb-ok* 1 *clip-mode* 1 *clip-mask-ea* *tree-point* *clip-cur* 0 *tree-area* 1)
    (hle-avm2-draw-char o 0 a b c d (hle-m32 (+ (- tx px) 32768)) (hle-m32 (+ (- ty py) 32768)))
    (setq *fb-w* w *fb-h* h *fb-ok* ok *clip-mode* mode *clip-mask-ea* ea *clip-cur* cur *tree-area* 0))
  (mem-read 8 *tree-point*))

(defun tree-char-hit (o a b c d tx ty px py shape)
  "1 if the character of O under the matrix, or its bounds for SHAPE 0, has the stage point (PX, PY), 16.16"
  (declare (type u32 o shape) (type s32 a b c d tx ty px py))
  (let ((old *mv-cur-dict*) (s (tree-char-slot o)) (r 0) (button 0))
    (declare (type u32 old s r button))
    (when (/= s #xFFFFFFFF)
      (setq button (b2i (or (= (aref *ch-type* s) swf-tag-define-button) (= (aref *ch-type* s) swf-tag-define-button2))))
      (tree-char-matrix a b c d tx ty)
      (cb-reset)
      (char-bounds (aref *ch-id* s))
      (setq r (b2i (or (and (= button 1) (/= shape 0))
                       (and (= *cb-any* 1) (>= px *cb-minx*) (<= px *cb-maxx*) (>= py *cb-miny*) (<= py *cb-maxy*)))))
      (when (and (= r 1) (/= shape 0)
                 (or (= button 1) (= (tree-char-class *rt-avm2* (aref *ch-type* s)) (api-class "Shape"))))
        (setq r (tree-char-point o a b c d tx ty px py))))
    (setq *mv-cur-dict* old)
    r))

(defun tree-bounds-1 (o level ma mb mc md mtx mty)
  "take the bounds of O and the objects below it, under the matrix of its parent, into *CB-...*"
  (declare (type u32 o level) (type s32 ma mb mc md mtx mty))
  (when (or (= o 0) (> level 32)) (return-from tree-bounds-1 nil))
  (hle-avm2-mat-of o ma mb mc md mtx mty)
  (let ((a *hle-hit-a*) (b *hle-hit-b*) (c *hle-hit-c*) (d *hle-hit-d*) (tx *hle-hit-tx*) (ty *hle-hit-ty*)
        (old *mv-cur-dict*) (s (tree-char-slot o)) (kid (hle-obj-ref o *hle-first-str*)))
    (declare (type s32 a b c d tx ty) (type u32 old s kid))
    (if (/= s #xFFFFFFFF)
        (progn (tree-char-matrix a b c d tx ty)
               (char-bounds (aref *ch-id* s)))
        (when (= (hle-avm2-own-bounds o) 1)
          (dotimes (i 4)
            (let ((x (ash (if (= (logand i 1) 0) *hle-bnd-x0* *hle-bnd-x1*) 16))
                  (y (ash (if (< i 2) *hle-bnd-y0* *hle-bnd-y1*) 16)))
              (declare (type s64 x y))
              (cb-add (hle-m32 (hle-avm2-wx a c tx x y)) (hle-m32 (hle-avm2-wy b d ty x y)))))))
    (setq *mv-cur-dict* old)
    (loop while (/= kid 0) do
      (tree-bounds-1 kid (+ level 1) a b c d tx ty)
      (setq kid (hle-obj-ref kid *hle-next-str*)))
    (setq kid (tree-button-face o))
    (when (/= kid 0) (tree-bounds-1 kid (+ level 1) a b c d tx ty)))
  nil)

(defun hle-avm2-tree-extent (o high)
  "the height, for HIGH 1, or the width of O in its parent, f64 pixels in steps of a twip"
  (declare (type u32 o high))
  (cb-reset)
  (tree-bounds-1 o 0 65536 0 0 65536 0 0)
  (if (= *cb-any* 0)
      0
      (fdiv :f64 :rne
            (int-to-f :f64 :rne (floor (+ (* (if (= high 1) (- *cb-maxy* *cb-miny*) (- *cb-maxx* *cb-minx*)) 20)
                                          32768)
                                       65536))
            (fconst :f64 20.0))))

(defun hle-avm2-tree-resize (cpu o high v)
  "width or height := V: the scale of O changes"
  (declare (type isa.avm2:avm2 cpu) (type u32 o high) (type u64 v))
  (hle-avm2-local-mat o)
  (let* ((af (int-to-f :f64 :rne (if (= high 1) *loc-c* *loc-a*)))
         (bf (int-to-f :f64 :rne (if (= high 1) *loc-d* *loc-b*)))
         (now (fdiv :f64 :rne (fsqrt :f64 :rne (fadd :f64 :rne (fmul :f64 :rne af af) (fmul :f64 :rne bf bf)))
                    (fconst :f64 65536.0)))
         (w (hle-avm2-tree-extent o high)))
    (declare (type u64 af bf now w))
    (when (and (/= w 0) (not (fnan-p :f64 v)) (not (finf-p :f64 v)))
      (hle-mtx-setf cpu o (if (= high 1) *hle-scaley-str* *hle-scalex-str*)
                    (fdiv :f64 :rne (fmul :f64 :rne now v) w))))
  nil)

;;; ---- the picture ----------------------------------------------------------------------------

(defun tree-cx (o depth)
  "compose the colour transform of O under its parent's -> the place of the result"
  (declare (type u32 o depth))
  (let ((e (hle-avm2-dl-entry o)) (at (+ +mv-cx-base+ (* (+ depth 1) 8))))
    (declare (type u32 e at))
    (when (= *clip-mode* 1) (return-from tree-cx at)) ; a mask has no colour
    (when (= depth 0)
      (dotimes (i 8) (setf (aref *dl* (+ +mv-cx-base+ i)) (if (< i 4) 256 0))))
    (when (= e #xFFFFFFFF)
      ;; the entry of an object that no timeline placed: its alpha and what its Transform has
      (setq e (- (+ +mv-cx-base+ (* (- +mv-cx-levels+ 1) 8)) +dl-cx+))
      (let* ((cpu *rt-avm2*) (own (hle-obj-ref o (lit "own color"))))
        (declare (type isa.avm2:avm2 cpu) (type u32 own))
        (dotimes (i 8)
          (setf (aref *dl* (+ e +dl-cx+ i)) (if (/= own 0) (xform-color-word own i) (if (< i 4) 256 0)))))
      (setf (aref *dl* (+ e +dl-cx+ 3))
            (wrap 32 (fcvt-to-int :f64 :rtz (fmul :f64 :rne (hle-f64-or (hle-avm2-obj-prop-f64 o *hle-alpha-str* (fconst :f64 1.0))
                                                                        (fconst :f64 1.0))
                                                  (fconst :f64 256.0))
                                  0 256))))
    (movie-cx-compose (wrap 16 (+ depth 1)) e +mv-none+)
    at))

(defun hle-avm2-draw-char (o depth a b c d tx ty)
  "draw the character of O under the matrix"
  (declare (type u32 o depth) (type s32 a b c d tx ty))
  (let ((old *mv-cur-dict*) (base *mx-base*) (kid *tree-kid*) (s (tree-char-slot o)) (cpu *rt-avm2*))
    (declare (type u32 old base kid s) (type isa.avm2:avm2 cpu))
    (when (/= s #xFFFFFFFF)
      (tree-char-matrix a b c d tx ty)
      (setq *tree-kid* o)
      (when (= *clip-mode* 1)
        (dotimes (i 8) (setf (aref *dl* (+ +mv-cx-base+ (* (- +mv-cx-levels+ 2) 8) i)) (if (< i 4) 256 0))))
      (movie-draw-char (aref *ch-id* s) 0
                       (+ +mv-cx-base+ (* (if (= *clip-mode* 1) (- +mv-cx-levels+ 2) (+ depth 1)) 8))
                       (if (= *tree-area* 1) 3 (wrap 8 (tree-button-state o)))))
    (setq *mv-cur-dict* old *mx-base* base *tree-kid* kid))
  nil)

(defun hle-avm2-draw-kids (o depth a b c d tx ty al)
  "draw the children of O in order; a timeline child with a clip depth masks the timeline
   children up to that depth"
  (declare (type u32 o depth al) (type s32 a b c d tx ty))
  (let ((kid (hle-obj-ref o *hle-first-str*)) (bottom *clip-n*) (outer *clip-cur*))
    (declare (type u32 kid bottom outer))
    (loop while (/= kid 0) do
      (let* ((e (hle-avm2-dl-entry kid))
             (at (if (= e #xFFFFFFFF) 0 (aref *dl* (+ e +dl-depth+))))
             (clip (if (= e #xFFFFFFFF) 0 (aref *dl* (+ e +dl-clip+)))))
        (declare (type u32 e at clip))
        (loop while (and (> *clip-n* bottom) (> at (aref *clip-end* (- *clip-n* 1)))) do
          (setq *clip-n* (- *clip-n* 1))
          (when (= *v2d-mode* 1) (v2d-mask-cmd 4)))
        (setq *clip-cur* (if (and (> *clip-n* bottom) (/= e #xFFFFFFFF)) (aref *clip-mask* (- *clip-n* 1)) outer))
        (cond
          ((= (hle-avm2-kid-is-mask-p o kid) 1) nil)
          ((and (> clip at) (< *clip-n* +clip-max+))
           (let ((ea (aref *clip-mask* *clip-n*)) (n (wrap 32 (* *fb-w* *fb-h*))) (mode *clip-mode*)
                 (into *clip-mask-ea*) (under *clip-cur*))
             (declare (type u32 ea n mode into under))
             (when (= *v2d-mode* 1) (v2d-mask-cmd 1))
             (when (and (/= *v2d-mode* 1) (= ea 0))
               (setq ea (rt-alloc n))
               (setf (aref *clip-mask* *clip-n*) ea))
             (when (or (= *v2d-mode* 1) (/= ea 0))
               (when (/= *v2d-mode* 1)
                 (dotimes (j n) (mem-write 8 (+ ea j) 0)))
               (setf (aref *clip-end* *clip-n*) (wrap 16 clip))
               (setq *clip-mode* 1 *clip-mask-ea* ea *clip-cur* 0 *clip-n* (+ *clip-n* 1))
               (hle-draw-object kid (+ depth 1) a b c d tx ty 255)
               (setq *clip-mode* mode *clip-mask-ea* into *clip-cur* under)
               (when (= *v2d-mode* 1) (v2d-mask-cmd 3))
               (when (and (/= *v2d-mode* 1) (/= under 0)) (clip-and ea under)))))
          (t (hle-draw-object kid (+ depth 1) a b c d tx ty al))))
      (setq kid (hle-obj-ref kid *hle-next-str*)))
    (when (= *v2d-mode* 1)
      (loop while (> *clip-n* bottom) do
        (setq *clip-n* (- *clip-n* 1))
        (v2d-mask-cmd 4)))
    (setq *clip-n* bottom *clip-cur* outer))
  (let ((face (tree-button-face o)))
    (declare (type u32 face))
    (when (/= face 0) (hle-draw-object face (+ depth 1) a b c d tx ty al)))
  nil)

(defun hle-sig-mix (h v)
  "fold 64-bit value V into FNV-1a hash H"
  (declare (type u64 h v))
  (wrap 64 (* (logxor h v) 1099511628211)))

(defun hle-avm2-node-sig (o depth h)
  "fold the visual state of AVM2 display object O and its subtree into H; 0 means redraw"
  (declare (type u32 o depth) (type u64 h))
  (when (or (= o 0) (= h 0) (> depth 32) (>= *hle-render-nodes* 8192))
    (return-from hle-avm2-node-sig 0))
  (setq *hle-render-nodes* (+ *hle-render-nodes* 1))
  (let ((e (hle-avm2-dl-entry o))
        (vis (hle-avm2-obj-prop-bool o *hle-visible-str* 1)))
    (declare (type u32 e vis))
    (setq h (hle-sig-mix h (wrap 64 o)))
    (setq h (hle-sig-mix h (wrap 64 vis)))
    (when (= vis 0) (return-from hle-avm2-node-sig h))
    (setq h (hle-sig-mix h (hle-avm2-obj-prop-f64 o *hle-alpha-str* (fconst :f64 1.0))))
    (setq h (hle-sig-mix h (hle-avm2-obj-prop-f64 o *hle-x-str* 0)))
    (setq h (hle-sig-mix h (hle-avm2-obj-prop-f64 o *hle-y-str* 0)))
    (setq h (hle-sig-mix h (hle-avm2-obj-prop-f64 o *hle-scalex-str* (fconst :f64 1.0))))
    (setq h (hle-sig-mix h (hle-avm2-obj-prop-f64 o *hle-scaley-str* (fconst :f64 1.0))))
    (setq h (hle-sig-mix h (hle-avm2-obj-prop-f64 o *hle-rot-str* 0)))
    (setq h (hle-sig-mix h (wrap 64 (tree-char-slot o))))
    (let ((sr (hle-obj-ref o *hle-scrollrect-str*)))
      (declare (type u32 sr))
      (setq h (hle-sig-mix h (wrap 64 sr)))
      (when (and (/= sr 0) (/= *hle-rect-class* 0)
                 (= (hle-avm2-obj-cls sr) *hle-rect-class*))
        (setq h (hle-sig-mix h (hle-mtx-getf sr *hle-x-str* 0)))
        (setq h (hle-sig-mix h (hle-mtx-getf sr *hle-y-str* 0)))
        (setq h (hle-sig-mix h (hle-mtx-getf sr *hle-bw-str* 0)))
        (setq h (hle-sig-mix h (hle-mtx-getf sr *hle-bh-str* 0)))))
    (setq h (hle-sig-mix h (wrap 64 (hle-obj-ref o *hle-filters-str*))))
    (setq h (hle-sig-mix h (wrap 64 (hle-obj-ref o *hle-mask-str*))))
    (let ((cpu *rt-avm2*))
      (declare (type isa.avm2:avm2 cpu))
      (setq h (hle-sig-mix h (wrap 64 (hle-obj-ref o (lit "own color")))))
      (setq h (hle-sig-mix h (wrap 64 (hle-obj-ref o (lit "text"))))))
    (when (and (/= *hle-bitmap-class* 0)
               (= (hle-avm2-obj-cls o) *hle-bitmap-class*))
      (return-from hle-avm2-node-sig 0))
    (when (/= *hle-filters-str* 0)
      (let ((fl (hle-obj-ref o *hle-filters-str*)))
        (declare (type u32 fl))
        (when (/= fl 0)
          (return-from hle-avm2-node-sig 0))))
    (when (/= e #xFFFFFFFF)
      (setq h (hle-sig-mix h (wrap 64 e)))
      (setq h (hle-sig-mix h (wrap 64 (aref *dl* (+ e +dl-char+)))))
      (setq h (hle-sig-mix h (wrap 64 (aref *dl* (+ e +dl-depth+)))))
      (setq h (hle-sig-mix h (wrap 64 (aref *dl* (+ e +dl-clip+)))))
      (let ((ch (aref *dl* (+ e +dl-child+))))
        (declare (type u32 ch))
        (setq h (hle-sig-mix h (wrap 64 ch)))
        (when (and (/= ch +mv-none+) (< ch +mv-max+))
          (setq h (hle-sig-mix h (wrap 64 (aref *mv-frame* ch))))))
      (dotimes (i 6) (setq h (hle-sig-mix h (wrap 64 (aref *dl* (+ e +dl-mat+ i))))))
      (dotimes (i 8) (setq h (hle-sig-mix h (wrap 64 (aref *dl* (+ e +dl-cx+ i)))))))
    (let ((kid (hle-obj-ref o *hle-first-str*)))
      (declare (type u32 kid))
      (loop while (/= kid 0) do
        (setq h (hle-avm2-node-sig kid (+ depth 1) h))
        (when (= h 0) (return-from hle-avm2-node-sig 0))
        (setq kid (hle-obj-ref kid *hle-next-str*))))
    (let ((face (tree-button-face o)))
      (declare (type u32 face))
      (when (/= face 0)
        (setq h (hle-avm2-node-sig face (+ depth 1) h)))))
  h)

(defun hle-avm2-render-sig ()
  "64-bit visual digest of the current stage tree, or 0 when caching is unsafe"
  (let ((cpu *rt-avm2*) (v 0))
    (declare (type isa.avm2:avm2 cpu) (type u32 v))
    (setq v (hle-obj-ref *hle-stage* (lit "stage3Ds")))
    (when (/= v 0)
      (dotimes (i 4)
        (isa.avm2:avm2-elem-get cpu v i)
        (let* ((s3 (wrap 32 isa.avm2:*avm2-res-val*))
               (c (if (/= s3 0) (s3-rec (hle-obj-get-int s3 (lit "* cx"))) 0)))
          (declare (type u32 s3 c))
          (when (/= c 0)
            (return-from hle-avm2-render-sig 0))))))
  (setq *hle-render-nodes* 0)
  (let ((h 14695981039346656037))
    (declare (type u64 h))
    (setq h (hle-sig-mix h (wrap 64 *fb-ea*)))
    (setq h (hle-sig-mix h (wrap 64 *fb-w*)))
    (setq h (hle-sig-mix h (wrap 64 *fb-h*)))
    (setq h (hle-sig-mix h (wrap 64 *flash-bg*)))
    (setq h (hle-sig-mix h (wrap 64 *hle-stage*)))
    (hle-avm2-node-sig *hle-stage* 0 h)))

(defun hle-avm2-render-vec2d-record ()
  "record the AVM2 display tree via V2D-EDGE/V2D-LAYER -> 1 if complete, 0 for CPU fallback"
  (when (or (= *fb-ok* 0) (= *hle-stage* 0)) (return-from hle-avm2-render-vec2d-record 0))
  (hle-avm2-mask-scan)
  (setq *v2d-mode* 1 *v2d-nedge* 0 *clip-n* 0 *clip-cur* 0 *clip-mode* 0 *mx-base* 0)
  (hle-draw-object *hle-stage* 0 65536 0 0 65536 0 0 255)
  (let ((ok (if (= *v2d-mode* 1) 1 0)))
    (declare (type u32 ok))
    (setq *v2d-mode* 0)
    ok))

(defun hle-avm2-render ()
  "draw the display tree of the stage into the picture -> 1, or 0"
  (when (or (= *fb-ok* 0) (= *hle-stage* 0)) (return-from hle-avm2-render 0))
  (let ((sig (hle-avm2-render-sig)))
    (declare (type u64 sig))
    (when (and (= *hle-render-valid* 1) (/= sig 0) (= sig *hle-render-sig*))
      (return-from hle-avm2-render 1)))
  (hle-avm2-mask-scan)
  (fb-clear (logior #xFF000000 *flash-bg*))
  (hle-ctx3d-show)
  (setq *clip-n* 0 *clip-cur* 0 *clip-mode* 0 *mx-base* 0)
  (hle-draw-object *hle-stage* 0 65536 0 0 65536 0 0 255)
  (let ((sig2 (hle-avm2-render-sig)))
    (declare (type u64 sig2))
    (setq *hle-render-sig* sig2
          *hle-render-valid* (if (/= sig2 0) 1 0)))
  1)
