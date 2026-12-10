;;;; satcore.lisp - the prover's and-inverter graph and CDCL solver, in the static subset.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; prove.lisp bit-blasts expressions into one and-inverter graph (AIG): two-input AND gates with
;;;; edges that can be negated, structurally hashed, constants folded. Then it asks whether a
;;;; literal can be true. The answer comes from CDCL on the Tseitin clauses of the literal's cone
;;;; [TSEITIN70]: first-UIP clause learning [GRASP99], two watched literals and VSIDS [CHAFF01] on a
;;;; binary heap [MINISAT03], phase saving [PIPATSRISAWAT07] and Luby restarts [LUBY93], under a
;;;; budget of conflicts. The steps are those of ucas 7677671a src/sat.c [UCAS], without its
;;;; certificates, in the same order, so that one question gets the same model each time.
;;;;
;;;; A literal is 2 * node + negated. Node 0 is the constant false: literal 0 is false and literal 1
;;;; is true. There is one graph. AIG-RESET starts the next one.
;;;;
;;;; This file is an engine (docs/ctil.md, "Engines"). ctil lowers the entries (AIG-...) to C and
;;;; runs that C in their place; ECL runs this Lisp. Entries take and give integers only, so
;;;; prove.lisp gives AIG-SAT's keywords and AIG-STATS's list.
;;;;
;;;; A watch list is a list of cells with a last cell, in place of ucas's array: a cell that moves
;;;; goes to the end of its new list, and the cells that stay keep their order, as the array does.
;;;;
;;;; When the graph cannot go on, AIG-FAILED gives the cause and AIG-SOLVE answers +SAT-FAILED+.
;;;; The causes are a literal of no node of the graph (+SAT-BAD-LITERAL+) and a capacity that is
;;;; full (+SAT-FULL-...+). A full capacity never gives :UNSAT. AIG-RESET clears the cause.

(in-package :isel)

;;; ---- capacities ---------------------------------------------------------------------------

;; Measured on the PPU plans' proofs (prove-ppu-x86, 478 questions): at most 77147 nodes, 352407
;; clauses and 14973921 literals of clauses (the learnt clauses of one question at the budget of
;; 200000 conflicts, which keeps them all). A full capacity makes the question :UNKNOWN, and
;; prove.lisp says so on stderr.
(defconstant +sat-nodes+ 262144 "nodes of the graph, node 0 included: the solver's variables")
(defconstant +sat-vars1+ (+ +sat-nodes+ 1) "a learnt clause, and the levels")
(defconstant +sat-lits+ (* 2 +sat-nodes+) "literals: the heads of the watch lists")
(defconstant +sat-table+ (* 2 +sat-nodes+) "slots of the node table at most: a power of two")
(defconstant +sat-clauses+ 1048576 "the clauses of one AIG-SOLVE: the cone's and the learnt")
(defconstant +sat-arena+ 33554432 "the literals of those clauses")
(defconstant +sat-cells+ (+ (* 2 +sat-clauses+) 1) "watch cells: two for each clause; cell 0 ends a list")

;;; ---- codes ----------------------------------------------------------------------------------

;; what AIG-SOLVE answers
(defconstant +sat-unsat+ 0)
(defconstant +sat-sat+ 1 "the model is kept for AIG-VALUE")
(defconstant +sat-unknown+ 2 "the budget of conflicts is spent")
(defconstant +sat-failed+ 3 "AIG-FAILED gives the cause")

;; why the graph cannot go on (AIG-FAILED)
(defconstant +sat-bad-literal+ 1 "a literal of no node of the graph")
(defconstant +sat-full-nodes+ 2 "+SAT-NODES+")
(defconstant +sat-full-clauses+ 3 "+SAT-CLAUSES+")
(defconstant +sat-full-arena+ 4 "+SAT-ARENA+")
(defconstant +sat-bad-model+ 5 "the model does not make the goal true: an error of this file")

(defconstant +sat-free+ 2 "the value of a variable that has none")

;;; ---- the store ----------------------------------------------------------------------------

(defstore sats *sats*
  (failed) (started)                    ; STARTED: 1 after the first AIG-RESET
  ;; the graph
  (n) (hcap) (hstamp)
  (f0 +sat-nodes+) (f1 +sat-nodes+)     ; a node's operands; an input's are 0 and 0
  (table +sat-table+) (table-at +sat-table+)      ; node + 1, when TABLE-AT is HSTAMP
  ;; the last model: a value per node, for the first NVAL nodes
  (model) (nval) (val +sat-nodes+ (unsigned-byte 8))
  (conflicts nil (unsigned-byte 64)) (decisions nil (unsigned-byte 64))
  ;; the solver of one AIG-SOLVE, for its NV variables
  (nv) (unsat)
  (as +sat-nodes+ (unsigned-byte 8))    ; 0, 1 or +SAT-FREE+
  (lev +sat-nodes+) (rsn +sat-nodes+)   ; level; reason clause + 1, or 0
  (phase +sat-nodes+ (unsigned-byte 8))
  (act +sat-nodes+ double-float) (inc nil double-float)
  (heap +sat-nodes+) (hpos +sat-nodes+) (nheap)   ; HPOS: place in HEAP + 1, or 0
  (trail +sat-nodes+) (ntrail) (qhead)
  (tlim +sat-vars1+) (nlev)
  (seen +sat-nodes+ (unsigned-byte 8)) (in +sat-nodes+ (unsigned-byte 8)) (stack +sat-nodes+)
  (learnt +sat-vars1+) (bt)             ; a clause to add; the level ANALYZE goes back to
  ;; clauses: their literals in AR from CST, CLEN of them
  (ncl) (nar)
  (cst +sat-clauses+) (clen +sat-clauses+) (ar +sat-arena+)
  ;; the watch lists: per literal, the clauses that watch its negation
  (whead +sat-lits+) (wtail +sat-lits+) (wnext)
  (wclause +sat-cells+) (wlink +sat-cells+))

(defmacro sats (slot &optional (index nil index-p))
  "the store's counter SLOT, or element INDEX of its array SLOT"
  (let ((reader (intern (format nil "SATS-~A" slot) :isel)))
    (if index-p `(aref (,reader *sats*) ,index) `(,reader *sats*))))

(defun satk-fail (why)
  "the graph cannot go on, because of WHY; the first cause is kept"
  (declare (type u32 why))
  (when (= (sats failed) 0) (setf (sats failed) why))
  0)

(defun satk-lit-ok (l)
  "1 when L is a literal of a node of the graph, else 0 (the graph then fails)"
  (declare (type u32 l))
  (if (and (= (sats started) 1) (< (ash l -1) (sats n)))
      1
      (satk-fail +sat-bad-literal+)))

;;; ---- the graph ----------------------------------------------------------------------------

(defun satk-new-stamp ()
  "a stamp no slot of the node table has: every slot is then empty"
  (when (= (sats hstamp) #xFFFFFFFF)
    (dotimes (i +sat-table+) (setf (sats table-at i) 0))
    (setf (sats hstamp) 0))
  (setf (sats hstamp) (+ (sats hstamp) 1))
  0)

(defun satk-reset ()
  (setf (sats started) 1 (sats failed) 0 (sats n) 1 (sats hcap) 4096 (sats model) 0 (sats nval) 0
        (sats f0 0) 0 (sats f1 0) 0)
  (satk-new-stamp))

(defun satk-node-new (a b)
  "the node of operands A and B, a new one; 0 when the graph is full"
  (declare (type u32 a b))
  (let ((n (sats n)))
    (declare (type u32 n))
    (if (>= n +sat-nodes+)
        (satk-fail +sat-full-nodes+)
        (progn
          (setf (sats f0 n) a (sats f1 n) b (sats n) (+ n 1))
          n))))

(defun satk-slot (a b)
  (declare (type u32 a b))
  (logand (+ (logand (* a #x9e3779b1) #xFFFFFFFF) (logand (* b #x85ebca6b) #xFFFFFFFF)) (- (sats hcap) 1)))

(defun satk-put (nd)
  "node ND into the first empty slot from its own"
  (declare (type u32 nd))
  (let ((k (satk-slot (sats f0 nd) (sats f1 nd))))
    (declare (type u32 k))
    (loop while (= (sats table-at k) (sats hstamp)) do (setq k (logand (+ k 1) (- (sats hcap) 1))))
    (setf (sats table k) (+ nd 1) (sats table-at k) (sats hstamp))
    k))

(defun satk-rehash ()
  "the node table at twice its slots"
  (setf (sats hcap) (* 2 (sats hcap)))
  (satk-new-stamp)
  (loop for i from 1 below (sats n)
        do (when (or (/= (sats f0 i) 0) (/= (sats f1 i) 0)) (satk-put i)))
  0)

(defun satk-and (a b)
  (declare (type u32 a b))
  (block gate
    (when (> a b) (let ((x a)) (declare (type u32 x)) (setq a b b x)))
    (when (or (= a 0) (= a (logxor b 1))) (return-from gate 0))
    (when (or (= a 1) (= a b)) (return-from gate b))
    (when (and (>= (* 2 (sats n)) (sats hcap)) (< (sats hcap) +sat-table+)) (satk-rehash))
    (let ((k (satk-slot a b)))
      (declare (type u32 k))
      (loop while (= (sats table-at k) (sats hstamp))
            do (let ((nd (- (sats table k) 1)))
                 (declare (type u32 nd))
                 (when (and (= (sats f0 nd) a) (= (sats f1 nd) b)) (return-from gate (* 2 nd)))
                 (setq k (logand (+ k 1) (- (sats hcap) 1)))))
      (let ((nd (satk-node-new a b)))
        (declare (type u32 nd))
        (when (/= nd 0)
          (setf (sats table k) (+ nd 1) (sats table-at k) (sats hstamp)))
        (* 2 nd)))))

(defun satk-or (a b)
  (declare (type u32 a b))
  (logxor 1 (satk-and (logxor a 1) (logxor b 1))))

(defun satk-xor (a b)
  (declare (type u32 a b))
  (cond ((= a 0) b)
        ((= b 0) a)
        ((= a 1) (logxor b 1))
        ((= b 1) (logxor a 1))
        ((= a b) 0)
        ((= a (logxor b 1)) 1)
        (t (let ((x (satk-and a (logxor b 1))))
             (declare (type u32 x))
             (satk-or x (satk-and (logxor a 1) b))))))

(defun satk-mux (s x y)
  (declare (type u32 s x y))
  (cond ((or (= s 1) (= x y)) x)
        ((= s 0) y)
        (t (let ((p (satk-and s x)))
             (declare (type u32 p))
             (satk-or p (satk-and (logxor s 1) y))))))

(defun satk-eval (l)
  "L's value in the model"
  (declare (type u32 l))
  (logxor (sats val (ash l -1)) (logand l 1)))

(defun satk-model-to (end)
  "the model over nodes NVAL to END - 1: an input's value from the solver (0 past it), a gate's
   from its operands (a node's operands come before it)"
  (declare (type u32 end))
  (loop for i from (sats nval) below end
        do (setf (sats val i)
                 (cond ((= i 0) 0)
                       ((and (= (sats f0 i) 0) (= (sats f1 i) 0))
                        (if (and (< i (sats nv)) (= (sats as i) 1)) 1 0))
                       (t (logand (satk-eval (sats f0 i)) (satk-eval (sats f1 i)))))))
  (setf (sats nval) end)
  0)

;;; ---- the solver ---------------------------------------------------------------------------

(defun satk-lval (l)
  "0 or 1, L's value; +SAT-FREE+ when its variable has none"
  (declare (type u32 l))
  (let ((a (sats as (ash l -1))))
    (declare (type u32 a))
    (if (= a +sat-free+) a (logxor a (logand l 1)))))

(defun satk-append (l cell)
  "CELL at the end of literal L's watch list"
  (declare (type u32 l cell))
  (setf (sats wlink cell) 0)
  (if (= (sats wtail l) 0)
      (setf (sats whead l) cell)
      (setf (sats wlink (sats wtail l)) cell))
  (setf (sats wtail l) cell)
  0)

(defun satk-watch (l c)
  "clause C on literal L's watch list"
  (declare (type u32 l c))
  (let ((cell (sats wnext)))
    (declare (type u32 cell))
    (setf (sats wnext) (+ cell 1) (sats wclause cell) c)
    (satk-append l cell)))

(defun satk-act-less (u v)
  "T when variable U has less activity than V"
  (declare (type u32 u v))
  (< (sats act u) (sats act v)))

(defun satk-hup (i)
  (declare (type u32 i))
  (let ((v (sats heap i)))
    (declare (type u32 v))
    (loop while (and (> i 0) (satk-act-less (sats heap (ash (- i 1) -1)) v))
          do (let ((up (ash (- i 1) -1)))
               (declare (type u32 up))
               (setf (sats heap i) (sats heap up) (sats hpos (sats heap i)) (+ i 1))
               (setq i up)))
    (setf (sats heap i) v (sats hpos v) (+ i 1))
    0))

(defun satk-hdown (i)
  (declare (type u32 i))
  (let ((v (sats heap i)) (more t))
    (declare (type u32 v))
    (loop while more
          do (let ((c (+ (* 2 i) 1)))
               (declare (type u32 c))
               (if (>= c (sats nheap))
                   (setq more nil)
                   (progn
                     (when (and (< (+ c 1) (sats nheap))
                                (satk-act-less (sats heap c) (sats heap (+ c 1))))
                       (setq c (+ c 1)))
                     (if (not (satk-act-less v (sats heap c)))
                         (setq more nil)
                         (progn
                           (setf (sats heap i) (sats heap c) (sats hpos (sats heap i)) (+ i 1))
                           (setq i c)))))))
    (setf (sats heap i) v (sats hpos v) (+ i 1))
    0))

(defun satk-hpush (v)
  (declare (type u32 v))
  (when (= (sats hpos v) 0)
    (setf (sats heap (sats nheap)) v (sats nheap) (+ (sats nheap) 1) (sats hpos v) (sats nheap))
    (satk-hup (- (sats nheap) 1)))
  0)

(defun satk-hpop ()
  (let ((v (sats heap 0)))
    (declare (type u32 v))
    (setf (sats hpos v) 0 (sats nheap) (- (sats nheap) 1))
    (when (> (sats nheap) 0)
      (setf (sats heap 0) (sats heap (sats nheap)) (sats hpos (sats heap 0)) 1)
      (satk-hdown 0))
    v))

(defun satk-bump (v)
  (declare (type u32 v))
  (setf (sats act v) (+ (sats act v) (sats inc)))
  (when (> (sats act v) 1d100)
    (dotimes (i (sats nv)) (setf (sats act i) (* (sats act i) 1d-100)))
    (setf (sats inc) (* (sats inc) 1d-100)))
  (when (/= (sats hpos v) 0) (satk-hup (- (sats hpos v) 1)))
  0)

(defun satk-assign (l reason)
  "literal L true at the level of now, because of clause REASON - 1 (0: a decision or a unit)"
  (declare (type u32 l reason))
  (let ((v (ash l -1)))
    (declare (type u32 v))
    (setf (sats as v) (logxor 1 (logand l 1)) (sats lev v) (sats nlev) (sats rsn v) reason
          (sats trail (sats ntrail)) l (sats ntrail) (+ (sats ntrail) 1))
    0))

(defun satk-clause (n)
  "the clause of the first N literals of LEARNT; one of one literal is assigned, not kept"
  (declare (type u32 n))
  (when (= (sats unsat) 0)
    (if (= n 1)
        (let ((x (satk-lval (sats learnt 0))))
          (declare (type u32 x))
          (cond ((= x 0) (setf (sats unsat) 1))
                ((= x +sat-free+) (satk-assign (sats learnt 0) 0))))
        (cond ((>= (sats ncl) +sat-clauses+) (satk-fail +sat-full-clauses+))
              ((> (+ (sats nar) n) +sat-arena+) (satk-fail +sat-full-arena+))
              (t (let ((c (sats ncl)) (at (sats nar)))
                   (declare (type u32 c at))
                   (setf (sats cst c) at (sats clen c) n)
                   (dotimes (k n) (setf (sats ar (+ at k)) (sats learnt k)))
                   (setf (sats nar) (+ at n) (sats ncl) (+ c 1))
                   (satk-watch (logxor (sats learnt 0) 1) c)
                   (satk-watch (logxor (sats learnt 1) 1) c))))))
  0)

(defun satk-clause-of (a b c n)
  "the clause of literals A, B and C, the first N of them"
  (declare (type u32 a b c n))
  (setf (sats learnt 0) a (sats learnt 1) b (sats learnt 2) c)
  (satk-clause n))

(defun satk-propagate ()
  "the literals the clauses imply, from QHEAD on: -> a clause they make false + 1, or 0"
  (block propagate
    (loop while (< (sats qhead) (sats ntrail))
          do (let* ((p (sats trail (sats qhead))) (fl (logxor p 1)) (prev 0) (cell (sats whead p)))
               (declare (type u32 p fl prev cell))
               (setf (sats qhead) (+ (sats qhead) 1))
               (loop while (/= cell 0)
                     do (let* ((next (sats wlink cell)) (c (sats wclause cell))
                               (at (sats cst c)) (len (sats clen c)) (moved nil))
                          (declare (type u32 next c at len))
                          (when (= (sats ar at) fl)
                            (setf (sats ar at) (sats ar (+ at 1)) (sats ar (+ at 1)) fl))
                          (if (= (satk-lval (sats ar at)) 1)
                              (setq prev cell)
                              (let ((k 2))
                                (declare (type u32 k))
                                (loop while (and (< k len) (not moved))
                                      do (if (/= (satk-lval (sats ar (+ at k))) 0)
                                             (progn
                                               ;; the clause watches literal K now: the cell leaves P's
                                               ;; list for the end of that literal's
                                               (setf (sats ar (+ at 1)) (sats ar (+ at k)) (sats ar (+ at k)) fl)
                                               (if (= prev 0)
                                                   (setf (sats whead p) next)
                                                   (setf (sats wlink prev) next))
                                               (when (= (sats wtail p) cell) (setf (sats wtail p) prev))
                                               (satk-append (logxor (sats ar (+ at 1)) 1) cell)
                                               (setq moved t))
                                             (setq k (+ k 1))))
                                (unless moved
                                  (setq prev cell)
                                  (if (= (satk-lval (sats ar at)) 0)
                                      (return-from propagate (+ c 1))
                                      (satk-assign (sats ar at) (+ c 1))))))
                          (setq cell next)))))
    0))

(defun satk-backtrack (lev)
  "undo the levels above LEV"
  (declare (type u32 lev))
  (when (> (sats nlev) lev)
    (loop while (> (sats ntrail) (sats tlim lev))
          do (let* ((l (sats trail (- (sats ntrail) 1))) (v (ash l -1)))
               (declare (type u32 l v))
               (setf (sats ntrail) (- (sats ntrail) 1)
                     (sats phase v) (sats as v) (sats as v) +sat-free+)
               (satk-hpush v)))
    (setf (sats qhead) (sats ntrail) (sats nlev) lev))
  0)

(defun satk-analyze (confl)
  "first-UIP learning from clause CONFL: the learnt clause in LEARNT, its asserting literal first
   and a literal of the level to go back to (BT) second -> its length"
  (declare (type u32 confl))
  (let ((path 0) (n 1) (idx (- (sats ntrail) 1)) (p 0) (first t) (c confl) (more t))
    (declare (type u32 path n p c) (type (signed-byte 64) idx))
    (loop while more
          do (let ((at (sats cst c)) (len (sats clen c)))
               (declare (type u32 at len))
               (loop for k from (if first 0 1) below len
                     do (let* ((l (sats ar (+ at k))) (v (ash l -1)))
                          (declare (type u32 l v))
                          (unless (or (= (sats seen v) 1) (= (sats lev v) 0))
                            (setf (sats seen v) 1)
                            (satk-bump v)
                            (if (>= (sats lev v) (sats nlev))
                                (setq path (+ path 1))
                                (setf (sats learnt n) l n (+ n 1))))))
               (loop while (= (sats seen (ash (sats trail idx) -1)) 0) do (setq idx (- idx 1)))
               (setq p (sats trail idx) idx (- idx 1) first nil path (- path 1))
               (let ((r (sats rsn (ash p -1))))
                 (declare (type u32 r))
                 (setf (sats seen (ash p -1)) 0)
                 (if (= path 0)
                     (setq more nil)
                     (when (/= r 0)
                       ;; P first in its reason, which the next turn reads from its second literal on
                       (setq c (- r 1))
                       (let ((rat (sats cst c)))
                         (declare (type u32 rat))
                         (when (/= (sats ar rat) p)
                           (block find
                             (loop for k from 1 below (sats clen c)
                                   do (when (= (sats ar (+ rat k)) p)
                                        (setf (sats ar (+ rat k)) (sats ar rat) (sats ar rat) p)
                                        (return-from find 0)))))))))))
    (setf (sats learnt 0) (logxor p 1) (sats bt) 0)
    (loop for k from 1 below n
          do (let ((v (ash (sats learnt k) -1)))
               (declare (type u32 v))
               (setf (sats seen v) 0)
               (when (> (sats lev v) (sats bt))
                 (let ((x (sats learnt 1)))
                   (declare (type u32 x))
                   (setf (sats bt) (sats lev v) (sats learnt 1) (sats learnt k) (sats learnt k) x)))))
    n))

(defun satk-luby (x)
  "term X of the Luby sequence 1 1 2 1 1 2 4 ..., at most 2^20"
  (declare (type u32 x))
  (let ((size 1) (seq 0))
    (declare (type u32 size seq))
    (loop while (< size (+ x 1)) do (setq seq (+ seq 1) size (+ (* 2 size) 1)))
    (loop while (/= (- size 1) x)
          do (setq size (ash (- size 1) -1) seq (- seq 1) x (mod x size)))
    (ash 1 (min seq 20))))

(defun satk-solve (budget)
  "CDCL on the clauses -> +SAT-SAT+, +SAT-UNSAT+, +SAT-UNKNOWN+ (BUDGET conflicts, 0: no limit)
   or +SAT-FAILED+"
  (declare (type u64 budget))
  (let ((confl 0) (dec 0) (restarts 0) (limit (* 100 (satk-luby 0))) (since 0) (r +sat-unknown+) (more t))
    (declare (type u64 confl dec) (type u32 restarts limit since r))
    (when (= (sats unsat) 1) (setq r +sat-unsat+ more nil))
    (loop while more
          do (let ((c (satk-propagate)))
               (declare (type u32 c))
               (cond ((/= c 0)
                      (setq confl (+ confl 1) since (+ since 1))
                      (if (= (sats nlev) 0)
                          (setq r +sat-unsat+ more nil)
                          (let ((n (satk-analyze (- c 1))))
                            (declare (type u32 n))
                            (satk-backtrack (sats bt))
                            (if (= n 1)
                                (satk-assign (sats learnt 0) 0)
                                (progn
                                  (satk-clause n)
                                  (satk-assign (sats learnt 0) (sats ncl))))
                            (setf (sats inc) (* (sats inc) 1.05d0))
                            (cond ((/= (sats failed) 0) (setq r +sat-failed+ more nil))
                                  ((and (> budget 0) (>= confl budget)) (setq more nil))))))
                     ((>= since limit)
                      (setq since 0 restarts (+ restarts 1) limit (* 100 (satk-luby restarts)))
                      (satk-backtrack 0))
                     (t
                      (let ((v 0) (found nil))
                        (declare (type u32 v))
                        (loop while (and (not found) (> (sats nheap) 0))
                              do (setq v (satk-hpop))
                                 (when (= (sats as v) +sat-free+) (setq found t)))
                        (if (not found)
                            (setq r +sat-sat+ more nil)
                            (progn
                              (setq dec (+ dec 1))
                              (setf (sats tlim (sats nlev)) (sats ntrail) (sats nlev) (+ (sats nlev) 1))
                              (satk-assign (logior (* 2 v) (if (= (sats phase v) 1) 0 1)) 0))))))))
    (setf (sats conflicts) confl (sats decisions) dec)
    r))

(defun satk-cone (goal)
  "the Tseitin clauses of GOAL's cone, its variables on the heap, then GOAL as a unit clause"
  (declare (type u32 goal))
  (let ((top 0))
    (declare (type u32 top))
    (satk-clause-of 1 0 0 1)            ; variable 0 is false
    (setf (sats stack 0) (ash goal -1) (sats in (ash goal -1)) 1 top 1)
    (loop while (> top 0)
          do (setq top (- top 1))
             (let* ((v (sats stack top)) (a (sats f0 v)) (b (sats f1 v)))
               (declare (type u32 v a b))
               (when (/= v 0)
                 (satk-hpush v)
                 (unless (and (= a 0) (= b 0))
                   (let ((o (* 2 v)))
                     (declare (type u32 o))
                     (satk-clause-of (logxor o 1) a 0 2)
                     (satk-clause-of (logxor o 1) b 0 2)
                     (satk-clause-of o (logxor a 1) (logxor b 1) 3))
                   (when (= (sats in (ash a -1)) 0)
                     (setf (sats in (ash a -1)) 1 (sats stack top) (ash a -1) top (+ top 1)))
                   (when (= (sats in (ash b -1)) 0)
                     (setf (sats in (ash b -1)) 1 (sats stack top) (ash b -1) top (+ top 1)))))))
    (satk-clause-of goal 0 0 1)))

(defun satk-start (nv)
  "an empty solver for variables 0 to NV - 1"
  (declare (type u32 nv))
  (setf (sats nv) nv (sats unsat) 0 (sats inc) 1d0 (sats nheap) 0 (sats ntrail) 0 (sats qhead) 0
        (sats nlev) 0 (sats ncl) 0 (sats nar) 0 (sats wnext) 1)
  (dotimes (i nv)
    (setf (sats as i) +sat-free+ (sats lev i) 0 (sats rsn i) 0 (sats phase i) 0 (sats act i) 0d0
          (sats hpos i) 0 (sats seen i) 0 (sats in i) 0
          (sats whead (* 2 i)) 0 (sats wtail (* 2 i)) 0
          (sats whead (+ (* 2 i) 1)) 0 (sats wtail (+ (* 2 i) 1)) 0))
  0)

;;; ---- the entries: what prove.lisp calls ---------------------------------------------------

(defmacro sat-entry (name c-name lambda-list &body body)
  "an entry of the graph, for prove.lisp: ctil lowers it into itself, as satc_C-NAME (core's
   DEFINE-ENGINE-ENTRY), and runs that C in its place"
  `(define-engine-entry satcore ,name ,c-name ,lambda-list ,@body))

(sat-entry aig-reset "reset" ()
  "start an empty graph"
  (satk-reset)
  1)

(sat-entry aig-input "input" ()
  "-> the literal of a new input"
  (when (= (sats started) 0) (satk-reset))
  (* 2 (satk-node-new 0 0)))

(sat-entry aig-and "and" (a b)
  (declare (type u32 a b))
  (if (and (= (satk-lit-ok a) 1) (= (satk-lit-ok b) 1)) (satk-and a b) 0))

(sat-entry aig-or "or" (a b)
  (declare (type u32 a b))
  (if (and (= (satk-lit-ok a) 1) (= (satk-lit-ok b) 1)) (satk-or a b) 0))

(sat-entry aig-xor "xor" (a b)
  (declare (type u32 a b))
  (if (and (= (satk-lit-ok a) 1) (= (satk-lit-ok b) 1)) (satk-xor a b) 0))

(sat-entry aig-mux "mux" (s a b)
  "-> A when S, else B"
  (declare (type u32 s a b))
  (if (and (= (satk-lit-ok s) 1) (= (satk-lit-ok a) 1) (= (satk-lit-ok b) 1)) (satk-mux s a b) 0))

(sat-entry aig-solve "solve" (goal budget)
  "can GOAL be true? -> +SAT-SAT+ (the model is kept), +SAT-UNSAT+, +SAT-UNKNOWN+ (BUDGET conflicts
   spent; 0: no limit) or +SAT-FAILED+"
  (declare (type u32 goal) (type u64 budget))
  (setf (sats conflicts) 0 (sats decisions) 0)
  (cond ((/= (sats failed) 0) +sat-failed+)
        ((= (satk-lit-ok goal) 0) +sat-failed+)
        ((= goal 0) +sat-unsat+)
        (t (satk-start (sats n))
           (satk-cone goal)
           (if (/= (sats failed) 0)
               +sat-failed+
               (let ((r (satk-solve budget)))
                 (declare (type u32 r))
                 (when (= r +sat-sat+)
                   ;; the inputs from the solver, the gates evaluated; then checked against the goal
                   (setf (sats nval) 0 (sats model) 1)
                   (satk-model-to (sats nv))
                   (when (/= (satk-eval goal) 1)
                     (satk-fail +sat-bad-model+)
                     (setq r +sat-failed+)))
                 r)))))

(sat-entry aig-value "value" (l)
  "-> 0 or 1: L in the last model (nodes made after it: their value from their operands, an input's 0)"
  (declare (type u32 l))
  (cond ((= (satk-lit-ok l) 0) 0)
        ((= (sats model) 0) 0)
        (t (when (>= (ash l -1) (sats nval))
             (setf (sats nv) 0)
             (satk-model-to (sats n)))
           (satk-eval l))))

(sat-entry aig-failed "failed" ()
  "0, or why the graph cannot go on until the next AIG-RESET (+SAT-BAD-LITERAL+, +SAT-FULL-...+)"
  (sats failed))

(sat-entry aig-nodes "nodes" () "the nodes of the graph, node 0 included" (sats n))
(sat-entry aig-conflicts "conflicts" () "of the last AIG-SOLVE" (sats conflicts))
(sat-entry aig-decisions "decisions" () "of the last AIG-SOLVE" (sats decisions))

;; the evaluator runs ctil's C of the entries above from here on, when ctil was built from this file
#+ctil (%engine 'satcore)
