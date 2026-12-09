;;;; grv.lisp - the run-time RVSDG of a shader or a region: declared node kinds, an arena of SoA nodes, hash-consing, folding, dead nodes, uniformity.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The graph a back end's code is made from (docs/meta.md, "Run time: an RVSDG per region"): nodes are
;;;; operations, edges values, side effects ordered by state values [RVSDG20]. It is shared: the GPU back
;;;; ends (i915's EU first, then Mali, Adreno, CUDA, DXIL, DXBC) and later the CPU's P3 build it, each
;;;; from its own node set. Nothing here is a back end's.
;;;;
;;;; Build time pays, run time does not. What can be decided when the kit is built is:
;;;;   - the node kinds: DEFGRV-KIND declares each (its operands, its result's type, its meaning in core's
;;;;     vocabulary, how uniformity passes through it, its node set: :base or a back end's); the set of a
;;;;     build is closed, each kind a number;
;;;;   - from the declarations, the per-kind dispatch, generated as flat tables and switches: the fold of a
;;;;     kind on constants (GRV-FOLD, a CASE over the kinds whose body is each kind's meaning), the
;;;;     uniformity rule (*GRV-UNIFORM-RULE*, a byte a kind), whether a kind has effects
;;;;     (*GRV-KIND-EFFECT*);
;;;;   - to come: the rewrite and fusion rules (proved by SAT, as the isel pairs' plans), the cost tables,
;;;;     the scheduling and register heuristics' tables.
;;;; At run time only linear passes that look these up:
;;;;   - construction (GRV-NODE): a node is (kind, type, immediate, up to three operands); an equal node
;;;;     already made is returned instead (hash-consing in an open-addressed table: CSE), and a node of a
;;;;     foldable kind on constants becomes the constant (folding);
;;;;   - GRV-DEAD: the nodes no root reaches are dead (one backward sweep: operands are made before their
;;;;     users, so node order is a topological order);
;;;;   - GRV-UNIFORM: a node's value is the same in every lane (one forward sweep of the kinds' rules):
;;;;     :always (a constant, a parameter word, the work group's id), :never (the invocation's id), or
;;;;     :operands (uniform when its operands are).
;;;;
;;;; The data: nodes in arrays of one field each (kind, type, flags, immediate, first operand, operand
;;;; count, region), node ids integers, operands in one array, all in an arena GRV-RESET empties: no
;;;; allocation per node. A capacity reached sets *GRV-FULL* and the graph is of no use (the caller falls
;;;; back), as egcore.lisp does.
;;;;
;;;; Types: +GRV-U32+ (a 32-bit lane), +GRV-BOOL+ (a lane's bit), +GRV-STATE+ (a memory's state: a load
;;;; takes one, a store takes one and gives the next). A load's or store's immediate is its binding.
;;;;
;;;; Not yet: the regions γ and θ (the region column is there, every node in region 0), 64-bit and float
;;;; values, rewriting, back ends.

(in-package :isel)

;;; ---- build time: the node kinds

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *grv-kinds* nil "((name :params ... :type ... :uniform ... :effect ... :set ... :body ...) ...), the last first")

  (defun grv-kind-list () (reverse *grv-kinds*))

  (defun grv-kind-number (name)
    "the number of kind NAME (from 1, in declaration order)"
    (let ((p (position name (grv-kind-list) :key #'first :test #'string=)))
      (unless p (error "no grv node kind ~A (grv.lisp's DEFGRV-KIND)" name))
      (1+ p))))

(defmacro defgrv-kind (name params type &rest rest)
  "a node kind: NAME, its operands PARAMS (the immediate is IMM when it reads it), its result's TYPE (:u32
   :bool :state), then :uniform (:operands :always :never), :effect t (a store), :set (:base or a back end),
   :fold nil (not folded), and its meaning in core's vocabulary (the last form) on 32-bit lanes"
  (let ((uniform (getf (butlast rest) :uniform :operands)) (effect (getf (butlast rest) :effect))
        (set (getf (butlast rest) :set :base)) (fold (getf (butlast rest) :fold t)) (body (car (last rest))))
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (setq *grv-kinds* (cons '(,name :params ,params :type ,type :uniform ,uniform :effect ,effect :set ,set
                                       :fold ,fold :body ,body)
                               (remove ,name *grv-kinds* :key #'first :test #'string=)))
       ,name)))

(defconstant +grv-u32+ 1)
(defconstant +grv-bool+ 2)
(defconstant +grv-state+ 3)

;;; the base set: what every back end's graph is built of
(defgrv-kind "const" () :u32 :uniform :always :fold nil imm)
(defgrv-kind "param" () :u32 :uniform :always :fold nil 0)          ; word IMM of the dispatch's parameters
(defgrv-kind "group-id" () :u32 :uniform :always :fold nil 0)       ; component IMM of the work group's id
(defgrv-kind "local-id" () :u32 :uniform :never :fold nil 0)        ; component IMM of the invocation's id in it
(defgrv-kind "add" (a b) :u32 (wrap 32 (+ a b)))
(defgrv-kind "sub" (a b) :u32 (wrap 32 (- a b)))
(defgrv-kind "mul" (a b) :u32 (wrap 32 (* a b)))
(defgrv-kind "and" (a b) :u32 (logand a b))
(defgrv-kind "or" (a b) :u32 (logior a b))
(defgrv-kind "xor" (a b) :u32 (logxor a b))
(defgrv-kind "not" (a) :u32 (wrap 32 (lognot a)))
(defgrv-kind "shl" (a b) :u32 (if (< b 32) (wrap 32 (ash a b)) (undefined-behavior)))
(defgrv-kind "shr" (a b) :u32 (if (< b 32) (ash a (- b)) (undefined-behavior)))
(defgrv-kind "asr" (a b) :u32 (if (< b 32) (wrap 32 (ash (sext 32 a) (- b))) (undefined-behavior)))
(defgrv-kind "udiv" (a b) :u32 (if (= b 0) (undefined-behavior) (floor a b)))
(defgrv-kind "urem" (a b) :u32 (if (= b 0) (undefined-behavior) (mod a b)))
(defgrv-kind "eq" (a b) :bool (b2i (= a b)))
(defgrv-kind "ne" (a b) :bool (b2i (/= a b)))
(defgrv-kind "ult" (a b) :bool (b2i (< a b)))
(defgrv-kind "ule" (a b) :bool (b2i (<= a b)))
(defgrv-kind "slt" (a b) :bool (b2i (< (sext 32 a) (sext 32 b))))
(defgrv-kind "sle" (a b) :bool (b2i (<= (sext 32 a) (sext 32 b))))
(defgrv-kind "select" (c a b) :u32 (if (= c 1) a b))
(defgrv-kind "load" (s a) :u32 :fold nil 0)                         ; the dword at A of binding IMM
(defgrv-kind "store" (s a v) :state :effect t :fold nil 0)          ; V to A of binding IMM: the next state
(defgrv-kind "state0" () :state :uniform :always :fold nil 0)        ; binding IMM's state at the start

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun grv-kind-prop (name key) (getf (rest (assoc name *grv-kinds* :test #'string=)) key))
  (defun grv-kind-table (fn)
    "a byte a kind (index its number; 0 unused) from FN of its declaration"
    (let ((a (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)))
      (loop for k in (grv-kind-list) for i from 1 do (setf (aref a i) (funcall fn k)))
      a)))

(defmacro grv-kind (name) "the number of node kind NAME" (grv-kind-number name))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun grv-type-number (name)
    (ecase (grv-kind-prop name :type) (:u32 1) (:bool 2) (:state 3))))

(defmacro grv-type-of (name) "the type of kind NAME's result" (grv-type-number name))

;;; ---- the store

(defconstant +grv-nodes+ 65536)
(defconstant +grv-args+ 196608)
(defconstant +grv-table+ 131072 "the hash table's slots: a power of two, twice +GRV-NODES+")
(defconstant +grv-roots+ 4096)

(defconstant +grv-uniform+ 1 "a flag: the value is the same in every lane")
(defconstant +grv-live+ 2 "a flag: a root reaches it")

(declaim (type (simple-array (unsigned-byte 16) (65536)) *grv-kind* *grv-region*)
         (type (simple-array (unsigned-byte 8) (65536)) *grv-type* *grv-flags* *grv-nargs*)
         (type (simple-array (unsigned-byte 32) (65536)) *grv-arg0*)
         (type (simple-array (unsigned-byte 64) (65536)) *grv-imm*)
         (type (simple-array (unsigned-byte 32) (196608)) *grv-args*)
         (type (simple-array (unsigned-byte 32) (131072)) *grv-table*)
         (type (simple-array (unsigned-byte 32) (4096)) *grv-root*)
         (type (simple-array (unsigned-byte 8) (256)) *grv-uniform-rule* *grv-kind-effect* *grv-kind-folds*)
         (type u32 *grv-n* *grv-nargs-used* *grv-nroots* *grv-full* *grv-cse* *grv-folded*))
(defvar *grv-kind* (make-array 65536 :element-type '(unsigned-byte 16) :initial-element 0))
(defvar *grv-region* (make-array 65536 :element-type '(unsigned-byte 16) :initial-element 0))
(defvar *grv-type* (make-array 65536 :element-type '(unsigned-byte 8) :initial-element 0))
(defvar *grv-flags* (make-array 65536 :element-type '(unsigned-byte 8) :initial-element 0))
(defvar *grv-nargs* (make-array 65536 :element-type '(unsigned-byte 8) :initial-element 0))
(defvar *grv-arg0* (make-array 65536 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *grv-imm* (make-array 65536 :element-type '(unsigned-byte 64) :initial-element 0))
(defvar *grv-args* (make-array 196608 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *grv-table* (make-array 131072 :element-type '(unsigned-byte 32) :initial-element 0)
  "node + 1 in each used slot, 0 free")
(defvar *grv-root* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *grv-n* 0 "the nodes made")
(defparameter *grv-nargs-used* 0)
(defparameter *grv-nroots* 0)
(defparameter *grv-full* 0 "1 once a capacity was reached")
(defparameter *grv-cse* 0 "nodes found already made")
(defparameter *grv-folded* 0 "nodes folded to a constant")

;; the per-kind tables, written when the kit is built
(defparameter *grv-uniform-rule*
  (grv-kind-table (lambda (k) (ecase (getf (rest k) :uniform) (:operands 0) (:always 1) (:never 2))))
  "a kind's uniformity: 0 uniform when its operands are, 1 always, 2 never")
(defparameter *grv-kind-effect* (grv-kind-table (lambda (k) (if (getf (rest k) :effect) 1 0)))
  "1: the kind has an effect (its node is kept whatever reads it)")
(defparameter *grv-kind-folds* (grv-kind-table (lambda (k) (if (getf (rest k) :fold) 1 0)))
  "1: the kind's meaning folds on constants")

(defmacro grv-fold-case (kind a b c)
  "the meaning of foldable KIND on the constants A B C -> 2^32 + the value, or 0 where it is undefined"
  `(case ,kind
     ,@(loop for k in (grv-kind-list) for i from 1
             when (getf (rest k) :fold)
               collect (let ((params (getf (rest k) :params)))
                         `(,i (let (,@(mapcar #'list params (subseq (list a b c) 0 (length params))))
                                (declare (type u32 ,@params) (ignorable ,@params))
                                (grv-defined ,(getf (rest k) :body))))))
     (t 0)))

(defmacro grv-defined (body)
  "BODY's value + 2^32, or 0 where BODY is undefined: each (undefined-behavior) of it gives 0"
  (labels ((walk (f) (cond ((equal f '(undefined-behavior)) '(return-from grv-fold 0))
                           ((consp f) (mapcar #'walk f))
                           (t f))))
    `(logior #x100000000 (wrap 32 ,(walk body)))))

(defun grv-fold (kind a b c)
  "KIND's value on the constants A B C -> 2^32 + it, or 0 (undefined there)"
  (declare (type u32 kind a b c))
  (grv-fold-case kind a b c))

(defun grv-reset ()
  "an empty graph: the arena and the table cleared"
  (dotimes (k +grv-table+) (setf (aref *grv-table* k) 0))
  (setq *grv-n* 0 *grv-nargs-used* 0 *grv-nroots* 0 *grv-full* 0 *grv-cse* 0 *grv-folded* 0)
  nil)

(defun grv-hash (kind type imm a b c n)
  (declare (type u32 kind type a b c n) (type u64 imm))
  (let ((h (wrap 32 (+ (* kind 2654435761) (* type 40503) n))))
    (declare (type u32 h))
    (setq h (wrap 32 (* (logxor h (wrap 32 imm)) 2246822519)))
    (setq h (wrap 32 (* (logxor h (ash imm -32)) 3266489917)))
    (when (> n 0) (setq h (wrap 32 (* (logxor h a) 668265263))))
    (when (> n 1) (setq h (wrap 32 (* (logxor h b) 374761393))))
    (when (> n 2) (setq h (wrap 32 (* (logxor h c) 2654435761))))
    (logxor h (ash h -15))))

(defun grv-same-p (x kind type imm a b c n)
  "1 when node X is KIND of TYPE, IMM and the operands A B C (N of them)"
  (declare (type u32 x kind type a b c n) (type u64 imm))
  (let ((at (aref *grv-arg0* x)))
    (declare (type u32 at))
    (if (and (= (aref *grv-kind* x) kind) (= (aref *grv-type* x) type) (= (aref *grv-imm* x) imm)
             (= (aref *grv-nargs* x) n)
             (or (< n 1) (= (aref *grv-args* at) a))
             (or (< n 2) (= (aref *grv-args* (+ at 1)) b))
             (or (< n 3) (= (aref *grv-args* (+ at 2)) c)))
        1 0)))

(defun grv-make (kind type imm a b c n)
  "the node KIND of TYPE, IMM, operands A B C (N of them): the equal node if one was made, else a new one
   (0 and *GRV-FULL* when a capacity is reached)"
  (declare (type u32 kind type a b c n) (type u64 imm))
  (let ((slot (logand (grv-hash kind type imm a b c n) (- +grv-table+ 1))))
    (declare (type u32 slot))
    (loop
      (let ((e (aref *grv-table* slot)))
        (declare (type u32 e))
        (cond ((= e 0) (return))
              ((= (grv-same-p (- e 1) kind type imm a b c n) 1)
               (setq *grv-cse* (+ *grv-cse* 1))
               (return-from grv-make (- e 1)))
              (t (setq slot (logand (+ slot 1) (- +grv-table+ 1)))))))
    (when (or (>= *grv-n* +grv-nodes+) (> (+ *grv-nargs-used* n) +grv-args+))
      (setq *grv-full* 1)
      (return-from grv-make 0))
    (let ((x *grv-n*) (at *grv-nargs-used*))
      (declare (type u32 x at))
      (setf (aref *grv-kind* x) kind (aref *grv-type* x) type (aref *grv-imm* x) imm (aref *grv-nargs* x) n
            (aref *grv-arg0* x) at (aref *grv-flags* x) 0 (aref *grv-region* x) 0)
      (when (> n 0) (setf (aref *grv-args* at) a))
      (when (> n 1) (setf (aref *grv-args* (+ at 1)) b))
      (when (> n 2) (setf (aref *grv-args* (+ at 2)) c))
      (setq *grv-n* (+ x 1) *grv-nargs-used* (+ at n))
      (setf (aref *grv-table* slot) (+ x 1))
      x)))

(defun grv-const-p (x) (declare (type u32 x)) (= (aref *grv-kind* x) (grv-kind "const")))

(defun grv-node (kind type imm a b c n)
  "GRV-MAKE, the node folded to a constant first when its kind folds and its operands are constants"
  (declare (type u32 kind type a b c n) (type u64 imm))
  (when (and (= (aref *grv-kind-folds* kind) 1) (> n 0)
             (grv-const-p a) (or (< n 2) (grv-const-p b)) (or (< n 3) (grv-const-p c)))
    (let ((v (grv-fold kind (wrap 32 (aref *grv-imm* a)) (if (> n 1) (wrap 32 (aref *grv-imm* b)) 0)
                       (if (> n 2) (wrap 32 (aref *grv-imm* c)) 0))))
      (declare (type u64 v))
      (when (/= v 0)
        (setq *grv-folded* (+ *grv-folded* 1))
        ;; the constant of the folded node's type: a comparison's is a bool
        (return-from grv-node (grv-make (grv-kind "const") type (wrap 32 v) 0 0 0 0)))))
  (grv-make kind type imm a b c n))

(defmacro grv (name &rest operands)
  "(grv \"add\" a b): a node of kind NAME on OPERANDS; (grv \"const\" :imm 5), (grv \"load\" s a :imm 1)"
  (let* ((imm (getf (member :imm operands) :imm 0))
         (ops (subseq operands 0 (or (position :imm operands) (length operands))))
         (params (grv-kind-prop name :params)))
    (unless (= (length ops) (length params))
      (error "the grv kind ~A takes ~D operands, not ~D" name (length params) (length ops)))
    `(grv-node ,(grv-kind-number name) ,(grv-type-number name) ,imm
               ,(or (first ops) 0) ,(or (second ops) 0) ,(or (third ops) 0) ,(length ops))))

(defun grv-root (x)
  "node X is a result: what reaches it is kept"
  (declare (type u32 x))
  (if (>= *grv-nroots* +grv-roots+)
      (setq *grv-full* 1)
      (setf (aref *grv-root* *grv-nroots*) x *grv-nroots* (+ *grv-nroots* 1)))
  nil)

;;; ---- passes

(defun grv-dead ()
  "the live flag of each node: a root's, an effect's, and their operands' -> the live nodes"
  (let ((live 0))
    (declare (type u32 live))
    (dotimes (x *grv-n*)
      (setf (aref *grv-flags* x)
            (if (= (aref *grv-kind-effect* (aref *grv-kind* x)) 1)
                (logior (aref *grv-flags* x) +grv-live+)
                (logand (aref *grv-flags* x) #xFD))))
    (dotimes (r *grv-nroots*)
      (let ((x (aref *grv-root* r)))
        (setf (aref *grv-flags* x) (logior (aref *grv-flags* x) +grv-live+))))
    ;; operands come before their users: one sweep from the last node
    (let ((x *grv-n*))
      (declare (type u32 x))
      (loop
        (when (= x 0) (return))
        (setq x (- x 1))
        (when (/= (logand (aref *grv-flags* x) +grv-live+) 0)
          (setq live (+ live 1))
          (let ((at (aref *grv-arg0* x)))
            (declare (type u32 at))
            (dotimes (k (aref *grv-nargs* x))
              (let ((o (aref *grv-args* (+ at k))))
                (setf (aref *grv-flags* o) (logior (aref *grv-flags* o) +grv-live+))))))))
    live))

(defun grv-uniform ()
  "the uniform flag of each node, by its kind's rule -> the uniform nodes"
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (x *grv-n*)
      (let* ((rule (aref *grv-uniform-rule* (aref *grv-kind* x)))
             (u (cond ((= rule 1) 1)
                      ((= rule 2) 0)
                      (t (let ((at (aref *grv-arg0* x)) (all 1))
                           (declare (type u32 at all))
                           (dotimes (k (aref *grv-nargs* x))
                             (when (= (logand (aref *grv-flags* (aref *grv-args* (+ at k))) +grv-uniform+) 0)
                               (setq all 0)))
                           all)))))
        (declare (type u32 rule u))
        (setf (aref *grv-flags* x) (logior (logand (aref *grv-flags* x) #xFE) u))
        (setq n (+ n u))))
    n))

(defun grv-uniform-p (x) (declare (type u32 x)) (/= (logand (aref *grv-flags* x) +grv-uniform+) 0))
(defun grv-live-p (x) (declare (type u32 x)) (/= (logand (aref *grv-flags* x) +grv-live+) 0))

(defmacro grv-write-kind (k)
  "the name of kind number K, written"
  `(cond ,@(loop for kd in (grv-kind-list) for i from 1 collect `((= ,k ,i) (host-write-string ,(first kd))))
         (t (host-write-string "?"))))

(defun grv-write-node (x)
  "node X written: its number, kind, immediate, operands, flags (u uniform, l live)"
  (declare (type u32 x))
  (host-write-udec x)
  (host-write-string " ")
  (grv-write-kind (aref *grv-kind* x))
  (when (/= (aref *grv-imm* x) 0) (host-write-string " #") (host-write-hex (aref *grv-imm* x) 8))
  (let ((at (aref *grv-arg0* x)))
    (declare (type u32 at))
    (dotimes (k (aref *grv-nargs* x)) (host-write-string " %") (host-write-udec (aref *grv-args* (+ at k)))))
  (when (grv-uniform-p x) (host-write-string " u"))
  (when (grv-live-p x) (host-write-string " l"))
  (host-newline))
