;;;; sigmatch.lisp - signature matching: the code patterns of hooked functions, found by one built tree.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A hook installed :via :match (src/core/hook.lisp) has no symbol and no
;;;; import: its site is found by the function's code, a :pattern of
;;;; instructions (libultra's functions in an N64 game, linked statically
;;;; and stripped). The ISA writes a pattern in its own terms (src/isa/mips:
;;;; MIPS-SIGPAT, assembly text with `_` for any operand and `%name` for a
;;;; captured one); core takes what it gives, one element for each
;;;; instruction word of WORD-BYTES bytes:
;;;;
;;;;   (VALUE MASK)            the word's bits under MASK are VALUE's
;;;;   (VALUE MASK CAPS)       and CAPS ((NAME SHIFT WIDTH) ...): fields that
;;;;                           must be equal wherever a pattern names NAME
;;;;
;;;; a wildcard word being (0 0). Raw hex (SIGMATCH-HEX: "27BDFF??", a `?`
;;;; for a nibble of any value) is the form for an ISA with no assembler.
;;;;
;;;; At transpile time SIGMATCH-TREE builds one decision tree over all the
;;;; patterns of a set: each node tests the word at an offset from the
;;;; position under the mask every remaining pattern cares about there, and
;;;; branches on its value; the node's test is the one that splits the
;;;; remaining patterns into the most groups, a pattern that does not care
;;;; about those bits going down every branch (and the default). A leaf
;;;; holds the patterns left; each is then checked whole, its captures last.
;;;; The tree, the patterns' words and their captures become constant
;;;; arrays, walked by one small scanner (SIGMATCH-FORMS) at each aligned
;;;; position of a code segment: the work at a position is the tree's depth
;;;; and the leaf's checks, whatever the number of patterns. The same
;;;; scanner with NAIVE 1 checks every pattern at every position (the
;;;; tests compare the two). Not yet: failure links (Aho-Corasick), which
;;;; would skip positions a failed walk already read.

(in-package :core)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun sigmatch-hex (text)
    "the (VALUE MASK) of the hex word TEXT, a ? for a nibble of any value"
    (let ((v 0) (m 0))
      (loop for c across text
            do (setq v (* v 16) m (* m 16))
               (unless (char= c #\?)
                 (setq v (+ v (digit-char-p c 16)) m (+ m 15))))
      (list v m)))

  (defun sigmatch-word (pat k)
    "the (VALUE MASK) of word K of PAT, (0 0) past its end"
    (let ((w (nth k pat))) (if w (list (first w) (second w)) (list 0 0))))

  (defun sigmatch-split (cands pats off)
    "the test at word OFF for the candidate indices CANDS: (values mask groups shared), GROUPS
     ((key . indices) ...) of the candidates keyed by the bits all of them that care give, SHARED those
     that do not give them all (they go down every branch)"
    (let ((m nil))
      (dolist (c cands)
        (let ((mk (second (sigmatch-word (nth c pats) off))))
          (unless (= mk 0) (setq m (if m (logand m mk) mk)))))
      (if (or (null m) (= m 0))
          (values 0 nil cands)
          (let ((groups nil) (shared nil))
            (dolist (c cands)
              (let ((w (sigmatch-word (nth c pats) off)))
                (if (= (logand (second w) m) m)
                    (let* ((key (logand (first w) m)) (g (assoc key groups)))
                      (if g (push c (cdr g)) (push (list key c) groups)))
                    (push c shared))))
            (values m (mapcar (lambda (g) (cons (car g) (reverse (cdr g)))) groups) (reverse shared))))))

  (defun sigmatch-tree (pats cands used)
    "the tree for the candidate indices CANDS of PATS: (:leaf indices) or (:node off mask ((key . child) ...)
     default); USED the offsets tested on the way down"
    (let ((best nil) (best-score 0) (maxlen (reduce #'max (mapcar (lambda (c) (length (nth c pats))) cands)
                                                     :initial-value 0)))
      (when (> (length cands) 1)
        (dotimes (off maxlen)
          (unless (member off used)
            (multiple-value-bind (m groups shared) (sigmatch-split cands pats off)
              (let ((score (- (length groups) (* 2 (length shared)))))
                (when (and (/= m 0) (> (length groups) 1) (> score best-score))
                  (setq best (list off m groups shared) best-score score)))))))
      ;; one pattern: test its first cared-for word anyway, so a leaf is reached only by a near match
      (when (and (null best) (= (length cands) 1))
        (let ((p (nth (first cands) pats)))
          (dotimes (off (length p))
            (when (and (null best) (not (member off used)) (/= (second (nth off p)) 0))
              (setq best (list off (second (nth off p)) (list (cons (logand (first (nth off p)) (second (nth off p))) cands)) nil))))))
      (if (null best)
          (list :leaf cands)
          (destructuring-bind (off m groups shared) best
            (list :node off m
                  (mapcar (lambda (g) (cons (car g) (sigmatch-tree pats (append (cdr g) shared) (cons off used))))
                          (sort (copy-list groups) #'< :key #'car))
                  (if shared (sigmatch-tree pats shared (cons off used)) (list :leaf nil)))))))

  (defun sigmatch-flatten (tree)
    "the tree's arrays: (values nodes edges leaves), NODES (off mask first nedges default lfirst nleaf) by index"
    (let ((nodes nil) (edges nil) (leaves nil) (n 0))
      (labels ((walk (tr)
                 (let ((i n))
                   (incf n)
                   (push (list i) nodes)
                   (if (eq (first tr) :leaf)
                       (let ((lf (length leaves)))
                         (setq leaves (append leaves (second tr)))
                         (setf (cdr (assoc i nodes)) (list 0 0 0 0 0 lf (length (second tr)))))
                       (destructuring-bind (off m kids default) (rest tr)
                         (let ((ef (length edges)) (slots (mapcar (lambda (k) (list (car k) 0)) kids)))
                           (setq edges (append edges slots))
                           (loop for k in kids for s in slots do (setf (second s) (walk (cdr k))))
                           (let ((d (walk default)))
                             (setf (cdr (assoc i nodes)) (list off m ef (length kids) d 0 0))))))
                   i)))
        (walk tree))
      (values (mapcar #'cdr (sort nodes #'< :key #'car)) edges leaves)))

  (defun sigmatch-forms (name read word-bytes pats max-hits)
    "the forms of the matcher NAME over PATS (each a list of words as above): its constant arrays, its
     results (*NAME-HITS*, *NAME-HIT-PAT*, *NAME-HIT-ADDR*, at most MAX-HITS) and (NAME-SCAN BASE BYTES NAIVE)
     -> the number of hits, (READ ADDR) reading the word at ADDR"
    (flet ((sym (fmt) (intern (format nil fmt (symbol-name name)))))
      (multiple-value-bind (nodes edges leaves) (sigmatch-flatten (sigmatch-tree pats (loop for i below (length pats) collect i) nil))
        (let* ((pfirst (let ((a 0)) (mapcar (lambda (p) (prog1 a (incf a (length p)))) pats)))
               (pwords (apply #'append pats))
               (caps (loop for p in pats for pix from 0
                           append (loop for w in p for k from 0
                                        append (mapcar (lambda (c) (list pix k (second c) (third c) (first c))) (third w)))))
               (groups (remove-duplicates (mapcar (lambda (c) (list (first c) (fifth c))) caps) :test #'equal))
               (u32s (lambda (l) `(make-array ,(max 1 (length l)) :element-type '(unsigned-byte 32)
                                              :initial-contents ',(or l '(0)))))
               (hits (sym "*~A-HITS*")) (hpat (sym "*~A-HIT-PAT*")) (haddr (sym "*~A-HIT-ADDR*"))
               (n-off (sym "+~A-NODE-OFF+")) (n-mask (sym "+~A-NODE-MASK+")) (n-ef (sym "+~A-NODE-EDGE+"))
               (n-ne (sym "+~A-NODE-NEDGE+")) (n-def (sym "+~A-NODE-DEFAULT+")) (n-lf (sym "+~A-NODE-LEAF+"))
               (n-nl (sym "+~A-NODE-NLEAF+")) (e-key (sym "+~A-EDGE-KEY+")) (e-to (sym "+~A-EDGE-TO+"))
               (l-pat (sym "+~A-LEAF-PAT+")) (p-first (sym "+~A-PAT-FIRST+")) (p-len (sym "+~A-PAT-LEN+"))
               (w-val (sym "+~A-WORD-VALUE+")) (w-mask (sym "+~A-WORD-MASK+"))
               (check (sym "~A-CHECK")) (scan (sym "~A-SCAN")))
          `(progn
             (declaim ,@(mapcar (lambda (v l) `(type (simple-array (unsigned-byte 32) (,(max 1 (length l)))) ,v))
                                (list n-off n-mask n-ef n-ne n-def n-lf n-nl e-key e-to l-pat p-first p-len w-val w-mask)
                                (list nodes nodes nodes nodes nodes nodes nodes edges edges leaves pats pats pwords pwords))
                      (type (unsigned-byte 32) ,hits)
                      (type (simple-array (unsigned-byte 32) (,max-hits)) ,hpat)
                      (type (simple-array (unsigned-byte 64) (,max-hits)) ,haddr))
             (defparameter ,n-off ,(funcall u32s (mapcar #'first nodes)))
             (defparameter ,n-mask ,(funcall u32s (mapcar #'second nodes)))
             (defparameter ,n-ef ,(funcall u32s (mapcar #'third nodes)))
             (defparameter ,n-ne ,(funcall u32s (mapcar #'fourth nodes)))
             (defparameter ,n-def ,(funcall u32s (mapcar #'fifth nodes)))
             (defparameter ,n-lf ,(funcall u32s (mapcar #'sixth nodes)))
             (defparameter ,n-nl ,(funcall u32s (mapcar #'seventh nodes)))
             (defparameter ,e-key ,(funcall u32s (mapcar #'first edges)))
             (defparameter ,e-to ,(funcall u32s (mapcar #'second edges)))
             (defparameter ,l-pat ,(funcall u32s leaves))
             (defparameter ,p-first ,(funcall u32s pfirst))
             (defparameter ,p-len ,(funcall u32s (mapcar #'length pats)))
             (defparameter ,w-val ,(funcall u32s (mapcar #'first pwords)))
             (defparameter ,w-mask ,(funcall u32s (mapcar #'second pwords)))
             (defparameter ,hits 0)
             (defparameter ,hpat (make-array ,max-hits :element-type '(unsigned-byte 32) :initial-element 0))
             (defparameter ,haddr (make-array ,max-hits :element-type '(unsigned-byte 64) :initial-element 0))
             (defun ,check (p a end)
               ,(format nil "1 when pattern P is whole at A (its words below END), its captures equal")
               (declare (type (unsigned-byte 32) p) (type (unsigned-byte 64) a end))
               (let ((ok 1) (f (aref ,p-first p)) (n (aref ,p-len p)))
                 (declare (type (unsigned-byte 32) ok f n))
                 (if (> (+ a (* n ,word-bytes)) end)
                     (setq ok 0)
                     (dotimes (k n)
                       (when (= ok 1)
                         (unless (= (logand (,read (+ a (* k ,word-bytes))) (aref ,w-mask (+ f k))) (aref ,w-val (+ f k)))
                           (setq ok 0)))))
                 ;; the captures: each later field of a group equal to its first
                 ,@(loop for g in groups
                         for fields = (remove-if-not (lambda (c) (and (= (first c) (first g)) (equal (fifth c) (second g)))) caps)
                         when (cdr fields)
                           collect `(when (and (= ok 1) (= p ,(first g)))
                                      (let ((v0 (ldb (byte ,(fourth (first fields)) ,(third (first fields)))
                                                     (,read (+ a ,(* word-bytes (second (first fields))))))))
                                        ,@(mapcar (lambda (c)
                                                    `(unless (= v0 (ldb (byte ,(fourth c) ,(third c)) (,read (+ a ,(* word-bytes (second c))))))
                                                       (setq ok 0)))
                                                  (cdr fields)))))
                 ok))
             (defun ,scan (base bytes naive)
               ,(format nil "the hits of the patterns in the BYTES at BASE (NAIVE 1: every pattern at every position)")
               (declare (type (unsigned-byte 64) base bytes) (type (unsigned-byte 32) naive))
               (setq ,hits 0)
               (let ((a base) (end (+ base bytes)))
                 (declare (type (unsigned-byte 64) a end))
                 (loop while (< a end)
                       do (if (= naive 1)
                              (dotimes (p ,(length pats))
                                (when (and (= (,check p a end) 1) (< ,hits ,max-hits))
                                  (setf (aref ,hpat ,hits) p (aref ,haddr ,hits) a)
                                  (setq ,hits (+ ,hits 1))))
                              (let ((node 0) (go 1))
                                (declare (type (unsigned-byte 32) node go))
                                (loop while (= go 1)
                                      do (if (= (aref ,n-ne node) 0)
                                             (progn
                                               (dotimes (i (aref ,n-nl node))
                                                 (let ((p (aref ,l-pat (+ (aref ,n-lf node) i))))
                                                   (when (and (= (,check p a end) 1) (< ,hits ,max-hits))
                                                     (setf (aref ,hpat ,hits) p (aref ,haddr ,hits) a)
                                                     (setq ,hits (+ ,hits 1)))))
                                               (setq go 0))
                                             (let* ((wa (+ a (* (aref ,n-off node) ,word-bytes)))
                                                    (next (aref ,n-def node)))
                                               (declare (type (unsigned-byte 64) wa) (type (unsigned-byte 32) next))
                                               (when (<= (+ wa ,word-bytes) end)
                                                 (let ((key (logand (,read wa) (aref ,n-mask node)))
                                                       (lo (aref ,n-ef node)) (hi (+ (aref ,n-ef node) (aref ,n-ne node))))
                                                   (declare (type (unsigned-byte 32) key lo hi))
                                                   ;; the edges sorted by key: a binary search
                                                   (loop while (< lo hi)
                                                         do (let ((mid (floor (+ lo hi) 2)))
                                                              (cond ((= (aref ,e-key mid) key) (setq next (aref ,e-to mid) lo hi))
                                                                    ((< (aref ,e-key mid) key) (setq lo (+ mid 1)))
                                                                    (t (setq hi mid)))))))
                                               (setq node next))))))
                          (setq a (+ a ,word-bytes))))
               ,hits)))))))

(defmacro defsigmatch (name read word-bytes max-hits &rest pats)
  "the matcher NAME over the literal patterns PATS (lists of (VALUE MASK [CAPS]) words), (READ ADDR) the word
   at ADDR (SIGMATCH-FORMS)"
  (sigmatch-forms name read word-bytes pats max-hits))
