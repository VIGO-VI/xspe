;;;; guest-usse.lisp - the USSE's semantics read as lane maps: what both roles (guest and host) match.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A USSE operation whose DEFUSSE body writes a lane map of its sources,
;;;;   (usse-vec-write (fmap (a b) (fmul :f32 :rne a b) (usse-src 2) (usse-src 3)))
;;;; is, read here, a lane body (the core vocabulary, LANE-MAP) over lane
;;;; variables, with the operand forms (USSE-SRC, USSE-SRCC, USSE-SRCN,
;;;; VBW-SRC) as its arguments and the result's lane kind: :f32 for a float
;;;; destination (USSE-VEC-WRITE), :u32 for an integer one (USSE-INT-WRITE),
;;;; :any for a move (USSE-ANY-WRITE, the destination's type). One reading
;;;; for both directions:
;;;;
;;;;   guest  the USSE -> SPIR-V pair covers these bodies with SPIR-V's tiles
;;;;          (ussespv.lisp)
;;;;   host   the USSE host layer makes its tiles of them (usse.lisp): another
;;;;          guest's lane maps, or the presenter's, covered by USSE operations
;;;;
;;;; files.cmake loads this file before the pairs whose guest is the USSE and
;;;; before the USSE host layer.

(in-package :isel)

;; The translation's key and its hash are the guest side's: both roles read them (the SPIR-V pair's
;; module cache, and the Vita machine's own key in guest-gxm.lisp), and a build whose host has no USSE
;; pair must still load the guest. Moved here from ussespvt.lisp, which keeps its export list.
;;; ---- the key: what of the patcher's state changes the code ----------------------------------------

(defstruct (usse-shade-key (:conc-name usk-))
  ;; vertex: the kind each attribute parameter reaches the shader as: 0 floats (the only one done)
  (attr-kind (make-array 16 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (16)))
  ;; each texture unit's SceGxmTextureFormat (what a read gives)
  (tex-format (make-array 16 :element-type '(unsigned-byte 32) :initial-element #x0C000000)
   :type (simple-array (unsigned-byte 32) (16)))
  (harness 0 :type u1)
  ;; the presenter reads a pixel's colour in place (VK_KHR_dynamic_rendering_local_read): a program that reads
  ;; it is translated, else refused (why 33)
  (local-read 0 :type u1)
  ;; the depth transform's form (src/isel/gxmvk.lisp): 0 in the program (z' = zscale z + zoffset w), 1 in the
  ;; viewport's depth range (z as it is, clip z in [-w, w])
  (depth-form 0 :type u1))

(defun usse-key-hash (k)
  (declare (type usse-shade-key k))
  (let ((h #xCBF29CE484222325))
    (declare (type (unsigned-byte 64) h))
    (dotimes (i 16)
      (setq h (wrap 64 (* (logxor h (logior (ash (aref (usk-attr-kind k) i) 32) (aref (usk-tex-format k) i)))
                          #x100000001B3))))
    (wrap 64 (* (logxor h (logior (usk-harness k) (ash (usk-local-read k) 1) (ash (usk-depth-form k) 2)))
                #x100000001B3))))


(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(usse-lane-map usse-lane-map-static usse-static-of usse-lane-kind usse-lane-write usse-lane-leaf-p
            usse-plan-ssa usse-plan-choices))

  (dolist (m '("USSE-SRC" "USSE-SRCC" "USSE-SRCN" "VBW-SRC" "USSE-VEC-WRITE" "USSE-INT-WRITE" "USSE-ANY-WRITE"
               "USSE-PRED-WRITE"))
    (pushnew m *vocabulary-macros* :test #'string=))

  (defparameter *usse-writes* '("USSE-VEC-WRITE" "USSE-INT-WRITE" "USSE-ANY-WRITE" "USSE-PRED-WRITE")
    "the write forms of the bodies")

  (defun usse-lane-fmap (form)
    "FMAP forms as the VMAP they are"
    (cond ((atom form) form)
          ((eq (car form) 'quote) form)
          ((eq (car form) 'fmap) (usse-lane-fmap (macroexpand-1 form)))
          (t (mapcar #'usse-lane-fmap form))))

  (defun usse-lane-leaf-p (x)
    "an operand form of the USSE's bodies"
    (and (consp x) (member (symbol-name (car x)) '("USSE-SRC" "USSE-SRCC" "USSE-SRCN" "VBW-SRC") :test #'string=)))

  (defun usse-write-form-p (x)
    (and (consp x) (symbolp (car x)) (member (symbol-name (car x)) *usse-writes* :test #'string=)))

  (defun usse-lane-write (body)
    "the write form of a body, (USSE-VEC-WRITE v), (USSE-INT-WRITE v), (USSE-ANY-WRITE v) or
     (USSE-PRED-WRITE n c v), wherever it is in BODY, or nil"
    (cond ((atom body) nil)
          ((usse-write-form-p body) body)
          (t (some #'usse-lane-write body))))

  (defun usse-write-value (w)
    "the vec4 a write form writes"
    (car (last w)))

  (defun usse-lane-kind (insn)
    "the lane kind of INSN's result: :f32, :u32, :any (a move: the destination's type), :pred (a 0 or 1 lane
     into a predicate register), or nil when it writes no lane map"
    (let ((w (usse-lane-write (insn-body insn))))
      (and w (let ((n (symbol-name (car w))))
               (cond ((string= n "USSE-VEC-WRITE") :f32) ((string= n "USSE-ANY-WRITE") :any)
                     ((string= n "USSE-PRED-WRITE") :pred) (t :u32))))))

  ;; A decoded operand's type (USSE-OPS's slot K) is fixed for each word: the decode reads only the word.
  ;; So, when one word is translated, it is a static leaf as a field is (the maintainer chose, round 3 a).
  (defparameter *usse-static-leaves*
    (loop for k below 6 collect (canon `(aref (isa.usse::uo-type (isa.usse::usse-ops isa.usse::cpu)) ,k)))
    "the forms of the decoded operand state that one word fixes")

  (defun usse-insn-fields (insn)
    (mapcar (lambda (f) (cons (first f) (third f))) (insn-fields insn)))

  ;; The decoded types are not free: the decode gives them from the fields (VTST's sources are floats for
  ;; ALU select 0 only). The relation comes from the decode itself, run at build time (the maintainer
  ;; chose (a3)): the rows of LANE-TILINGS' STATIC-OF. Enumerated are the fields the tests read and the
  ;; fields a type they read depends on (a field whose change changes the type, as USSE-ENCODE finds a
  ;; goal's fields); the other fields take the values of a few base words the decode accepts. A word the
  ;; decode refuses is no row: the translator refuses it before its plan.
  (defparameter *usse-row-bits* 14 "at most this many bits of fields enumerated, else no rows (any assignment)")
  (defparameter *usse-row-bases* 4 "how many base words")

  (defun usse-row-word (base fields n)
    "BASE with the values N gives FIELDS (the first field in the low bits)"
    (let ((w base))
      (dolist (f fields w)
        (setq w (dpb (ldb (byte (third f) 0) n) (byte (third f) (second f)) w)
              n (ash n (- (third f)))))))

  (defun usse-row-decode (w)
    "the decoded types of word W, or nil when the decode refuses it"
    (let ((o (isa.usse::usse-enc-decode w)))
      (and (= (isa.usse:usse-exc isa.usse::*usse-enc-cpu*) 0) (copy-seq (isa.usse:uo-type o)))))

  (defun usse-row-bases (insn fields)
    "up to *USSE-ROW-BASES* words of INSN (each with values of FIELDS the decode accepts), the others' fields
     from a fixed pseudo-random sequence"
    (let ((all (isa.usse::usse-enc-fields insn)) (seed 7) (out nil)
          (bits (reduce #'+ (mapcar #'third fields))))
      (flet ((rnd64 () (let ((r 0))
                         (dotimes (i 3 (ldb (byte 64 0) r))
                           (setq seed (mod (+ (* seed 1103515245) 12345) 2147483648) r (logior (ash r 31) seed))))))
        (dotimes (k 64 (nreverse out))
          (let ((w (insn-match insn)) (r (case k (0 0) (1 (ldb (byte 64 0) -1)) (t (rnd64)))))
            (dolist (f all) (setq w (dpb (ldb (byte (third f) (second f)) r) (byte (third f) (second f)) w)))
            (dotimes (i 16)
              (let ((v (usse-row-word w fields (if (< i 2) (* i (1- (ash 1 bits))) (ldb (byte bits 0) (rnd64))))))
                (when (usse-row-decode v) (push v out) (return))))
            (when (>= (length out) *usse-row-bases*) (return (nreverse out))))))))

  (defun usse-static-rows (insn atoms)
    "-> the values of ATOMS (INSN's field names, *USSE-STATIC-LEAVES*) that the decode of INSN's words
     gives, a list of rows (lists in ATOMS' order), or nil (too many fields: any assignment)"
    (let* ((all (isa.usse::usse-enc-fields insn))
           (named (mapcar (lambda (a) (find a all :key #'first)) (remove-if-not #'symbolp atoms)))
           (slots (loop for a in atoms unless (symbolp a) collect (position a *usse-static-leaves* :test #'equal)))
           (rows nil))
      (unless (member nil named)
        (let* ((bases (usse-row-bases insn named))
               (nbits (reduce #'+ (mapcar #'third named)))
               ;; words to find the dependencies from: each base with values of the named fields it accepts
               (probes (let ((seed 11) (out nil))
                         (dolist (b bases out)
                           (dotimes (i 64)
                             (setq seed (mod (+ (* seed 1103515245) 12345) 2147483648))
                             (let ((w (usse-row-word b named (ldb (byte nbits 0) (logxor seed (ash seed -16))))))
                               (when (usse-row-decode w) (pushnew w out)))))))
               ;; the fields a type read depends on: those whose change changes it in a probe
               (deps (remove-if-not
                      (lambda (f)
                        (and (not (member f named))
                             (some (lambda (w)
                                     (let ((ty (usse-row-decode w)))
                                       (some (lambda (v)
                                               (let ((ty2 (usse-row-decode (dpb v (byte (third f) (second f)) w))))
                                                 (and ty ty2 (notevery (lambda (k) (eql (aref ty k) (aref ty2 k))) slots))))
                                             (list (logxor (ldb (byte (third f) (second f)) w) 1)
                                                   (logxor (ldb (byte (third f) (second f)) w) (1- (ash 1 (third f))))))))
                                   probes)))
                      all))
               (fields (append named deps))
               (bits (reduce #'+ (mapcar #'third fields))))
          (when (and bases (<= bits *usse-row-bits*))
            (dolist (base bases)
              (dotimes (n (ash 1 bits))
                (let* ((w (usse-row-word base fields n)) (ty (usse-row-decode w)))
                  (when ty
                    (pushnew (mapcar (lambda (a)
                                       (if (symbolp a)
                                           (let ((f (find a all :key #'first))) (ldb (byte (third f) (second f)) w))
                                           (aref ty (position a *usse-static-leaves* :test #'equal))))
                                     atoms)
                             rows :test #'equal))))))))
      (nreverse rows)))

  (defun usse-static-of (insn)
    "-> INSN's fields, the static leaves and the rows of the atoms (LANE-TILINGS' STATIC-OF)"
    (values (usse-insn-fields insn) *usse-static-leaves* (lambda (atoms) (usse-static-rows insn atoms))))

  (defun usse-write-path (body)
    "-> the write form of BODY and the static tests on the way to it (each true there), the variables of
     the LET and LET* forms on the way replaced by their static values; nil when it is under a static
     choice this reader does not take apart (CASE, COND), or when a test on the way names a variable bound
     to what is not static. A test that is not static is the operand decode's (an OPS- form's result,
     which the translator runs first and refuses on): it is not a choice of the lane body"
    (let ((found nil) (conds nil))
      (labels ((sub (x env) (let ((known (remove-if-not #'cdr env))) (if known (sublis known x) x)))
               (bound-p (x env) (some (lambda (e) (and (null (cdr e)) (mentions-p x (list (car e))))) env))
               (walk (x path env)
                 (cond ((or found (atom x)) nil)
                       ((eq (car x) 'quote) nil)
                       ((usse-write-form-p x)
                        (setq found (sub x env) conds (reverse path)))
                       ((member (car x) '(let let*))
                        (let ((env env))
                          (dolist (b (second x))
                            (let* ((v (and (consp b) (sub (second b) env))) (name (if (consp b) (first b) b)))
                              (walk v path env)
                              ;; a value that is not static stays a variable (nil: not known)
                              (push (cons name (and v (static-p v) v)) env)))
                          (dolist (f (cddr x)) (walk f path env))
                          (when (and found (bound-p found env)) (setq found :unknown))))
                       ((member (car x) '(if when unless))
                        (let ((test (sub (second x) env)))
                          (walk test path env)
                          (if (and (static-p test) (not (bound-p test env)))
                              (let ((yes (if (eq (car x) 'unless) `(not ,test) test))
                                    (no (if (eq (car x) 'unless) test `(not ,test))))
                                (dolist (f (if (eq (car x) 'if) (list (third x)) (cddr x))) (walk f (cons yes path) env))
                                (when (eq (car x) 'if) (walk (fourth x) (cons no path) env)))
                              (dolist (f (cddr x)) (walk f path env)))))
                       ((member (car x) '(case cond ecase typecase))
                        (when (usse-lane-write x) (setq found :unknown)))
                       (t (dolist (f x) (walk f path env))))))
        (walk body nil nil)
        (if (or (null found) (eq found :unknown)) nil (values found conds)))))

  (defun usse-lane-map (insn &key static)
    "-> lane params, the lane body, the source forms of INSN's write, or nil (LANE-MAP of its write);
     STATIC: for a pair that translates one word (its fields and *USSE-STATIC-LEAVES* stay in the body,
     static), with a fourth value, the static tests on the way to the write. Without STATIC (the host
     role's tiles): nil for a body that reads the decode's state or whose write is under a static test"
    (multiple-value-bind (w conds)
        (let ((*field-widths* (usse-insn-fields insn)) (*static-leaves* *usse-static-leaves*))
          (usse-write-path (insn-body insn)))
      (when (and w (or static (and (null conds) (not (mentions-p (canon (usse-write-value w)) '(isa.usse::cpu))))))
        (multiple-value-bind (params body args)
            (lane-map (canon (usse-lane-fmap (usse-write-value w))) (usse-insn-fields insn)
                      :operand-p #'usse-lane-leaf-p :static static)
          (and params (values params body args (mapcar #'canon conds)))))))

  (defun usse-plan-ssa (plan)
    "PLAN as SSA, a step that appears again its first variable; a static choice a step (%n :static test
     ssa-a ssa-b), each branch its own SSA (nil: no plan)"
    (let ((out nil) (n 0) (seen nil))
      (labels ((emit (p)
                 (cond ((eq (car p) :leaf) (second p))
                       ((cdr (assoc p seen :test #'equal)))
                       ((eq (car p) :static)
                        (let ((v (intern (format nil "%~D" (incf n)) :isel)))
                          (push (list v :static (second p) (and (third p) (usse-plan-ssa (third p)))
                                      (and (fourth p) (usse-plan-ssa (fourth p))))
                                out)
                          v))
                       (t (let ((args (mapcar #'emit (cddddr p))) (v (intern (format nil "%~D" (incf n)) :isel)))
                            (push (list* v (second p) args) out)
                            (push (cons p v) seen)
                            v)))))
        (if (eq (car plan) :leaf)
            (list (list :leaf (second plan)))
            (progn (emit plan) (nreverse out))))))

  (defun usse-word-bindings (insn)
    "the fields of INSN from the word (INSN), and the scratch invocation (CPU), as its body names them"
    (append (list (list 'isa.usse::cpu 'cpu) (list 'isa.usse::insn 'insn))
            (mapcar (lambda (f) (list (first f) `(ldb (byte ,(third f) ,(second f)) insn))) (insn-fields insn))))

  (defun usse-plan-choices (plan &optional planned)
    "the number of PLAN's static choices' outcomes (PLANNED: those with a plan); PLAN shares its steps, so
     each step is counted once (a table for each of PLANNED's values)"
    (let ((memos (list (make-hash-table :test 'eq) (make-hash-table :test 'eq))))
      (labels ((count-of (p planned)
                 (multiple-value-bind (hit found) (gethash p (if planned (first memos) (second memos)))
                   (if found
                       hit
                       (let ((v (cond ((null p) (if planned 0 1))
                                      ((eq (car p) :leaf) 0)
                                      ((eq (car p) :static)
                                       (flet ((n (b) (if (and b (zerop (count-of b nil))) 1 (count-of b planned))))
                                         (+ (n (third p)) (n (fourth p)))))
                                      (t (reduce #'+ (mapcar (lambda (s) (count-of s planned)) (cddddr p)))))))
                         (when (consp p) (setf (gethash p (if planned (first memos) (second memos))) v))
                         v)))))
        (count-of plan planned))))

  (defun usse-lane-map-static (insn)
    (usse-lane-map insn :static t)))

;;; ---- the AIR host's lane cover and emitter ------------------------------------------------
;;; The AIR host layer is loaded only in builds with AIR as a host, so these definitions exist only
;;; there. The USSE -> SPIR-V pair (ussespv.lisp) loads this file without them.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (when (fboundp 'air-int-tiles)
    (export '(usseair-word-tiles usseair-plans print-usseair-plans usseair-plan-value))

    (defun usseair-const-p (expr)
      "a constant leaf: an integer, or (one word translated) a static form, computed then"
      (or (integerp expr) (and *static-p* (consp expr) (static-p expr))))

    (defvar *usseair-word-tiles* nil)

    (defun usseair-word-tiles ()
      "the tiles of a lane of words the builder can write: the AIR integer and float sets, and the
       bitcasts between a float lane and its bits (a move's and a test's float comparisons read the
       word's bits as a float)"
      (or *usseair-word-tiles*
          (setq *usseair-word-tiles*
                (append (remove-if-not (lambda (tile) (assoc (getf tile :op) *air-emit-ops* :test #'equal))
                                       (air-int-tiles))
                        (remove-if-not (lambda (tile) (assoc (getf tile :op) *air-emit-ops* :test #'equal))
                                       (air-float-tiles *air-fenv*))
                        (list (list :op "bitcast" :rkind :u32 :params '(b) :okinds '(:f32) :body 'b)
                              (list :op "bitcast" :rkind :f32 :params '(b) :okinds '(:u32) :body 'b))))))

    (defun usseair-int-host ()
      "the host table of a lane of words (an integer result, a move, a test's 0 or 1): USSEAIR-WORD-TILES,
       the sources words"
      (list :tiles #'usseair-word-tiles
            :leaf-p (lambda (expr kind leaves)
                      (or (and (eq kind :u32) (member expr leaves))
                          (and (member kind '(:u32 :f32)) (usseair-const-p expr))))
            :cost #'air-tile-cost :operand #'gpu-operand-value :emitter #'air-emit-step))

    (defun usseair-float-host ()
      "the host table of a float lane: the float tiles, the sources floats"
      (list :tiles (lambda () (air-float-tiles *air-fenv*))
            :leaf-p (lambda (expr kind leaves)
                      (and (eq kind :f32) (or (member expr leaves) (usseair-const-p expr))))
            :cost #'air-tile-cost :operand #'gpu-operand-value :emitter #'air-emit-step))

    (defvar *usseair-plans* nil)
    (defvar *usseair-uncovered* nil "the operations no tile covers, written by hand or refused")

    (defun usseair-lane-class (insn)
      (case (usse-lane-kind insn) (:f32 :f32) ((:u32 :any :pred) :u32) (t nil)))

    (defun usseair-plans ()
      "for each USSE operation: (name kind cost ssa sources plan) with the SSA plan over lane leaves
       (static choices on the word's fields and decoded types), or cost nil"
      (or *usseair-plans*
          (let* ((insns (isa-insn-list 'isa.usse::usse))
                 (fl (remove-if-not (lambda (i) (eq (usseair-lane-class i) :f32)) insns))
                 (in (remove-if-not (lambda (i) (eq (usseair-lane-class i) :u32)) insns))
                 (ts (append (lane-tilings fl #'usse-lane-map-static (usseair-float-host) :f32 :static-of #'usse-static-of)
                             (lane-tilings in #'usse-lane-map-static (usseair-int-host) :u32 :static-of #'usse-static-of))))
            (setq *usseair-uncovered* nil
                  *usseair-plans*
                  (mapcar (lambda (insn)
                            (let ((x (assoc insn ts)))
                              (if (and x (second x))
                                  (destructuring-bind (i cost plan params sources) x
                                    (declare (ignore i))
                                    (list (insn-name insn) (usse-lane-kind insn) cost (plan-ssa-kinds plan)
                                          (mapcar #'cons params sources) plan))
                                  (progn (push (insn-name insn) *usseair-uncovered*)
                                         (list (insn-name insn) (usse-lane-kind insn) nil nil nil nil)))))
                          insns)))))

    (defun print-usseair-plans ()
      (let ((ps (usseair-plans)) (*print-pretty* nil))
        (dolist (p ps)
          (when (and (third p) (> (usse-plan-choices (sixth p)) 8))
            ;; many choices (a test's operation and comparison): their count, the test checks each plan
            (format t "~(~A~) ~(~A~) [~D] ~D static choices, ~D with a plan~%" (first p) (second p) (third p)
                    (usse-plan-choices (sixth p)) (usse-plan-choices (sixth p) t)))
          (when (and (third p) (<= (usse-plan-choices (sixth p)) 8))
            (format t "~(~A~) ~(~A~) [~D]~{ ~S~}~%" (first p) (second p) (third p)
                    (sublis (mapcar (lambda (s) (cons (car s) (list* (intern (string-downcase (symbol-name (car (cdr s)))) :keyword)
                                                                     (cddr s))))
                                    (fifth p))
                            (fourth p)))))
        (format t "usse -> air: ~D operations, ~D covered by AIR operations; by hand or refused:~{ ~(~A~)~}~%"
                (length ps) (count-if #'third ps) (mapcar #'first (remove-if #'third ps)))))

    (defun usseair-plan-value (plan bindings)
      "PLAN's value on BINDINGS; see AIR-PLAN-VALUE"
      (air-plan-value plan bindings))

    (defun usseair-source (p)
      "the function AIR-EMIT-PLAN-FORM calls for P's plan leaves: the instruction's source SLOT the
       leaf names, as (AREF SOURCES slot), or a static leaf evaluated as a constant vector; 0 for a
       leaf that is not a source. A pair cannot pass a function value, so the same plans are emitted
       again over an array indexed by slot (1..3). VBW-SRC is the translator's computed second
       operand, carried in slot 3."
      (let ((pairs (fifth p)))
        (lambda (leaf)
          (let ((found nil) (matched nil))
            (dolist (pair pairs)
              (when (eq (car pair) leaf)
                (setq matched t)
                (let ((form (cdr pair)))
                  ;; (USSE-SRC n), (USSE-SRCC n) and (USSE-SRCN n) name slot n
                  (cond ((and (consp form) (integerp (second form)))
                         (setq found (second form)))
                        ((and (symbolp form) (string= (symbol-name form) "VBW-SRC"))
                         (setq found 3))
                        ((and (consp form) (symbolp (car form))
                              (string= (symbol-name (car form)) "VBW-SRC"))
                         (setq found 3))))))
            (cond
              (found `(aref sources ,found))
              (matched 0)
              (t
               ;; a static plan leaf (VTSTMSK's USSE-TEST-ONES): its word at translation time
               (let ((vec `(let ((w (ldb (byte 32 0) ,leaf)))
                             ,(air-v4-splat-form :u32 'w))))
                 (if (eq (second p) :f32)
                     (air-bitcast-form :f32 4 vec)
                     vec))))))))

    (defmacro define-usseair-emitter ()
      (let ((cases nil) (arrays nil))
        (dolist (p (usseair-plans))
          (let* ((name (first p))
                 (ssa (fourth p))
                 (insn (find-insn 'isa.usse::usse name))
                 (word (usse-word-bindings insn)))
            (when ssa
              (push `(,name (let ,word
                              (declare (ignorable ,@(mapcar #'first word) sh leaf))
                              ,(air-emit-plan-form ssa)))
                    cases)
              ;; an operation is named by a symbol, which has no runtime form, so this case is keyed by
              ;; the instruction index an instruction decodes to (USSE-DECODE)
              (push `(,(insn-index insn) (let ,word
                                           (declare (ignorable ,@(mapcar #'first word) sh sources))
                                           ,(air-emit-plan-form ssa (usseair-source p))))
                    arrays))))
        `(progn
           (defun usseair-plan (sh op leaf cpu insn)
             (declare (ignorable cpu insn))
             (case op ,@(nreverse cases) (otherwise 0)))
           ;; the same plans with the operands in a typed array, for a translator that runs in the
           ;; emitted kit, where a function value has no representation
           (defun usseair-plan-src (sh k sources cpu insn)
             (declare (type u32 k) (ignorable cpu insn))
             (case k ,@(nreverse arrays) (otherwise 0))))))

    (define-usseair-emitter)))

;;; ---- the AIR program translator ---------------------------------------------------------
;;; Defined only when the AIR host translator layer is loaded; non-AIR pairs do not see it.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (when (fboundp 'air-make-shader)
    ;;;; guest-usse.lisp - USSE programs onto AIR: a program's instructions, from the plans usseair made.
    ;;;; SPDX-License-Identifier: GPL-3.0-or-later
    ;;;;
    ;;;; A PAIR's translator: a draw translates a GXP program when it runs, so this is run-time code in
    ;;;; the static subset (no conses, no closures, fixed arrays, and a refusal counted as an integer).
    ;;;; The plans are guest-usse.lisp's, emitted over an operands array by USSEAIR-PLAN-SRC because an
    ;;;; emitted kit has no function value.
    ;;;;
    ;;;; The bank is words, as the ISA's own interpreter keeps it: an f32 destination word holds one
    ;;;; component (USSE-PACKED-COUNT of f32 is 1), so a plan's four-lane value is written one extracted
    ;;;; lane per word, and a source register is assembled from its words. Measured on the four words of
    ;;;; tests/sys/vita/gxm.s's vertex program: O0 = x, O1 = y, O2 = z, O3 = w, one word each.
    ;;;;
    ;;;; This slice translates the copy (VMOV), whose plan is the source, the literal (LIMM), whose
    ;;;; value is the word's own bits because the cover has no operation for it, the float arithmetic
    ;;;; operations whose COVER plans exist (VMAD2, VMAD, V32NMAD and V16NMAD add, multiply, fraction,
    ;;;; minimum and maximum, and VCOMP rcp, rsq, log and exp), the cross-lane dot products
    ;;;; (V32NMAD-DOT, V16NMAD-DOT, VDP), the derivative NMADs (V32NMAD/V16NMAD DSX and DSY),
    ;;;; the dual ALU (VDUAL), the packs and conversions (VPCK), SOP2, SOP2M and SOP3's colour
    ;;;; operations, I8MAD and I8MAD2, the no-op forms PHAS, NOP and SPEC, the repeat
    ;;;; increment controls SMLSI and SMBO, the fragment discard KILL and depth fence DEPTHF,
    ;;;; the unconditional branch BR, the texture sample SMP, the data buffer VLDST, the bitwise
    ;;;; VBW operations, the integer multiply-adds the cover plans, the conditional move (VMOVC),
    ;;;; and the tests VTST and VTSTMSK.
    ;;;; A source reads its swizzle, constants, immediate, internal register, packed integer type, and
    ;;;; absolute and negated modifiers. A guard predicate is refused by index; a repeat emits each
    ;;;; repeat in turn with its SMLSI or SMBO offset; VTST's predicate bits are kept in P0-P3 and
    ;;;; exported by the harness.
    ;;;; *USSEAIR-HARNESS* selects the differential test harness:
    ;;;; a compute kernel whose storage buffer carries PA and SA words in and the output banks out. A
    ;;;; vertex program exports the clip position from the OUT bank's first four
    ;;;; words; a fragment exports its colour from the parameter bank at the GXP header's output
    ;;;; register, as the SPIR-V pair does (bank PA, or O with NATIVECOLOR, which this slice refuses).
    ;;;; A fragment whose GXP flags say it reads its pixel's colour (bit 7) starts with the colour
    ;;;; target 0 input in the OUT bank's first four words, as ux-fragment-color-in does for SPIR-V.

    (eval-when (:compile-toplevel :load-toplevel :execute)
      (export '(usseair-program *usseair-steps* *usseair-refused* *usseair-refused-at*
                *usseair-why* *usseair-out* *usseair-bank* *usseair-harness* +usseair-vmov+
                usseair-clear-textures usseair-bind-texture)))

    ;; the instructions this slice translates, by the index USSE-DECODE returns
    (define-build-constant +usseair-vmov+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmov)))
    (define-build-constant +usseair-limm+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::limm)))
    (define-build-constant +usseair-vmad2+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmad2)))
    (define-build-constant +usseair-vmad+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmad)))
    (define-build-constant +usseair-vdual+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vdual)))
    (define-build-constant +usseair-vpck+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vpck)))
    (define-build-constant +usseair-sop2+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::sop2)))
    (define-build-constant +usseair-sop2m+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::sop2m)))
    (define-build-constant +usseair-sop3+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::sop3)))
    (define-build-constant +usseair-i8mad+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i8mad)))
    (define-build-constant +usseair-i8mad2+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i8mad2)))
    (define-build-constant +usseair-phas+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::phas)))
    (define-build-constant +usseair-nop+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::nop)))
    (define-build-constant +usseair-spec+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::spec)))
    (define-build-constant +usseair-smlsi+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::smlsi)))
    (define-build-constant +usseair-smbo+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::smbo)))
    (define-build-constant +usseair-kill+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::kill)))
    (define-build-constant +usseair-depthf+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::depthf)))
    (define-build-constant +usseair-br+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::br)))
    (define-build-constant +usseair-smp+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::smp)))
    (define-build-constant +usseair-vldst+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vldst)))
    (define-build-constant +usseair-nmad-mul+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-mul)))
    (define-build-constant +usseair-nmad-add+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-add)))
    (define-build-constant +usseair-nmad-frc+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-frc)))
    (define-build-constant +usseair-nmad-min+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-min)))
    (define-build-constant +usseair-nmad-max+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-max)))
    (define-build-constant +usseair-nmad-dsx+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-dsx)))
    (define-build-constant +usseair-nmad-dsy+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-dsy)))
    (define-build-constant +usseair-nmad-dot+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v32nmad-dot)))
    (define-build-constant +usseair-vdp+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vdp)))
    (define-build-constant +usseair-nmad16-mul+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-mul)))
    (define-build-constant +usseair-nmad16-add+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-add)))
    (define-build-constant +usseair-nmad16-frc+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-frc)))
    (define-build-constant +usseair-nmad16-min+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-min)))
    (define-build-constant +usseair-nmad16-max+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-max)))
    (define-build-constant +usseair-nmad16-dsx+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-dsx)))
    (define-build-constant +usseair-nmad16-dsy+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-dsy)))
    (define-build-constant +usseair-nmad16-dot+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::v16nmad-dot)))
    (define-build-constant +usseair-vcomp-rcp+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-rcp)))
    (define-build-constant +usseair-vcomp-rsq+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-rsq)))
    (define-build-constant +usseair-vcomp-log+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-log)))
    (define-build-constant +usseair-vcomp-exp+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vcomp-exp)))
    (define-build-constant +usseair-vbw-and+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-and)))
    (define-build-constant +usseair-vbw-or+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-or)))
    (define-build-constant +usseair-vbw-xor+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-xor)))
    (define-build-constant +usseair-vbw-shl+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-shl)))
    (define-build-constant +usseair-vbw-rol+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-rol)))
    (define-build-constant +usseair-vbw-rol16+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-rol16)))
    (define-build-constant +usseair-vbw-shr+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-shr)))
    (define-build-constant +usseair-vbw-asr+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vbw-asr)))
    (define-build-constant +usseair-i16mad+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i16mad)))
    (define-build-constant +usseair-i32mad+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i32mad)))
    (define-build-constant +usseair-i32mad2+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i32mad2)))
    (define-build-constant +usseair-i32mad2-sn+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::i32mad2-sn)))
    (define-build-constant +usseair-vmovc+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vmovc)))
    (define-build-constant +usseair-vtst+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vtst)))
    (define-build-constant +usseair-vtstmsk+ (insn-index (find-insn 'isa.usse::usse 'isa.usse::vtstmsk)))
    (define-build-constant +usseair-vtst-chan+
      (second (assoc 'isa.usse::chan (insn-fields (find-insn 'isa.usse::usse 'isa.usse::vtst)))))
    (define-build-constant +usseair-vtst-pdst+
      (second (assoc 'isa.usse::pdst-n (insn-fields (find-insn 'isa.usse::usse 'isa.usse::vtst)))))
    (defun usseair-v16nmad-p (k)
      "1 when K is one of the V16NMAD instructions in this slice"
      (declare (type s32 k))
      (if (or (= k +usseair-nmad16-mul+) (= k +usseair-nmad16-add+) (= k +usseair-nmad16-frc+)
              (= k +usseair-nmad16-min+) (= k +usseair-nmad16-max+))
          1 0))
    (defun usseair-arith-p (k)
      "1 when K is one of the float arithmetic instructions in this slice"
      (declare (type s32 k))
      (if (or (= k +usseair-vmad2+) (= k +usseair-vmad+)
              (= k +usseair-nmad-mul+) (= k +usseair-nmad-add+) (= k +usseair-nmad-frc+)
              (= k +usseair-nmad-min+) (= k +usseair-nmad-max+)
              (= (usseair-v16nmad-p k) 1))
          1 0))
    (defun usseair-v16nmad-ds-p (k)
      "1 when K is one of the V16NMAD derivative forms"
      (declare (type s32 k))
      (if (or (= k +usseair-nmad16-dsx+) (= k +usseair-nmad16-dsy+)) 1 0))
    (defun usseair-derivative-p (k)
      "1 when K is one of the derivative NMAD forms"
      (declare (type s32 k))
      (if (or (= k +usseair-nmad-dsx+) (= k +usseair-nmad-dsy+)
              (= (usseair-v16nmad-ds-p k) 1))
          1 0))
    (defun usseair-dot-p (k)
      "1 when K is one of the cross-lane dot-product instructions in this slice"
      (declare (type s32 k))
      (if (or (= k +usseair-nmad-dot+) (= k +usseair-nmad16-dot+) (= k +usseair-vdp+)) 1 0))
    (defun usseair-op-class (k)
      "the translator class of instruction index K: 0 not in the slice, 1 VMOV, 2 float arithmetic, 3 VCOMP,
       4 VBW, 5 VMOVC, 6 I16MAD/I32MAD (SRCN), 7 I32MAD2/I32MAD2-SN (SRC), 8 VTSTMSK, 9 VTST,
       10 dot product (V32NMAD-DOT, V16NMAD-DOT, VDP), 11 VDUAL, 12 derivative, 13 VPCK,
       14 SOP2, 15 SOP2M, 16 SOP3, 17 I8MAD, 18 I8MAD2, 19 PHAS, 20 NOP, 21 SPEC, 22 SMLSI, 23 SMBO,
       24 KILL, 25 DEPTHF, 26 BR, 27 SMP, 28 VLDST"
      (declare (type s32 k))
      (cond ((= k +usseair-vmov+) 1)
            ((= (usseair-arith-p k) 1) 2)
            ((or (= k +usseair-vcomp-rcp+) (= k +usseair-vcomp-rsq+)
                 (= k +usseair-vcomp-log+) (= k +usseair-vcomp-exp+)) 3)
            ((or (= k +usseair-vbw-and+) (= k +usseair-vbw-or+) (= k +usseair-vbw-xor+)
                 (= k +usseair-vbw-shl+) (= k +usseair-vbw-rol+) (= k +usseair-vbw-rol16+)
                 (= k +usseair-vbw-shr+) (= k +usseair-vbw-asr+)) 4)
            ((= k +usseair-vmovc+) 5)
            ((or (= k +usseair-i16mad+) (= k +usseair-i32mad+)) 6)
            ((or (= k +usseair-i32mad2+) (= k +usseair-i32mad2-sn+)) 7)
            ((= k +usseair-vtstmsk+) 8)
            ((= k +usseair-vtst+) 9)
            ((= (usseair-dot-p k) 1) 10)
            ((= k +usseair-vdual+) 11)
            ((= (usseair-derivative-p k) 1) 12)
            ((= k +usseair-vpck+) 13)
            ((= k +usseair-sop2+) 14)
            ((= k +usseair-sop2m+) 15)
            ((= k +usseair-sop3+) 16)
            ((= k +usseair-i8mad+) 17)
            ((= k +usseair-i8mad2+) 18)
            ((= k +usseair-phas+) 19)
            ((= k +usseair-nop+) 20)
            ((= k +usseair-spec+) 21)
            ((= k +usseair-smlsi+) 22)
            ((= k +usseair-smbo+) 23)
            ((= k +usseair-kill+) 24)
            ((= k +usseair-depthf+) 25)
            ((= k +usseair-br+) 26)
            ((= k +usseair-smp+) 27)
            ((= k +usseair-vldst+) 28)
            (t 0)))

    ;;; ---- the banks: one AIR id per 32-bit word, sixteen banks of 256 ------------------------------
    (defparameter *usseair-bank* (make-array 4096 :element-type 'u32 :initial-element 0))
    (defparameter *usseair-cpu* (isa.usse:make-usse) "the scratch invocation the operand decode fills")
    (defparameter *usseair-src* (make-array 4 :element-type 'u32 :initial-element 0)
      "the instruction's source slots, by slot number")
    (defparameter *usseair-pred* (make-array 4 :element-type 'u32 :initial-element 0)
      "the predicate registers P0-P3 as scalar i32 AIR ids; 0 means the constant zero")
    (defparameter *usseair-inc* (make-array 68 :element-type 'u32 :initial-element 0)
      "the SMLSI and SMBO repeat increments across the program")
    (defparameter *usseair-num* (make-array 12 :element-type 'u32 :initial-element 0)
      "the instruction's effective register numbers for its slots")
    (defparameter *usseair-out* 0 "the exported clip position, a v4f32 id")
    (defvar *usseair-steps* 0 "the instructions translated")
    (defvar *usseair-refused* 0 "the instructions refused")
    (defvar *usseair-refused-at* 0 "the pcs of the last refusal")
    (defvar *usseair-why* 0 "why the program stopped: 1 no word, 2 an instruction not taken, 3 no plan, 4 a bank, 5 no export")
    (defvar *usseair-harness* 0 "1: translate as the differential compute harness over the storage buffer")
    (defvar *usseair-killed* 0 "1: the harness invocation met KILL and stops")
    (defvar *usseair-depth* 0 "the last DEPTHF f32 AIR id")
    (defvar *usseair-depth-written* 0 "1: the program wrote its depth")
    (defvar *usseair-depth-index* 0 "the interface output index of the depth")
    (defvar *usseair-branched* 0 "1: the instruction branches")
    (defvar *usseair-branch-offset* 0 "the branch's signed offset")
    (defvar *usseair-data-buf* 0 "the AIR parameter handle of the VLDST data buffer")
    (defparameter *usseair-dep* (make-array 256 :element-type 'u32 :initial-element 0)
      "the dependent sampler slots: 0 none, otherwise the texture unit plus one")
    (defparameter *usseair-tex-format* (make-array 16 :element-type 'u32 :initial-element #x0C000000)
      "the texture format of each unit, U8U8U8U8 by default")

    (defun usseair-clear-textures ()
      "forget all bound dependent samplers and reset the texture formats"
      (dotimes (i 256) (setf (aref *usseair-dep* i) 0))
      (dotimes (i 16) (setf (aref *usseair-tex-format* i) #x0C000000))
      nil)

    (defun usseair-bind-texture (slot unit format)
      "bind dependent sampler SLOT to texture UNIT with SceGxmTextureFormat FORMAT"
      (declare (type u32 slot unit format))
      (when (and (< slot 256) (< unit 16))
        (setf (aref *usseair-dep* slot) (+ unit 1)
              (aref *usseair-tex-format* unit) format))
      nil)

    (defun usseair-inc-reset ()
      "start the repeat increments as USSE-OPS-RESET-REPEATS does"
      (dotimes (w 4)
        (dotimes (i 17)
          (setf (aref *usseair-inc* (+ (* 17 w) i)) i)))
      nil)

    (defun usseair-inc-restore (o)
      "copy the program's repeat increments into O before an instruction executes"
      (declare (type isa.usse::usse-ops o))
      (dotimes (i 68)
        (setf (aref (isa.usse::uo-inc o) i) (aref *usseair-inc* i)))
      nil)

    (defun usseair-dep-restore (cpu)
      "copy the bound dependent sampler slots into CPU before an instruction executes"
      (declare (type isa.usse:usse cpu))
      (dotimes (i 256)
        (setf (aref (isa.usse:usse-dependent cpu) i) (aref *usseair-dep* i)))
      nil)

    (defun usseair-inc-save (o)
      "save O's repeat increments after an instruction executes"
      (declare (type isa.usse::usse-ops o))
      (dotimes (i 68)
        (setf (aref *usseair-inc* i) (aref (isa.usse::uo-inc o) i)))
      nil)

    (defun usseair-nums (o r skip-shift)
      "set *USSEAIR-NUM* from O's slots at repeat R, adding each slot's repeat offset unless SKIP-SHIFT"
      (declare (type isa.usse::usse-ops o) (type u32 r skip-shift))
      (dotimes (i 12)
        (setf (aref *usseair-num* i) (aref (isa.usse::uo-num o) i)))
      (when (= skip-shift 0)
        (dotimes (i 4)
          (let ((bank (aref (isa.usse::uo-bank o) i))
                (which (if (= i 0) 3 (- i 1))))
            (declare (type (unsigned-byte 8) bank) (type u32 which))
            (when (<= bank 4)
              (let ((shift (isa.usse::usse-rep o i r which (isa.usse::uo-mode o))))
                (declare (type (unsigned-byte 32) shift))
                (setf (aref *usseair-num* i)
                      (wrap 32 (+ (aref (isa.usse::uo-num o) i) shift))))))))
      nil)

    (defun usseair-word (sh bank i)
      "the f32 AIR id of word I of BANK, a zero constant the first time"
      (declare (type air-shader sh) (type u32 bank i))
      (let ((k (+ (* bank 256) i)))
        (when (= (aref *usseair-bank* k) 0)
          (setf (aref *usseair-bank* k)
                (air-ais-cast sh +air-aty-f32+ +air-cast-bitcast+
                                   (air-ais-const-i32 sh 0))))
        (aref *usseair-bank* k)))

    (defun usseair-v4 (sh bank num)
      "the v4f32 of words NUM..NUM+3 of BANK"
      (declare (type air-shader sh) (type u32 bank num))
      (let ((v (air-ais-undef sh +air-aty-v4f32+)))
        (dotimes (c 4)
          (setq v (air-ais-insertelt sh +air-aty-v4f32+ v (usseair-word sh bank (+ num c))
                                          (air-ais-const-i32 sh c))))
        v))

    (defun usseair-f32-const (sh bits)
      "the f32 AIR id whose bits are BITS"
      (declare (type air-shader sh) (type u32 bits))
      (air-ais-cast sh +air-aty-f32+ +air-cast-bitcast+
                         (air-ais-const-i32 sh bits)))

    (defun usseair-f16-read (sh bank word at)
      "the f32 AIR id of half AT (0 low, 1 high) of WORD in BANK, from a packed f16 word"
      (declare (type air-shader sh) (type u32 bank word at))
      (let* ((bits (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+
                                      (usseair-word sh bank word)))
             (pair (air-ais-cast sh +air-aty-v2f16+ +air-cast-bitcast+ bits))
             (half (air-ais-extractelt sh +air-aty-f16+ pair (air-ais-const-i32 sh at))))
        (declare (type u32 bits pair half))
        (air-ais-cast sh +air-aty-f32+ +air-cast-fpext+ half)))

    (defun usseair-source-v4 (sh cpu k &optional (raw-swz 0) (wshift 0))
      "source slot K as a v4f32: the swizzled words of its bank (internal registers are four words
       each), its immediate or its swizzle constants; 0 and a nonzero *USSEAIR-WHY* when it cannot
       be read. RAW-SWZ 1 reads the components as xyzw, ignoring the slot's swizzle; WSHIFT is
       the register offset USSE-LOAD's SHIFT adds"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k)
               (type u32 wshift))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) k))
             (num (aref *usseair-num* k))
             (type (aref (isa.usse::uo-type o) k))
             (swz (let ((s (aref (isa.usse::uo-swz o) k)))
                    (if (= raw-swz 1) #x3210 s)))
             (flags (aref (isa.usse::uo-flags o) k))
             (v 0))
        (declare (type (unsigned-byte 8) bank type flags)
                 (type u32 num)
                 (type (unsigned-byte 16) swz)
                 (type u32 v))
        (cond
          ((not (or (= type 5) (= type 4))) (setq *usseair-why* 4))
          ((and (> bank 4) (/= bank 8)) (setq *usseair-why* 4))
          ((and (= bank 4) (> num 3)) (setq *usseair-why* 4))
          (t
           (let ((vec (air-ais-undef sh +air-aty-v4f32+)) (imm 0))
             (declare (type u32 vec imm))
             (when (= bank 8)
               (setq imm (air-ais-cast sh +air-aty-f32+ +air-cast-sitofp+
                                            (air-ais-const-i32 sh num))))
             (dotimes (c 4)
               (let ((ch (ldb (byte 4 (* 4 c)) swz)) (val 0))
                 (declare (type u32 ch val))
                 (cond
                   ((<= ch 3)
                    (cond
                      ((= bank 8) (setq val imm))
                      ((and (= type 4) (/= bank 4))
                       (setq val (usseair-f16-read sh bank
                                                   (wrap 32 (+ num wshift (ash ch -1)))
                                                   (logand ch 1))))
                      (t (setq val (usseair-word sh bank
                                                 (if (= bank 4)
                                                     (wrap 32 (+ (* 4 (+ num wshift)) ch))
                                                     (wrap 32 (+ num wshift ch))))))))
                   ((<= ch 7)
                    (setq val (usseair-f32-const sh (isa.usse:usse-swizzle-constant ch 1))))
                   (t (setq *usseair-why* 3)))
                 (setq vec (air-ais-insertelt sh +air-aty-v4f32+ vec val
                                                   (air-ais-const-i32 sh c)))))
             (when (= *usseair-why* 0)
               ;; uo-flags: 1 absolute, 2 negated, 4 the GPI register kind (no repeat here). The
               ;; sign-bit operations keep the sign of zero and NaN payloads as the guest keeps them
               (let ((bits vec))
                 (declare (type u32 bits))
                 (when (logtest flags 3)
                   (setq bits (air-ais-cast sh +air-aty-v4i32+ +air-cast-bitcast+ vec)))
                 (when (logtest flags 1)
                   (setq bits (air-ais-binop sh +air-aty-v4i32+ +air-binop-and+ bits
                                                   (air-ais-const-v4i32 sh #x7FFFFFFF #x7FFFFFFF
                                                                             #x7FFFFFFF #x7FFFFFFF))))
                 (when (logtest flags 2)
                   (setq bits (air-ais-binop sh +air-aty-v4i32+ +air-binop-xor+ bits
                                                   (air-ais-const-v4i32 sh #x80000000 #x80000000
                                                                             #x80000000 #x80000000))))
                 (when (logtest flags 3)
                   (setq vec (air-ais-cast sh +air-aty-v4f32+ +air-cast-bitcast+ bits)))))
             (setq v vec))))
        v))

    (defun usseair-splat-i32 (sh x)
      "the v4i32 of the scalar i32 id X in every lane"
      (declare (type air-shader sh) (type u32 x))
      (let ((v (air-ais-undef sh +air-aty-v4i32+)))
        (declare (type u32 v))
        (dotimes (c 4)
          (setq v (air-ais-insertelt sh +air-aty-v4i32+ v x (air-ais-const-i32 sh c))))
        v))

    (defun usseair-splat-f32 (sh x)
      "the v4f32 of the scalar f32 id X in every lane"
      (declare (type air-shader sh) (type u32 x))
      (let ((v (air-ais-undef sh +air-aty-v4f32+)))
        (declare (type u32 v))
        (dotimes (c 4)
          (setq v (air-ais-insertelt sh +air-aty-v4f32+ v x (air-ais-const-i32 sh c))))
        v))

    (defun usseair-dot (sh a b n)
      "the scalar f32 AIR id of the first N components of the v4f32 ids A and B dotted in
       order, each product and sum rounded as the interpreter's VEC4-DOT"
      (declare (type air-shader sh) (type u32 a b n))
      (let ((s (air-ais-fop sh +air-aty-f32+ +air-binop-mul+
                            (air-ais-extractelt sh +air-aty-f32+ a (air-ais-const-i32 sh 0))
                            (air-ais-extractelt sh +air-aty-f32+ b (air-ais-const-i32 sh 0)))))
        (declare (type u32 s))
        (dotimes (c (- n 1) s)
          (let ((p (air-ais-fop sh +air-aty-f32+ +air-binop-mul+
                                (air-ais-extractelt sh +air-aty-f32+ a
                                                        (air-ais-const-i32 sh (+ c 1)))
                                (air-ais-extractelt sh +air-aty-f32+ b
                                                        (air-ais-const-i32 sh (+ c 1))))))
            (declare (type u32 p))
            (setq s (air-ais-fop sh +air-aty-f32+ +air-binop-add+ s p))))))

    (defun usseair-int-type-p (ty)
      "1 when T is a 32-bit, 16-bit or 8-bit integer type this translator packs"
      (declare (type u32 ty))
      (if (or (= ty 0) (= ty 1) (= ty 2) (= ty 6) (= ty 7) (= ty 8)) 1 0))

    (defun usseair-load-type (bank ty)
      "the type USSE-LOAD reads from BANK for type TY: the internal bank's type is normalized"
      (declare (type u32 bank ty))
      (if (= bank 4)
          (cond ((= ty 4) 5)
                ((or (= ty 0) (= ty 1)) 2)
                ((or (= ty 6) (= ty 7)) 8)
                (t ty))
          ty))

    (defun usseair-src-per (ty)
      "the components one 32-bit word holds in type TY"
      (declare (type u32 ty))
      (cond ((or (= ty 1) (= ty 7)) 2)
            ((or (= ty 0) (= ty 6)) 4)
            (t 1)))

    (defun usseair-src-bits (ty)
      "the bits of one component in type TY"
      (declare (type u32 ty))
      (cond ((or (= ty 0) (= ty 6)) 8)
            ((or (= ty 1) (= ty 7)) 16)
            (t 32)))

    (defun usseair-extract-int (sh wi ty at)
      "the component AT of the i32 word id WI in integer type TY, sign-extended when signed"
      (declare (type air-shader sh) (type u32 wi ty at))
      (let ((bits (usseair-src-bits ty)))
        (declare (type u32 bits))
        (if (= bits 32)
            wi
            (let* ((mask (if (= bits 16) #xFFFF #xFF))
                   (signed (or (= ty 0) (= ty 1)))
                   (shifted (air-ais-binop sh +air-aty-i32+ +air-binop-lshr+ wi
                                                (air-ais-const-i32 sh (wrap 32 (* at bits)))))
                   (masked (air-ais-binop sh +air-aty-i32+ +air-binop-and+ shifted
                                               (air-ais-const-i32 sh mask))))
              (declare (type u32 shifted masked))
              (if signed
                  (let ((l (air-ais-binop sh +air-aty-i32+ +air-binop-shl+ masked
                                               (air-ais-const-i32 sh (wrap 32 (- 32 bits))))))
                    (declare (type u32 l))
                    (air-ais-binop sh +air-aty-i32+ +air-binop-ashr+ l
                                        (air-ais-const-i32 sh (wrap 32 (- 32 bits)))))
                  masked)))))

    (defun usseair-modify-i32 (sh x flags)
      "the scalar i32 id X with integer flags FLAGS: absolute value, then two's complement negation"
      (declare (type air-shader sh) (type u32 x flags))
      (let ((v x))
        (declare (type u32 v))
        (when (logtest flags 1)
          (let ((neg (air-ais-icmp sh +air-aty-i1+ +air-icmp-slt+ v
                                        (air-ais-const-i32 sh 0))))
            (setq v (air-ais-select sh +air-aty-i32+ neg
                                         (air-ais-binop sh +air-aty-i32+ +air-binop-sub+
                                                             (air-ais-const-i32 sh 0) v)
                                         v))))
        (when (logtest flags 2)
          (setq v (air-ais-binop sh +air-aty-i32+ +air-binop-sub+
                                      (air-ais-const-i32 sh 0) v)))
        v))

    (defun usseair-source-i4 (sh cpu k)
      "source slot K as a v4i32: the swizzled components of its bank, immediate, constants or internal
       registers in the integer type USSE-LOAD gives, its modifiers applied; 0 and a nonzero *USSEAIR-WHY*
       when it cannot be read"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) k))
             (num (aref *usseair-num* k))
             (raw (aref (isa.usse::uo-type o) k))
             (type (usseair-load-type bank raw))
             (swz (aref (isa.usse::uo-swz o) k))
             (flags (aref (isa.usse::uo-flags o) k))
             (per (usseair-src-per type))
             (vec (air-ais-undef sh +air-aty-v4i32+)))
        (declare (type (unsigned-byte 8) bank raw type flags)
                 (type u32 num)
                 (type (unsigned-byte 16) swz)
                 (type u32 per vec))
        (cond
          ((/= (usseair-int-type-p type) 1) (setq *usseair-why* 4))
          ((and (> bank 4) (/= bank 8)) (setq *usseair-why* 4))
          ((and (= bank 4) (> num 3)) (setq *usseair-why* 4))
          (t
           (let ((base (if (= bank 4) (* 4 num) num)))
             (declare (type u32 base))
             (dotimes (c 4)
               (let ((ch (ldb (byte 4 (* 4 c)) swz))
                     (val 0)
                     (entry 0))
                 (declare (type u32 ch val entry))
                 (cond
                   ((<= ch 3)
                    (if (= bank 8)
                        (setq val (air-ais-const-i32 sh (wrap 32 num)))
                        (let* ((wid (wrap 32 (+ base (floor ch per))))
                               (wi (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+
                                                      (usseair-word sh bank wid))))
                          (declare (type u32 wid wi))
                          (setq val (usseair-extract-int sh wi type (mod ch per))))))
                   ((<= ch 7)
                    (case ch (4 (setq entry 0)) (5 (setq entry 1)) (6 (setq entry 2)) (t (setq entry 0)))
                    (setq val (air-ais-const-i32 sh entry)))
                   (t (setq *usseair-why* 3)))
                 (when (= *usseair-why* 0)
                   (setq val (usseair-modify-i32 sh val flags))
                   (setq vec (air-ais-insertelt
                              sh +air-aty-v4i32+ vec val
                              (air-ais-const-i32 sh c)))))))))
        vec))

    (defun usseair-source-bits (sh cpu k)
      "source slot K as the v4i32 word bits the VTST and VTSTMSK plans read, with its modifiers applied"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) k))
             (ty (usseair-load-type bank (aref (isa.usse::uo-type o) k)))
             (v 0))
        (declare (type (unsigned-byte 8) bank ty) (type u32 v))
        (cond
          ((= ty 5)
           (let ((fv (usseair-source-v4 sh cpu k)))
             (declare (type u32 fv))
             (when (= *usseair-why* 0)
               (setq v (air-ais-cast sh +air-aty-v4i32+ +air-cast-bitcast+ fv)))))
          ((= (usseair-int-type-p ty) 1) (setq v (usseair-source-i4 sh cpu k)))
          (t (setq *usseair-why* 4)))
        v))

    (defun usseair-source-f32-comp (sh cpu k)
      "source slot K's component UO-COMP, splatted: the scalar source VCOMP reads"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
      (let* ((o (isa.usse::usse-ops cpu))
             (c (logand (isa.usse::uo-comp o) 3))
             (vec (usseair-source-v4 sh cpu k)))
        (declare (type u32 c vec))
        (when (= *usseair-why* 0)
          (let ((x (air-ais-extractelt sh +air-aty-f32+ vec (air-ais-const-i32 sh c))))
            (declare (type u32 x))
            (setq vec (usseair-splat-f32 sh x))))
        vec))

    (defun usseair-source-i4-comp (sh cpu k)
      "source slot K's component UO-SEL(k), splatted: the source USSE-SRCN reads"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 4) k))
      (let* ((o (isa.usse::usse-ops cpu))
             (c (logand (aref (isa.usse::uo-sel o) k) 3))
             (vec (usseair-source-i4 sh cpu k)))
        (declare (type u32 c vec))
        (when (= *usseair-why* 0)
          (let ((x (air-ais-extractelt sh +air-aty-i32+ vec (air-ais-const-i32 sh c))))
            (declare (type u32 x))
            (setq vec (usseair-splat-i32 sh x))))
        vec))

    (defun usseair-vbw-src (sh cpu insn)
      "VBW's second operand as a v4i32: src2 rotated left by rot and inverted, or the immediate so"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (bits (if (= (ldb (byte 1 34) insn) 1) 16 32))
             (rot (ldb (byte 5 38) insn))
             (invert (ldb (byte 1 43) insn))
             (b0 0)
             (res 0))
        (declare (type u32 bits rot invert b0 res))
        (cond
          ((and (= (ldb (byte 1 48) insn) 1) (= (aref (isa.usse::uo-bank o) 3) 8))
           (setq b0 (air-ais-const-i32
                     sh (wrap 32 (logior (ash (ldb (byte 2 36) insn) 14)
                                         (ash (ldb (byte 7 14) insn) 7)
                                         (ldb (byte 7 0) insn))))))
          (t
           (let ((v (usseair-source-i4 sh cpu 3)))
             (declare (type u32 v))
             (when (= *usseair-why* 0)
               (setq b0 (air-ais-extractelt sh +air-aty-i32+ v
                                                 (air-ais-const-i32 sh 0)))))))
        (when (= *usseair-why* 0)
          (let* ((maskbits (if (= bits 16) 15 31))
                 (nval (logand rot maskbits))
                 (rval (logand (wrap 32 (- bits nval)) maskbits))
                 (x (if (= bits 16)
                        (air-ais-binop sh +air-aty-i32+ +air-binop-and+ b0
                                            (air-ais-const-i32 sh #xFFFF))
                        b0))
                 (l (air-ais-binop sh +air-aty-i32+ +air-binop-shl+ x
                                        (air-ais-const-i32 sh nval)))
                 (r (air-ais-binop sh +air-aty-i32+ +air-binop-lshr+ x
                                        (air-ais-const-i32 sh rval))))
            (declare (type u32 maskbits nval rval x l r))
            (setq res (air-ais-binop sh +air-aty-i32+ +air-binop-or+ l r))))
        (when (= *usseair-why* 0)
          (when (= bits 16)
            (setq res (air-ais-binop sh +air-aty-i32+ +air-binop-and+ res
                                          (air-ais-const-i32 sh #xFFFF))))
          (when (= invert 1)
            (setq res (air-ais-binop sh +air-aty-i32+ +air-binop-xor+ res
                                          (air-ais-const-i32 sh #xFFFFFFFF))))
          (when (= bits 16)
            (setq res (air-ais-binop sh +air-aty-i32+ +air-binop-and+ res
                                          (air-ais-const-i32 sh #xFFFF)))))
        (if (= *usseair-why* 0) (usseair-splat-i32 sh res) 0)))

    (defun usseair-store-int (sh v bank num mask type)
      "V's masked components into BANK at NUM in integer TYPE, packed into the bank's 32-bit words"
      (declare (type air-shader sh) (type u32 v bank num mask type))
      (let ((base (if (= bank 4) (* 4 num) num))
            (per (usseair-src-per type))
            (bits (usseair-src-bits type))
            (nwords (if (or (= type 2) (= type 8)) 4 (if (or (= type 1) (= type 7)) 2 1))))
        (declare (type u32 base per bits nwords))
        (dotimes (g nwords)
          (let ((word 0) (any 0) (c0 (* g per)) (c1 (* (+ g 1) per)))
            (declare (type u32 word any c0 c1))
            (when (> c1 4) (setq c1 4))
            (setq word (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+
                                          (usseair-word sh bank (wrap 32 (+ base g)))))
            (dotimes (c 4)
              (when (and (>= c c0) (< c c1) (logbitp c mask))
                (let* ((x (air-ais-extractelt sh +air-aty-i32+ v
                                                   (air-ais-const-i32 sh c)))
                       (wide (if (= bits 32) x
                                 (air-ais-binop sh +air-aty-i32+ +air-binop-and+ x
                                                     (air-ais-const-i32
                                                      sh (if (= bits 16) #xFFFF #xFF)))))
                       (at (* (- c c0) bits))
                       (shifted (if (= at 0) wide
                                    (air-ais-binop sh +air-aty-i32+ +air-binop-shl+ wide
                                                        (air-ais-const-i32 sh (wrap 32 at))))))
                  (declare (type u32 x wide at shifted))
                  (if (= bits 32)
                      (setq word shifted)
                      (let ((fldmask (ash (if (= bits 16) #xFFFF #xFF) at)))
                        (declare (type u32 fldmask))
                        (setq word (air-ais-binop sh +air-aty-i32+ +air-binop-and+ word
                                                       (air-ais-const-i32
                                                        sh (logxor #xFFFFFFFF (wrap 32 fldmask)))))
                        (setq word (air-ais-binop sh +air-aty-i32+ +air-binop-or+
                                                       word shifted))))
                  (setq any 1))))
            (when (= any 1)
              (setf (aref *usseair-bank* (+ (* bank 256) (+ base g)))
                    (air-ais-cast sh +air-aty-f32+ +air-cast-bitcast+ word)))))
      nil))

    (defun usseair-literal (sh w)
      "the v4f32 whose lanes are W's literal: the encoding carries it in three fields (6 bits at 44,
       5 at 36, 21 at 0), as the SPIR-V pair builds it"
      (declare (type air-shader sh) (type (unsigned-byte 64) w))
      (let* ((bits (logior (ash (ldb (byte 6 44) w) 26) (ash (ldb (byte 5 36) w) 21) (ldb (byte 21 0) w)))
             (v (air-ais-cast sh +air-aty-f32+ +air-cast-bitcast+
                                   (air-ais-const-i32 sh bits)))
             (vec (air-ais-undef sh +air-aty-v4f32+)))
        (dotimes (c 4)
          (setq vec (air-ais-insertelt sh +air-aty-v4f32+ vec v
                                            (air-ais-const-i32 sh c))))
        vec))

    (defun usseair-color-in (sh)
      "the pixel's colour into the OUT bank's first four words, one component a word"
      (declare (type air-shader sh))
      (let ((col (air-ash-color-in-handle sh)))
        (declare (type u32 col))
        (dotimes (c 4)
          (setf (aref *usseair-bank* (+ (* 2 256) c))
                (air-ais-extractelt sh +air-aty-f32+ col (air-ais-const-i32 sh c))))
        nil))

    (defun usseair-store (sh v bank num mask)
      "V's masked lanes into BANK at NUM, one component a word; the internal bank's register NUM is
       its four words 4*NUM..4*NUM+3"
      (declare (type air-shader sh) (type u32 v bank num mask))
      (let ((base (if (= bank 4) (* 4 num) num)))
        (declare (type u32 base))
        (dotimes (c 4)
          (when (logbitp c mask)
            (setf (aref *usseair-bank* (+ (* bank 256) (+ base c)))
                  (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh c))))))
      nil)

    (defun usseair-store-f16 (sh v bank num mask)
      "V's masked f32 lanes narrowed to f16 and packed two per 32-bit word of BANK at NUM"
      (declare (type air-shader sh) (type u32 v bank num mask))
      (dotimes (g 2)
        (let ((m (ldb (byte 2 (* 2 g)) mask)))
          (declare (type u32 m))
          (when (/= m 0)
            (let* ((wi (wrap 32 (+ num g)))
                   (old (air-ais-cast sh +air-aty-v2f16+ +air-cast-bitcast+
                                      (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+
                                                    (usseair-word sh bank wi))))
                   (pair (air-ais-undef sh +air-aty-v2f16+)))
              (declare (type u32 wi old pair))
              (dotimes (h 2)
                (let ((val 0))
                  (declare (type u32 val))
                  (if (logbitp (+ (* 2 g) h) mask)
                      (setq val (air-ais-cast sh +air-aty-f16+ +air-cast-fptrunc+
                                              (air-ais-extractelt sh +air-aty-f32+ v
                                                                  (air-ais-const-i32
                                                                   sh (+ (* 2 g) h)))))
                      (setq val (air-ais-extractelt sh +air-aty-f16+ old
                                                    (air-ais-const-i32 sh h))))
                  (setq pair (air-ais-insertelt sh +air-aty-v2f16+ pair val
                                                (air-ais-const-i32 sh h)))))
              (let ((bits (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+ pair)))
                (declare (type u32 bits))
                (setf (aref *usseair-bank* (+ (* bank 256) wi))
                      (air-ais-cast sh +air-aty-f32+ +air-cast-bitcast+ bits)))))))
      nil)

    (defun usseair-dual-store (sh v bank num mask ty)
      "store V's masked lanes to BANK NUM as float type TY, packing f16 halves in an external bank"
      (declare (type air-shader sh) (type u32 v bank num mask ty))
      (cond ((= ty 5) (usseair-store sh v bank num mask))
            ((= ty 4)
             (if (= bank 4)
                 (usseair-store sh v bank num mask)
                 (usseair-store-f16 sh v bank num mask)))
            (t (setq *usseair-why* 4)))
      nil)

    (defun usseair-dual-alu (sh cpu code base count cct)
      "the v4f32 AIR id of VDUAL operation CODE over the sources in slots BASE.."
      (declare (type air-shader sh) (type isa.usse:usse cpu)
               (type u32 code base count cct))
      (let ((a (usseair-source-v4 sh cpu base)))
        (declare (type u32 a))
        (if (/= *usseair-why* 0)
            0
            (let ((b (if (> count 1) (usseair-source-v4 sh cpu (+ base 1)) 0)))
              (declare (type u32 b))
              (if (/= *usseair-why* 0)
                  0
                  (let ((c (if (> count 2) (usseair-source-v4 sh cpu (+ base 2)) 0)))
                    (declare (type u32 c))
                    (if (/= *usseair-why* 0)
                        0
                        (case code
                          (1 (usseair-splat-f32
                              sh (usseair-dot sh a b (if (= cct 1) 4 3))))
                          (2 (usseair-splat-f32
                              sh (usseair-dot sh a a (if (= cct 1) 4 3))))
                          (5 a)
                          ((0 8)
                           (air-ais-fop sh +air-aty-v4f32+ +air-binop-add+
                                        (air-ais-fop sh +air-aty-v4f32+ +air-binop-mul+ a b)
                                        c))
                          ((3 10) (air-ais-fop sh +air-aty-v4f32+ +air-binop-mul+ a b))
                          ((4 9) (air-ais-fop sh +air-aty-v4f32+ +air-binop-add+ a b))
                          (11 (air-ais-fop
                               sh +air-aty-v4f32+ +air-binop-sub+ a
                               (air-ais-call sh +air-ax-floor-v4f32+ +air-aty-v4f32+
                                             1 b 0 0 0)))
                          (6 (let* ((x (air-ais-extractelt sh +air-aty-f32+ a
                                                           (air-ais-const-i32 sh 0)))
                                    (s (air-ais-call sh +air-ax-sqrt-f32+ +air-aty-f32+
                                                     1 x 0 0 0)))
                               (declare (type u32 x s))
                               (usseair-splat-f32
                                sh (air-ais-fop sh +air-aty-f32+ +air-binop-sdiv+
                                                (air-ais-const-f32 sh #x3F800000) s))))
                          (7 (let* ((x (air-ais-extractelt sh +air-aty-f32+ a
                                                           (air-ais-const-i32 sh 0))))
                               (declare (type u32 x))
                               (usseair-splat-f32
                                sh (air-ais-fop sh +air-aty-f32+ +air-binop-sdiv+
                                                (air-ais-const-f32 sh #x3F800000) x))))
                          (12 (let* ((x (air-ais-extractelt sh +air-aty-f32+ a
                                                            (air-ais-const-i32 sh 0)))
                                     (e (air-ais-call sh +air-ax-exp2-f32+ +air-aty-f32+
                                                      1 x 0 0 0))
                                     (nan (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-uno+ e e))
                                     (one (air-ais-const-f32 sh #x3F800000)))
                                (declare (type u32 x e nan one))
                                (usseair-splat-f32
                                 sh (air-ais-select sh +air-aty-f32+ nan one e))))
                          (otherwise
                           (let* ((x (air-ais-extractelt sh +air-aty-f32+ a
                                                         (air-ais-const-i32 sh 0))))
                             (declare (type u32 x))
                             (usseair-splat-f32
                              sh (air-ais-call sh +air-ax-log2-f32+ +air-aty-f32+
                                               1 x 0 0 0))))))))))))

    (defun usseair-vdual (sh cpu insn)
      "translate VDUAL INSN: two float operations from shared sources, one into the unified
       destination and one into an internal register -> 1, or 0 when refused"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (cct (ldb (byte 1 59) insn))
             (ext (ldb (byte 1 54) insn))
             (f16 (ldb (byte 1 53) insn))
             (ustore (ldb (byte 1 42) insn))
             (c1 (+ (if (and (= cct 0) (= ext 1)) 8 0) (ldb (byte 3 44) insn)))
             (c2 (+ (* 8 (ldb (byte 1 43) insn)) (ldb (byte 3 18) insn)))
             (src-config (ldb (byte 2 16) insn))
             (fixed (+ (ldb (byte 3 7) insn) (if (and (= cct 1) (= ext 1)) 8 0))))
        (declare (type u32 cct ext f16 ustore c1 c2 src-config fixed))
        (if (or (>= c1 14) (= c2 0) (>= c2 14))
            (progn (setq *usseair-why* 4) 0)
            (let* ((n1 (isa.usse::dual-sources c1))
                   (n2 (isa.usse::dual-sources c2))
                   (l1 (isa.usse::dual-op1-layout n1 src-config))
                   (l2 (isa.usse::dual-op2-layout n1 n2 src-config)))
              (declare (type u32 n1 n2 l1 l2))
              (if (or (= (ldb (byte 8 0) l1) 4) (= (ldb (byte 8 0) l2) 4)
                      (and (> n1 1) (= (ldb (byte 8 8) l1) 4))
                      (and (> n1 2) (= (ldb (byte 8 16) l1) 4))
                      (and (> n2 1) (= (ldb (byte 8 8) l2) 4))
                      (and (> n2 2) (= (ldb (byte 8 16) l2) 4)))
                  (progn (setq *usseair-why* 4) 0)
                  (let* ((b0 (aref (isa.usse::uo-bank o) 0))
                         (num0 (aref *usseair-num* 0))
                         (ty0 (aref (isa.usse::uo-type o) 0))
                         (b1 (aref (isa.usse::uo-bank o) 1))
                         (num1 (aref *usseair-num* 1))
                         (ty1 (aref (isa.usse::uo-type o) 1)))
                    (declare (type u32 b0 num0 ty0 b1 num1 ty1))
                    (if (or (> b0 4) (and (= b0 4) (> num0 3))
                            (> b1 4) (and (= b1 4) (> num1 3))
                            (not (or (= ty0 4) (= ty0 5)))
                            (not (or (= ty1 4) (= ty1 5))))
                        (progn (setq *usseair-why* 4) 0)
                        (let* ((m1 (if (= ustore 1)
                                       (isa.usse::dual-mask
                                        b0 (isa.usse::dual-vector-store c1) cct f16)
                                       fixed))
                               (m2 (if (= ustore 1)
                                       fixed
                                       (isa.usse::dual-mask
                                        b0 (isa.usse::dual-vector-store c2) cct f16))))
                          (declare (type u32 m1 m2))
                          (when (= f16 1) (air-ais-use-v2f16 sh))
                          (let ((r1 (usseair-dual-alu sh cpu c1 2 n1 cct)))
                            (declare (type u32 r1))
                            (if (/= *usseair-why* 0)
                                0
                                (let ((r2 (usseair-dual-alu sh cpu c2 5 n2 cct)))
                                  (declare (type u32 r2))
                                  (if (/= *usseair-why* 0)
                                      0
                                      (progn
                                        (if (= ustore 1)
                                            (progn
                                              (usseair-dual-store sh r1 b0 num0 m1 ty0)
                                              (usseair-dual-store sh r2 b1 num1 m2 ty1))
                                            (progn
                                              (usseair-dual-store sh r1 b1 num1 m1 ty1)
                                              (usseair-dual-store sh r2 b0 num0 m2 ty0)))
                                        1)))))))))))))

    (defun usseair-vpck-range (ty)
      "the f32 bits of the normalized scale of integer pack type TY"
      (declare (type u32 ty))
      (cond ((or (= ty 6) (= ty 3)) #x437F0000)
            ((= ty 0) #x42FE0000)
            ((= ty 7) #x477FFF00)
            ((= ty 1) #x46FFFE00)
            ((= ty 8) #x4F800000)
            (t #x4F000000)))

    (defun usseair-vpck-int-to-f32 (sh v ty scale mask)
      "the v4f32 of V (v4i32) converted from integer pack type TY with SCALE"
      (declare (type air-shader sh) (type u32 v ty scale mask))
      (let ((out (air-ais-undef sh +air-aty-v4f32+))
            (signed (if (or (= ty 0) (= ty 1) (= ty 2)) 1 0))
            (opc (if (or (= ty 0) (= ty 1) (= ty 2))
                     +air-cast-sitofp+ +air-cast-uitofp+))
            (range (air-ais-const-f32 sh (usseair-vpck-range ty)))
            (lo (air-ais-const-f32 sh #xBF800000)))
        (declare (type u32 out signed opc range lo))
        (dotimes (c 4)
          (let ((val (air-ais-const-f32 sh 0)))
            (declare (type u32 val))
            (when (logbitp c mask)
              (let* ((x (air-ais-extractelt sh +air-aty-i32+ v (air-ais-const-i32 sh c)))
                     (f (air-ais-cast sh +air-aty-f32+ opc x)))
                (declare (type u32 x f))
                (setq val f)
                (when (= scale 1)
                  (setq val (air-ais-fop sh +air-aty-f32+ +air-binop-sdiv+ f range))
                  (when (= signed 1)
                    (let ((lt (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-olt+ val lo)))
                      (setq val (air-ais-select sh +air-aty-f32+ lt lo val)))))))
            (setq out (air-ais-insertelt sh +air-aty-v4f32+ out val
                                         (air-ais-const-i32 sh c)))))
        out))

    (defun usseair-vpck-f2i (sh f ty scale)
      "the i32 id of the f32 id F converted to integer pack type TY with SCALE, saturated as
       USSE-TO-INT1"
      (declare (type air-shader sh) (type u32 f ty scale))
      (let* ((uns (if (or (= ty 6) (= ty 7) (= ty 8)) 1 0))
             (zero-f (air-ais-const-f32 sh 0))
             (one-f (air-ais-const-f32 sh (if (= ty 3) #x40000000 #x3F800000)))
             (lo (if (= uns 1)
                     zero-f
                     (air-ais-const-f32 sh (if (= ty 3) #xC0000000 #xBF800000))))
             (range (air-ais-const-f32 sh (usseair-vpck-range ty)))
             (v 0))
        (declare (type u32 uns zero-f one-f lo range v))
        (if (= scale 1)
            (let* ((nan (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-uno+ f f))
                   (gt (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-ogt+ f one-f))
                   (lt (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-olt+ f lo))
                   (c1 (air-ais-select sh +air-aty-f32+ gt one-f f))
                   (c2 (air-ais-select sh +air-aty-f32+ lt lo c1))
                   (c3 (air-ais-select sh +air-aty-f32+ nan lo c2))
                   (p (air-ais-fop sh +air-aty-f32+ +air-binop-mul+ c3 range))
                   (g (air-ais-call sh +air-ax-rint-f32+ +air-aty-f32+ 1 p 0 0 0)))
              (declare (type u32 nan gt lt c1 c2 c3 p g))
              (if (= uns 1)
                  (let* ((x (air-ais-cast sh +air-aty-i32+ +air-cast-fptoui+ g))
                         (big (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-oge+ g
                                            (air-ais-const-f32 sh #x4F800000))))
                    (declare (type u32 x big))
                    (setq v (air-ais-select sh +air-aty-i32+ big
                                            (air-ais-const-i32 sh #xFFFFFFFF) x)))
                  (let* ((x (air-ais-cast sh +air-aty-i32+ +air-cast-fptosi+ g))
                         (big (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-oge+ g
                                            (air-ais-const-f32 sh #x4F000000))))
                    (declare (type u32 x big))
                    (setq v (air-ais-select sh +air-aty-i32+ big
                                            (air-ais-const-i32 sh #x7FFFFFFF) x))))
              v)
            (if (= uns 1)
                (let* ((nan (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-uno+ f f))
                       (le0 (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-ole+ f zero-f))
                       (high (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-oge+ f
                                           (air-ais-const-f32 sh #x4F800000)))
                       (s1 (air-ais-select sh +air-aty-f32+ le0 zero-f f))
                       (s2 (air-ais-select sh +air-aty-f32+ nan zero-f s1))
                       (s3 (air-ais-select sh +air-aty-f32+ high zero-f s2))
                       (x (air-ais-cast sh +air-aty-i32+ +air-cast-fptoui+ s3)))
                  (declare (type u32 nan le0 high s1 s2 s3 x))
                  (setq v (air-ais-select sh +air-aty-i32+ high
                                          (air-ais-const-i32 sh #xFFFFFFFF) x)))
                (let* ((nan (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-uno+ f f))
                       (low (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-ole+ f
                                          (air-ais-const-f32 sh #xCF000000)))
                       (high (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-oge+ f
                                           (air-ais-const-f32 sh #x4F000000)))
                       (s1 (air-ais-select sh +air-aty-f32+ low zero-f f))
                       (s2 (air-ais-select sh +air-aty-f32+ high zero-f s1))
                       (s3 (air-ais-select sh +air-aty-f32+ nan zero-f s2))
                       (x (air-ais-cast sh +air-aty-i32+ +air-cast-fptosi+ s3))
                       (r1 (air-ais-select sh +air-aty-i32+ nan
                                           (air-ais-const-i32 sh 0) x))
                       (r2 (air-ais-select sh +air-aty-i32+ low
                                           (air-ais-const-i32 sh #x80000000) r1)))
                  (declare (type u32 nan low high s1 s2 s3 x r1 r2))
                  (setq v (air-ais-select sh +air-aty-i32+ high
                                          (air-ais-const-i32 sh #x7FFFFFFF) r2)))))
        v))

    (defun usseair-source-c10 (sh cpu k mask)
      "source slot K as a v4f32 of packed C10 components enabled by MASK"
      (declare (type air-shader sh) (type isa.usse:usse cpu)
               (type (unsigned-byte 4) k) (type u32 mask))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) k))
             (num (aref *usseair-num* k))
             (swz (aref (isa.usse::uo-swz o) k))
             (base (if (= bank 4) (* 4 num) num))
             (vec (air-ais-undef sh +air-aty-v4f32+))
             (scale (air-ais-const-f32 sh #x437F0000))
             (lo (air-ais-const-f32 sh #xC0000000)))
        (declare (type u32 bank num swz base vec scale lo))
        (cond
          ((> bank 4) (if (= bank 8) nil (setq *usseair-why* 4)))
          ((and (= bank 4) (> num 3)) (setq *usseair-why* 4))
          (t
           (dotimes (c 4)
             (let ((ch (ldb (byte 4 (* 4 c)) swz)) (val (air-ais-const-f32 sh 0)))
               (declare (type u32 ch val))
               (when (logbitp c mask)
                 (cond
                   ((<= ch 3)
                    (if (= bank 8)
                        (setq val (air-ais-cast sh +air-aty-f32+ +air-cast-sitofp+
                                                 (air-ais-const-i32 sh (wrap 32 num))))
                        (let* ((wi (wrap 32 (+ base (floor ch 3))))
                               (at (mod ch 3))
                               (w (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+
                                                (usseair-word sh bank wi)))
                               (shifted (air-ais-binop sh +air-aty-i32+ +air-binop-lshr+
                                                       w (air-ais-const-i32 sh (* 10 at))))
                               (masked (air-ais-binop sh +air-aty-i32+ +air-binop-and+
                                                      shifted (air-ais-const-i32 sh #x3FF))))
                          (declare (type u32 wi at w shifted masked))
                          (setq val (air-ais-cast
                                     sh +air-aty-f32+ +air-cast-sitofp+
                                     (air-ais-binop
                                      sh +air-aty-i32+ +air-binop-ashr+
                                      (air-ais-binop
                                       sh +air-aty-i32+ +air-binop-shl+
                                       masked (air-ais-const-i32 sh 22))
                                      (air-ais-const-i32 sh 22))))
                          (setq val (air-ais-fop sh +air-aty-f32+ +air-binop-sdiv+ val scale))
                          (let ((lt (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-olt+ val lo)))
                            (declare (type u32 lt))
                            (setq val (air-ais-select sh +air-aty-f32+ lt lo val))))))
                   ((<= ch 7)
                    (setq val (air-ais-const-f32
                               sh (cond ((= ch 4) #x00000000)
                                        ((= ch 5) #x3F800000)
                                        ((= ch 6) #x40000000)
                                        (t #x3F000000)))))
                   (t (setq *usseair-why* 3))))
               (setq vec (air-ais-insertelt sh +air-aty-v4f32+ vec val
                                            (air-ais-const-i32 sh c)))))))
        vec))

    (defun usseair-store-c10 (sh v bank num mask)
      "store V's masked f32 lanes as packed signed C10 components to BANK at NUM"
      (declare (type air-shader sh) (type u32 v bank num mask))
      (let ((base (if (= bank 4) (* 4 num) num)))
        (declare (type u32 base))
        (dotimes (g 2)
          (let ((word 0) (any 0) (c0 (* 3 g)) (c1 (* (+ g 1) 3)))
            (declare (type u32 word any c0 c1))
            (when (> c1 4) (setq c1 4))
            (setq word (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+
                                     (usseair-word sh bank (wrap 32 (+ base g)))))
            (dotimes (c 4)
              (when (and (>= c c0) (< c c1) (logbitp c mask))
                (let* ((x (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh c)))
                       (iy (usseair-vpck-f2i sh x 3 1))
                       (b10 (air-ais-binop sh +air-aty-i32+ +air-binop-and+
                                           iy (air-ais-const-i32 sh #x3FF)))
                       (at (- c c0))
                       (shifted 0)
                       (fldmask 0))
                  (declare (type u32 x iy b10 at shifted fldmask))
                  (cond ((= at 0) (setq shifted b10 fldmask #x3FF))
                        ((= at 1)
                         (setq shifted (air-ais-binop sh +air-aty-i32+ +air-binop-shl+
                                                      b10 (air-ais-const-i32 sh 10))
                               fldmask #xFFC00))
                        (t
                         (setq shifted (air-ais-binop sh +air-aty-i32+ +air-binop-shl+
                                                      b10 (air-ais-const-i32 sh 20))
                               fldmask #x3FF00000)))
                  (setq word (air-ais-binop sh +air-aty-i32+ +air-binop-and+ word
                                            (air-ais-const-i32 sh (logxor #xFFFFFFFF (wrap 32 fldmask)))))
                  (setq word (air-ais-binop sh +air-aty-i32+ +air-binop-or+ word shifted))
                  (setq any 1))))
            (when (= any 1)
              (setf (aref *usseair-bank* (+ (* bank 256) (wrap 32 (+ base g))))
                    (air-ais-cast sh +air-aty-f32+ +air-cast-bitcast+ word)))))
      nil))

    (defun usseair-vpck-f32-to-int (sh v ty scale mask)
      "the v4i32 of V (v4f32) converted to integer pack type TY with SCALE"
      (declare (type air-shader sh) (type u32 v ty scale mask))
      (let ((out (air-ais-undef sh +air-aty-v4i32+)))
        (declare (type u32 out))
        (dotimes (c 4)
          (let ((val (air-ais-const-i32 sh 0)))
            (declare (type u32 val))
            (when (logbitp c mask)
              (setq val (usseair-vpck-f2i
                         sh (air-ais-extractelt sh +air-aty-f32+ v (air-ais-const-i32 sh c))
                         ty scale)))
            (setq out (air-ais-insertelt sh +air-aty-v4i32+ out val
                                         (air-ais-const-i32 sh c)))))
        out))

    (defun usseair-vpck-store (sh v ty bank num mask)
      "store V's masked components in pack type TY to BANK at NUM"
      (declare (type air-shader sh) (type u32 v ty bank num mask))
      (cond ((= ty 5) (usseair-store sh v bank num mask))
            ((= ty 3) (usseair-store-c10 sh v bank num mask))
            ((= ty 4)
             (if (= bank 4)
                 (usseair-store sh v bank num mask)
                 (usseair-store-f16 sh v bank num mask)))
            ((or (= ty 0) (= ty 1) (= ty 2) (= ty 6) (= ty 7) (= ty 8))
             (usseair-store-int sh v bank num mask ty))
            (t (setq *usseair-why* 4)))
      nil)

    (defun usseair-vpck (sh cpu insn)
      "translate VPCK INSN: source components converted from the source to the destination pack
       type and written with the mask -> 1, or 0 when refused"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (split (isa.usse::ops-vpck o insn))
             (st (aref (isa.usse::uo-type o) 2))
             (dt (aref (isa.usse::uo-type o) 0))
             (scale (ldb (byte 1 18) insn))
             (mask (isa.usse::uo-mask o))
             (bank (aref (isa.usse::uo-bank o) 0))
             (num (aref *usseair-num* 0))
             (swz (aref (isa.usse::uo-swz o) 2)))
        (declare (type u32 split st dt scale mask bank num swz))
        (when (or (= st 4) (= dt 4)) (air-ais-use-v2f16 sh))
        (if (or (not (or (= dt 0) (= dt 1) (= dt 3) (= dt 4) (= dt 5)
                         (= dt 6) (= dt 7)))
                (not (or (= st 0) (= st 1) (= st 3) (= st 4) (= st 5)
                         (= st 6) (= st 7)))
                (> bank 4) (and (= bank 4) (> num 3)))
            (progn (setq *usseair-why* 4) 0)
            (let ((v 0) (out 0))
              (declare (type u32 v out))
              (if (= split 1)
                  (let ((lo (usseair-source-v4 sh cpu 2 1))
                        (hi (usseair-source-v4 sh cpu 3 1)))
                    (declare (type u32 lo hi))
                    (when (= *usseair-why* 0)
                      (let ((vec (air-ais-undef sh +air-aty-v4f32+)))
                        (declare (type u32 vec))
                        (dotimes (c 4)
                          (let ((ch (ldb (byte 4 (* 4 c)) swz)) (val 0))
                            (declare (type u32 ch val))
                            (cond ((= ch 0)
                                   (setq val (air-ais-extractelt
                                              sh +air-aty-f32+ lo (air-ais-const-i32 sh 0))))
                                  ((= ch 1)
                                   (setq val (air-ais-extractelt
                                              sh +air-aty-f32+ lo (air-ais-const-i32 sh 1))))
                                  ((= ch 2)
                                   (setq val (air-ais-extractelt
                                              sh +air-aty-f32+ hi (air-ais-const-i32 sh 0))))
                                  ((= ch 3)
                                   (setq val (air-ais-extractelt
                                              sh +air-aty-f32+ hi (air-ais-const-i32 sh 1))))
                                  ((<= ch 7)
                                   (setq val (air-ais-const-f32
                                              sh (cond ((= ch 4) #x00000000)
                                                       ((= ch 5) #x3F800000)
                                                       ((= ch 6) #x40000000)
                                                       (t #x3F000000)))))
                                  (t (setq *usseair-why* 3)))
                            (setq vec (air-ais-insertelt
                                       sh +air-aty-v4f32+ vec val
                                       (air-ais-const-i32 sh c)))))
                        (setq v vec))))
                  (cond
                    ((= st 3) (setq v (usseair-source-c10 sh cpu 2 mask)))
                    ((or (= st 5) (= st 4)) (setq v (usseair-source-v4 sh cpu 2)))
                    ((or (= st 0) (= st 1) (= st 2) (= st 6) (= st 7) (= st 8))
                     (setq v (usseair-source-i4 sh cpu 2)))
                    (t (setq *usseair-why* 4))))
              (if (/= *usseair-why* 0)
                  0
                  (progn
                    (cond
                      ((and (or (= st 3) (= st 4) (= st 5))
                            (or (= dt 3) (= dt 4) (= dt 5)))
                       (setq out v))
                      ((and (or (= st 0) (= st 1) (= st 2) (= st 6) (= st 7) (= st 8))
                            (or (= dt 3) (= dt 4) (= dt 5)))
                       (setq out (usseair-vpck-int-to-f32 sh v st scale mask)))
                      ((and (or (= st 3) (= st 4) (= st 5))
                            (or (= dt 0) (= dt 1) (= dt 2) (= dt 6) (= dt 7) (= dt 8)))
                       (setq out (usseair-vpck-f32-to-int sh v dt scale mask)))
                      ((and (or (= st 0) (= st 1) (= st 2) (= st 6) (= st 7) (= st 8))
                            (or (= dt 0) (= dt 1) (= dt 2) (= dt 6) (= dt 7) (= dt 8)))
                       (setq out v))
                      (t (setq *usseair-why* 4)))
                    (if (/= *usseair-why* 0)
                        0
                        (progn
                          (usseair-vpck-store sh out dt bank num mask)
                          1))))))))

    (defun usseair-sop-compl (sh x enable)
      "X complemented as 1 - X when ENABLE is 1"
      (declare (type air-shader sh) (type u32 x enable))
      (if (= enable 1)
          (air-ais-fop sh +air-aty-f32+ +air-binop-sub+
                       (air-ais-const-f32 sh #x3F800000) x)
          x))

    (defun usseair-sop-pick (sh sel c1 c2 a1 a2)
      "the selected SOP2 source factor"
      (declare (type air-shader sh) (type u32 sel c1 c2 a1 a2))
      (cond ((= sel 0) (air-ais-const-f32 sh 0))
            ((= sel 1) c1)
            ((= sel 2) c2)
            ((= sel 3) a1)
            (t a2)))

    (defun usseair-sop-op (sh op a b)
      "the SOP2 operation OP of two f32 ids: add, subtract, ordered min, ordered max"
      (declare (type air-shader sh) (type u32 op a b))
      (cond ((= op 0) (air-ais-fop sh +air-aty-f32+ +air-binop-add+ a b))
            ((= op 1) (air-ais-fop sh +air-aty-f32+ +air-binop-sub+ a b))
            ((= op 2)
             (let ((lt (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-olt+ b a)))
               (declare (type u32 lt))
               (air-ais-select sh +air-aty-f32+ lt b a)))
            (t
             (let ((lt (air-ais-fcmp sh +air-aty-i1+ +air-fcmp-olt+ a b)))
               (declare (type u32 lt))
               (air-ais-select sh +air-aty-f32+ lt b a)))))

    (defun usseair-sop2 (sh cpu insn)
      "translate SOP2 INSN: two u8 colours scaled and combined into four u8 bytes -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) 0))
             (num (aref *usseair-num* 0))
             (csel1 (ldb (byte 3 38) insn))
             (csel2 (ldb (byte 3 35) insn))
             (asel1 (ldb (byte 2 52) insn))
             (asel2 (ldb (byte 2 41) insn))
             (mod1 (ldb (byte 1 20) insn))
             (cmod1 (ldb (byte 1 56) insn))
             (cmod2 (ldb (byte 1 47) insn))
             (amod1 (ldb (byte 1 43) insn))
             (amod2 (ldb (byte 1 34) insn))
             (cop (ldb (byte 2 18) insn))
             (aop (ldb (byte 2 16) insn)))
        (declare (type u32 bank num csel1 csel2 asel1 asel2 mod1 cmod1 cmod2 amod1 amod2 cop aop))
        (if (or (> csel1 4) (> csel2 4) (> asel1 2) (> asel2 2)
                (> bank 4) (and (= bank 4) (> num 3)))
            (progn (setq *usseair-why* 4) 0)
            (let ((s1 (usseair-source-i4 sh cpu 2)))
              (declare (type u32 s1))
              (if (/= *usseair-why* 0)
                  0
                  (let ((s2 (usseair-source-i4 sh cpu 3)))
                    (declare (type u32 s2))
                    (if (/= *usseair-why* 0)
                        0
                        (let* ((f1 (usseair-vpck-int-to-f32 sh s1 6 1 15))
                               (f2 (usseair-vpck-int-to-f32 sh s2 6 1 15))
                               (a1r (air-ais-extractelt sh +air-aty-f32+ f1
                                                        (air-ais-const-i32 sh 3)))
                               (a1 (usseair-sop-compl sh a1r mod1))
                               (a2 (air-ais-extractelt sh +air-aty-f32+ f2
                                                       (air-ais-const-i32 sh 3)))
                               (out (air-ais-undef sh +air-aty-v4i32+)))
                          (declare (type u32 f1 f2 a1r a1 a2 out))
                          (dotimes (c 3)
                            (let* ((x1 (air-ais-extractelt sh +air-aty-f32+ f1
                                                          (air-ais-const-i32 sh c)))
                                   (c1 (usseair-sop-compl sh x1 mod1))
                                   (c2 (air-ais-extractelt sh +air-aty-f32+ f2
                                                           (air-ais-const-i32 sh c)))
                                   (l (air-ais-fop
                                       sh +air-aty-f32+ +air-binop-mul+
                                       (usseair-sop-compl
                                        sh (usseair-sop-pick sh csel1 c1 c2 a1 a2) cmod1)
                                       c1))
                                   (r (air-ais-fop
                                       sh +air-aty-f32+ +air-binop-mul+
                                       (usseair-sop-compl
                                        sh (usseair-sop-pick sh csel2 c1 c2 a1 a2) cmod2)
                                       c2))
                                   (byte (usseair-vpck-f2i
                                          sh (usseair-sop-op sh cop l r) 6 1)))
                              (declare (type u32 x1 c1 c2 l r byte))
                              (setq out (air-ais-insertelt
                                         sh +air-aty-v4i32+ out byte
                                         (air-ais-const-i32 sh c)))))
                          (let* ((zero (air-ais-const-f32 sh 0))
                                 (la (air-ais-fop
                                      sh +air-aty-f32+ +air-binop-mul+
                                      (usseair-sop-compl
                                       sh (case asel1
                                            (0 zero) (1 a1) (otherwise a2))
                                       amod1)
                                      a1))
                                 (ra (air-ais-fop
                                      sh +air-aty-f32+ +air-binop-mul+
                                      (usseair-sop-compl
                                       sh (case asel2
                                            (0 zero) (1 a1) (otherwise a2))
                                       amod2)
                                      a2))
                                 (abyte (usseair-vpck-f2i
                                         sh (usseair-sop-op sh aop la ra) 6 1)))
                            (declare (type u32 zero la ra abyte))
                            (setq out (air-ais-insertelt
                                       sh +air-aty-v4i32+ out abyte
                                       (air-ais-const-i32 sh 3))))
                          (if (= bank 4)
                              (usseair-store-int sh out 4 num 15 8)
                              (usseair-store-int sh out bank num 15 6))
                          1))))))))

    (defun usseair-sop-store (sh out bank num mask)
      "store a SOP colour vector in the destination bank's packed u8 or internal u32 form"
      (declare (type air-shader sh) (type u32 out bank num mask))
      (if (= bank 4)
          (usseair-store-int sh out 4 num mask 8)
          (usseair-store-int sh out bank num mask 6))
      nil)

    (defun usseair-sop2m-pick (sh sel x y aa ba)
      "the SOP2M factor selection for two colours' bytes and alphas"
      (declare (type air-shader sh) (type u32 sel x y aa ba))
      (cond ((= sel 0) (air-ais-const-f32 sh 0))
            ((= sel 2) x)
            ((= sel 3) aa)
            ((= sel 6) y)
            (t ba)))

    (defun usseair-sop2m (sh cpu insn)
      "translate SOP2M INSN: SOP2's operations on the masked bytes of two colours -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) 0))
             (num (aref *usseair-num* 0))
             (mod1 (ldb (byte 1 56) insn))
             (mod2 (ldb (byte 1 47) insn))
             (cop (ldb (byte 2 52) insn))
             (aop (ldb (byte 2 41) insn))
             (sel1 (ldb (byte 3 38) insn))
             (sel2 (ldb (byte 3 35) insn))
             (wmask (ldb (byte 4 43) insn)))
        (declare (type u32 bank num mod1 mod2 cop aop sel1 sel2 wmask))
        (if (or (= sel1 1) (= sel1 4) (= sel1 5)
                (= sel2 1) (= sel2 4) (= sel2 5)
                (> bank 4) (and (= bank 4) (> num 3)))
            (progn (setq *usseair-why* 4) 0)
            (let ((s1 (usseair-source-i4 sh cpu 2)))
              (declare (type u32 s1))
              (if (/= *usseair-why* 0)
                  0
                  (let ((s2 (usseair-source-i4 sh cpu 3)))
                    (declare (type u32 s2))
                    (if (/= *usseair-why* 0)
                        0
                        (let* ((f1 (usseair-vpck-int-to-f32 sh s1 6 1 15))
                               (f2 (usseair-vpck-int-to-f32 sh s2 6 1 15))
                               (aa (air-ais-extractelt sh +air-aty-f32+ f1
                                                       (air-ais-const-i32 sh 3)))
                               (ba (air-ais-extractelt sh +air-aty-f32+ f2
                                                       (air-ais-const-i32 sh 3)))
                               (out (air-ais-undef sh +air-aty-v4i32+)))
                          (declare (type u32 f1 f2 aa ba out))
                          (dotimes (c 4)
                            (let* ((x (air-ais-extractelt sh +air-aty-f32+ f1
                                                          (air-ais-const-i32 sh c)))
                                   (y (air-ais-extractelt sh +air-aty-f32+ f2
                                                          (air-ais-const-i32 sh c)))
                                   (fx (air-ais-fop
                                        sh +air-aty-f32+ +air-binop-mul+
                                        (usseair-sop-compl
                                         sh (usseair-sop2m-pick sh sel1 x y aa ba) mod1)
                                        x))
                                   (fy (air-ais-fop
                                        sh +air-aty-f32+ +air-binop-mul+
                                        (usseair-sop-compl
                                         sh (usseair-sop2m-pick sh sel2 x y aa ba) mod2)
                                        y))
                                   (byte (usseair-vpck-f2i
                                          sh (usseair-sop-op sh (if (= c 3) aop cop) fx fy)
                                          6 1)))
                              (declare (type u32 x y fx fy byte))
                              (setq out (air-ais-insertelt
                                         sh +air-aty-v4i32+ out byte
                                         (air-ais-const-i32 sh c)))))
                          (let ((wm (logior (ash wmask -1) (ash (logand wmask 1) 3))))
                            (declare (type u32 wm))
                            (usseair-sop-store sh out bank num wm))
                          1))))))))

    (defun usseair-sop3-pick (sh sel c0 c1 c2 a0 a1 a2)
      "the SOP3 colour factor selection over three colours' bytes and alphas"
      (declare (type air-shader sh) (type u32 sel c0 c1 c2 a0 a1 a2))
      (cond ((= sel 0) (air-ais-const-f32 sh 0))
            ((= sel 2) c1)
            ((= sel 3) a1)
            ((= sel 4) c0)
            ((= sel 5) a0)
            ((= sel 6) c2)
            (t a2)))

    (defun usseair-sop3 (sh cpu insn)
      "translate SOP3 INSN: three u8 colours' bytes through the colour and alpha factors -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) 0))
             (num (aref *usseair-num* 0))
             (cmod1 (ldb (byte 1 56) insn))
             (cop (ldb (byte 2 52) insn))
             (cmod2 (ldb (byte 1 47) insn))
             (amod1 (ldb (byte 1 46) insn))
             (asel1 (ldb (byte 2 44) insn))
             (dmod (ldb (byte 1 43) insn))
             (aop (ldb (byte 2 41) insn))
             (csel1 (ldb (byte 3 38) insn))
             (csel2 (ldb (byte 3 35) insn)))
        (declare (type u32 bank num cmod1 cop cmod2 amod1 asel1 dmod aop csel1 csel2))
        (if (or (> cop 1) (> aop 1) (= dmod 1) (= csel1 1) (= csel2 1)
                (> bank 4) (and (= bank 4) (> num 3)))
            (progn (setq *usseair-why* 4) 0)
            (let ((s0 (usseair-source-i4 sh cpu 1)))
              (declare (type u32 s0))
              (if (/= *usseair-why* 0)
                  0
                  (let ((s1 (usseair-source-i4 sh cpu 2)))
                    (declare (type u32 s1))
                    (if (/= *usseair-why* 0)
                        0
                        (let ((s2 (usseair-source-i4 sh cpu 3)))
                          (declare (type u32 s2))
                          (if (/= *usseair-why* 0)
                              0
                              (let* ((f0 (usseair-vpck-int-to-f32 sh s0 6 1 15))
                                     (f1 (usseair-vpck-int-to-f32 sh s1 6 1 15))
                                     (f2 (usseair-vpck-int-to-f32 sh s2 6 1 15))
                                     (a0 (air-ais-extractelt sh +air-aty-f32+ f0
                                                             (air-ais-const-i32 sh 3)))
                                     (a1 (air-ais-extractelt sh +air-aty-f32+ f1
                                                             (air-ais-const-i32 sh 3)))
                                     (a2 (air-ais-extractelt sh +air-aty-f32+ f2
                                                             (air-ais-const-i32 sh 3)))
                                     (out (air-ais-undef sh +air-aty-v4i32+)))
                                (declare (type u32 f0 f1 f2 a0 a1 a2 out))
                                (dotimes (c 3)
                                  (let* ((c0 (air-ais-extractelt sh +air-aty-f32+ f0
                                                                 (air-ais-const-i32 sh c)))
                                         (c1 (air-ais-extractelt sh +air-aty-f32+ f1
                                                                 (air-ais-const-i32 sh c)))
                                         (c2 (air-ais-extractelt sh +air-aty-f32+ f2
                                                                 (air-ais-const-i32 sh c)))
                                         (l (air-ais-fop
                                             sh +air-aty-f32+ +air-binop-mul+
                                             (usseair-sop-compl
                                              sh (usseair-sop3-pick sh csel1 c0 c1 c2 a0 a1 a2)
                                              cmod1)
                                             c1))
                                         (r (air-ais-fop
                                             sh +air-aty-f32+ +air-binop-mul+
                                             (usseair-sop-compl
                                              sh (usseair-sop3-pick sh csel2 c0 c1 c2 a0 a1 a2)
                                              cmod2)
                                             c2))
                                         (byte (usseair-vpck-f2i
                                                sh (usseair-sop-op sh cop l r) 6 1)))
                                    (declare (type u32 c0 c1 c2 l r byte))
                                    (setq out (air-ais-insertelt
                                               sh +air-aty-v4i32+ out byte
                                               (air-ais-const-i32 sh c)))))
                                (let* ((zero (air-ais-const-f32 sh 0))
                                       (l (air-ais-fop
                                           sh +air-aty-f32+ +air-binop-mul+
                                           (usseair-sop-compl
                                            sh (case asel1
                                                 (0 zero) (1 a0) (2 a1) (otherwise a2))
                                            amod1)
                                           a1))
                                       (r (air-ais-fop
                                           sh +air-aty-f32+ +air-binop-mul+
                                           (usseair-sop-compl
                                            sh (case csel2
                                                 (0 zero)
                                                 ((2 3) a1)
                                                 ((4 5) a0)
                                                 (otherwise a2))
                                            cmod2)
                                           a2))
                                       (abyte (usseair-vpck-f2i
                                               sh (usseair-sop-op sh aop l r) 6 1)))
                                  (declare (type u32 zero l r abyte))
                                  (setq out (air-ais-insertelt
                                             sh +air-aty-v4i32+ out abyte
                                             (air-ais-const-i32 sh 3))))
                                (usseair-sop-store sh out bank num 15)
                                1))))))))))

    (defun usseair-i8mad-compl (sh x enable)
      "the I8MAD integer complement of X when ENABLE is set"
      (declare (type air-shader sh) (type u32 x enable))
      (if (= enable 1)
          (air-ais-binop sh +air-aty-i32+ +air-binop-sub+
                         (air-ais-const-i32 sh 255) x)
          x))

    (defun usseair-i8mad-pick (sh sel s0 s1 s0a s1a)
      "the I8MAD colour selector over the two colours and their alphas"
      (declare (type air-shader sh) (type u32 sel s0 s1 s0a s1a))
      (cond ((= sel 0) s0)
            ((= sel 1) s1)
            ((= sel 2) s0a)
            (t s1a)))

    (defun usseair-i8mad-clamp (sh v sat)
      "the I8MAD result V wrapped to 8 bits, or clamped to 0..255 when SAT is set"
      (declare (type air-shader sh) (type u32 v sat))
      (if (= sat 1)
          (let* ((lt (air-ais-icmp sh +air-aty-i1+ +air-icmp-slt+ v
                                   (air-ais-const-i32 sh 0)))
                 (gt (air-ais-icmp sh +air-aty-i1+ +air-icmp-sgt+ v
                                   (air-ais-const-i32 sh 255)))
                 (c1 (air-ais-select sh +air-aty-i32+ lt
                                     (air-ais-const-i32 sh 0) v)))
            (declare (type u32 lt gt c1))
            (air-ais-select sh +air-aty-i32+ gt
                            (air-ais-const-i32 sh 255) c1))
          (air-ais-binop sh +air-aty-i32+ +air-binop-and+ v
                         (air-ais-const-i32 sh 255))))

    (defun usseair-v4fneg (sh v)
      "the v4f32 V with each lane's sign bit flipped"
      (declare (type air-shader sh) (type u32 v))
      (let ((bits (air-ais-cast sh +air-aty-v4i32+ +air-cast-bitcast+ v)))
        (declare (type u32 bits))
        (setq bits (air-ais-binop sh +air-aty-v4i32+ +air-binop-xor+ bits
                                  (air-ais-const-v4i32 sh #x80000000 #x80000000
                                                           #x80000000 #x80000000)))
        (air-ais-cast sh +air-aty-v4f32+ +air-cast-bitcast+ bits)))

    (defun usseair-i8mad (sh cpu insn)
      "translate I8MAD INSN: per-channel 8-bit integer multiply-add -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) 0))
             (num (aref *usseair-num* 0))
             (cmod1 (ldb (byte 1 56) insn))
             (cmod2 (ldb (byte 1 47) insn))
             (cmod0 (ldb (byte 1 42) insn))
             (asel0 (ldb (byte 1 41) insn))
             (amod2 (ldb (byte 1 40) insn))
             (amod1 (ldb (byte 1 39) insn))
             (amod0 (ldb (byte 1 38) insn))
             (csel1 (ldb (byte 1 37) insn))
             (csel2 (ldb (byte 1 36) insn))
             (neg (ldb (byte 1 35) insn))
             (csel0 (ldb (byte 2 52) insn))
             (sat (ldb (byte 1 43) insn))
             (s0 (usseair-source-i4 sh cpu 1))
             (s1 (usseair-source-i4 sh cpu 2))
             (s2 (usseair-source-i4 sh cpu 3))
             (out (air-ais-undef sh +air-aty-v4i32+)))
        (declare (type u32 bank num cmod1 cmod2 cmod0 asel0 amod2 amod1 amod0
                       csel1 csel2 neg csel0 sat s0 s1 s2 out))
        (if (/= *usseair-why* 0)
            0
            (let* ((zero (air-ais-const-i32 sh 0))
                   (a0r (air-ais-extractelt sh +air-aty-i32+ s0 (air-ais-const-i32 sh 3)))
                   (a0raw (if (= neg 1) (air-ais-binop sh +air-aty-i32+ +air-binop-sub+ zero a0r) a0r))
                   (a1raw (air-ais-extractelt sh +air-aty-i32+ s1 (air-ais-const-i32 sh 3)))
                   (a2raw (air-ais-extractelt sh +air-aty-i32+ s2 (air-ais-const-i32 sh 3))))
              (declare (type u32 zero a0r a0raw a1raw a2raw))
              (dotimes (c 4)
                (let ((byte 0))
                  (declare (type u32 byte))
                  (if (< c 3)
                      (let* ((x0r (air-ais-extractelt sh +air-aty-i32+ s0 (air-ais-const-i32 sh c)))
                             (x0 (if (= neg 1) (air-ais-binop sh +air-aty-i32+ +air-binop-sub+ zero x0r) x0r))
                             (x1 (air-ais-extractelt sh +air-aty-i32+ s1 (air-ais-const-i32 sh c)))
                             (x2 (air-ais-extractelt sh +air-aty-i32+ s2 (air-ais-const-i32 sh c)))
                             (c0 (usseair-i8mad-compl
                                  sh (usseair-i8mad-pick sh csel0 x0 x1 a0raw a1raw) cmod0))
                             (c1 (usseair-i8mad-compl
                                  sh (if (= csel1 0) x1 a1raw) cmod1))
                             (c2 (usseair-i8mad-compl
                                  sh (if (= csel2 0) x2 a2raw) cmod2))
                             (sum (air-ais-binop
                                   sh +air-aty-i32+ +air-binop-add+
                                   (air-ais-binop sh +air-aty-i32+ +air-binop-mul+ c0 c1)
                                   c2)))
                        (declare (type u32 x0r x0 x1 x2 c0 c1 c2 sum))
                        (setq byte (usseair-i8mad-clamp sh sum sat)))
                      (let* ((aa0 (usseair-i8mad-compl
                                   sh (if (= asel0 0) a0raw a1raw) amod0))
                             (aa1 (usseair-i8mad-compl sh a1raw amod1))
                             (aa2 (usseair-i8mad-compl sh a2raw amod2))
                             (sum (air-ais-binop
                                   sh +air-aty-i32+ +air-binop-add+
                                   (air-ais-binop sh +air-aty-i32+ +air-binop-mul+ aa0 aa1)
                                   aa2)))
                        (declare (type u32 aa0 aa1 aa2 sum))
                        (setq byte (usseair-i8mad-clamp sh sum sat))))
                  (setq out (air-ais-insertelt sh +air-aty-v4i32+ out byte
                                               (air-ais-const-i32 sh c)))))
              (usseair-sop-store sh out bank num 15)
              1))))

    (defun usseair-i8mad2 (sh cpu insn)
      "translate I8MAD2 INSN: per-channel normalized 8-bit fixed-point multiply-add -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (bank (aref (isa.usse::uo-bank o) 0))
             (num (aref *usseair-num* 0))
             (cmod1 (ldb (byte 1 56) insn))
             (cmod2 (ldb (byte 1 47) insn))
             (cmod0 (ldb (byte 1 42) insn))
             (asel0 (ldb (byte 1 41) insn))
             (amod2 (ldb (byte 1 40) insn))
             (amod1 (ldb (byte 1 39) insn))
             (amod0 (ldb (byte 1 38) insn))
             (csel1 (ldb (byte 1 37) insn))
             (csel2 (ldb (byte 1 36) insn))
             (neg (ldb (byte 1 35) insn))
             (csel0 (ldb (byte 2 52) insn))
             (v0 (usseair-source-i4 sh cpu 1))
             (v1 (usseair-source-i4 sh cpu 2))
             (v2 (usseair-source-i4 sh cpu 3))
             (f0 0)
             (f1 0)
             (f2 0)
             (out (air-ais-undef sh +air-aty-v4i32+)))
        (declare (type u32 bank num cmod1 cmod2 cmod0 asel0 amod2 amod1 amod0
                       csel1 csel2 neg csel0 v0 v1 v2 f0 f1 f2 out))
        (if (/= *usseair-why* 0)
            0
            (progn
              (setq f0 (usseair-vpck-int-to-f32 sh v0 6 1 15)
                    f1 (usseair-vpck-int-to-f32 sh v1 6 1 15)
                    f2 (usseair-vpck-int-to-f32 sh v2 6 1 15))
              (when (= neg 1)
                (setq f0 (usseair-v4fneg sh f0)))
              (let* ((a0raw (air-ais-extractelt sh +air-aty-f32+ f0 (air-ais-const-i32 sh 3)))
                     (a1raw (air-ais-extractelt sh +air-aty-f32+ f1 (air-ais-const-i32 sh 3)))
                     (a2raw (air-ais-extractelt sh +air-aty-f32+ f2 (air-ais-const-i32 sh 3))))
                (declare (type u32 a0raw a1raw a2raw))
                (dotimes (c 4)
                  (let ((byte 0))
                    (declare (type u32 byte))
                    (if (< c 3)
                        (let* ((x0 (air-ais-extractelt sh +air-aty-f32+ f0 (air-ais-const-i32 sh c)))
                               (x1 (air-ais-extractelt sh +air-aty-f32+ f1 (air-ais-const-i32 sh c)))
                               (x2 (air-ais-extractelt sh +air-aty-f32+ f2 (air-ais-const-i32 sh c)))
                               (c0 (usseair-sop-compl
                                    sh (usseair-i8mad-pick sh csel0 x0 x1 a0raw a1raw) cmod0))
                               (c1 (usseair-sop-compl
                                    sh (if (= csel1 0) x1 a1raw) cmod1))
                               (c2 (usseair-sop-compl
                                    sh (if (= csel2 0) x2 a2raw) cmod2))
                               (sum (air-ais-fop
                                     sh +air-aty-f32+ +air-binop-add+
                                     (air-ais-fop sh +air-aty-f32+ +air-binop-mul+ c0 c1)
                                     c2)))
                          (declare (type u32 x0 x1 x2 c0 c1 c2 sum))
                          (setq byte (usseair-vpck-f2i sh sum 6 1)))
                        (let* ((aa0 (usseair-sop-compl
                                     sh (if (= asel0 0) a0raw a1raw) amod0))
                               (aa1 (usseair-sop-compl sh a1raw amod1))
                               (aa2 (usseair-sop-compl sh a2raw amod2))
                               (sum (air-ais-fop
                                     sh +air-aty-f32+ +air-binop-add+
                                     (air-ais-fop sh +air-aty-f32+ +air-binop-mul+ aa0 aa1)
                                     aa2)))
                          (declare (type u32 aa0 aa1 aa2 sum))
                          (setq byte (usseair-vpck-f2i sh sum 6 1))))
                    (setq out (air-ais-insertelt sh +air-aty-v4i32+ out byte
                                                 (air-ais-const-i32 sh c)))))
                (usseair-sop-store sh out bank num 15)
                1)))))

    (defun usseair-v2f32 (sh x y)
      "the v2f32 of the scalar f32 ids X and Y"
      (declare (type air-shader sh) (type u32 x y))
      (let ((v (air-ais-undef sh +air-aty-v2f32+)))
        (declare (type u32 v))
        (setq v (air-ais-insertelt sh +air-aty-v2f32+ v x (air-ais-const-i32 sh 0)))
        (air-ais-insertelt sh +air-aty-v2f32+ v y (air-ais-const-i32 sh 1))))

    (defun usseair-v3f32 (sh x y z)
      "the v3f32 of the scalar f32 ids X, Y and Z"
      (declare (type air-shader sh) (type u32 x y z))
      (let ((v (air-ais-undef sh +air-aty-v3f32+)))
        (declare (type u32 v))
        (setq v (air-ais-insertelt sh +air-aty-v3f32+ v x (air-ais-const-i32 sh 0)))
        (setq v (air-ais-insertelt sh +air-aty-v3f32+ v y (air-ais-const-i32 sh 1)))
        (air-ais-insertelt sh +air-aty-v3f32+ v z (air-ais-const-i32 sh 2))))

    (defun usseair-store-typed (sh v bank num ty mask)
      "V's masked f32 components in type TY into BANK at NUM -> 1 or 0"
      (declare (type air-shader sh) (type u32 v bank num ty mask))
      (let ((dtype (usseair-load-type bank ty)))
        (declare (type (unsigned-byte 8) dtype))
        (cond
          ((= dtype 5) (usseair-store sh v bank num mask) 1)
          ((= dtype 4) (usseair-store-f16 sh v bank num mask) 1)
          ((or (= dtype 0) (= dtype 1) (= dtype 2) (= dtype 6) (= dtype 7) (= dtype 8))
           (let ((iv (usseair-vpck-f32-to-int sh v ty 1 mask)))
             (declare (type u32 iv))
             (usseair-store-int sh iv bank num mask dtype)
             1))
          (t (setq *usseair-why* 4) 0))))

    (defun usseair-smp-gather (sh tex bank num n ty xy)
      "gather N components of texture TEX at XY into BANK from NUM in type TY -> 1 or 0"
      (declare (type air-shader sh) (type u32 tex bank num n ty xy))
      (let ((ok 1))
        (declare (type u32 ok))
        (dotimes (comp n)
          (when (= ok 1)
            (let ((gv (air-ais-gather sh tex xy comp))
                  (dst (wrap 32 (+ num (* comp (isa.usse:usse-type-size ty))))))
              (declare (type u32 gv dst))
              (setq ok (usseair-store-typed sh gv bank dst ty 15)))))
        ok))

    (defun usseair-smp (sh cpu o w frag)
      "translate SMP INSN as a texture sample into the destination bank -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type isa.usse::usse-ops o)
               (type (unsigned-byte 64) w) (type u32 frag))
      (let* ((d (+ (ldb (byte 2 42) w) 1))
             (sb (ldb (byte 2 37) w))
             (lod-mode (ldb (byte 2 40) w))
             (fconv (ldb (byte 2 46) w))
             (bank2 (aref (isa.usse::uo-bank o) 2))
             (dep (if (= bank2 isa.usse:+b-sa+)
                      (aref *usseair-dep* (logand (aref (isa.usse::uo-num o) 2) 255))
                      0))
             (unit (if (= dep 0) 0 (- dep 1)))
             (bank (aref (isa.usse::uo-bank o) 0))
             (num (aref *usseair-num* 0)))
        (declare (type u32 d sb lod-mode fconv dep unit bank num)
                 (type (unsigned-byte 8) bank2))
        (if (or (= dep 0) (> d 3) (>= unit 16)
                (and (/= sb 0) (/= sb 1)) (and (= sb 1) (= d 3))
                (> bank 4) (and (= bank 4) (> num 3)))
            (progn (setq *usseair-why* 4) 0)
            (let* ((iface (air-ash-iface sh))
                   (sdim (if (= d 3) (gfx-code shade-dim dim-cube)
                             (gfx-code shade-dim dim-2d)))
                   (format (aref *usseair-tex-format* unit))
                   (n (isa.usse:usse-tex-components format))
                   (ty (case fconv (2 isa.usse:+t-f16+) (3 isa.usse:+t-f32+)
                                (otherwise (isa.usse:usse-tex-component-type format))))
                   (mask (ldb (byte 4 0) (1- (ash 1 n))))
                   (tex (air-ais-tex sh unit))
                   (samp (air-ais-samp sh unit))
                   (implicit (and (= frag 1) (<= lod-mode 1)))
                   (v 0))
              (declare (type shade-iface iface) (type u32 sdim format n ty mask tex samp v))
              (if (or (not (logbitp unit (sif-sampler-used iface)))
                      (/= (aref (sif-sampler-dim iface) unit) sdim))
                  (progn (setq *usseair-why* 4) 0)
                  (let* ((c (usseair-source-v4 sh cpu 1))
                         (x (air-ais-extractelt sh +air-aty-f32+ c (air-ais-const-i32 sh 0)))
                         (y (if (= d 1) (air-ais-const-f32 sh 0)
                                (air-ais-extractelt sh +air-aty-f32+ c (air-ais-const-i32 sh 1))))
                         (z (air-ais-extractelt sh +air-aty-f32+ c (air-ais-const-i32 sh 2))))
                    (declare (type u32 c x y z))
                    (if (/= *usseair-why* 0)
                        0
                        (let ((xy (usseair-v2f32 sh x y))
                              (xyz (usseair-v3f32 sh x y z)))
                          (declare (type u32 xy xyz))
                          (cond
                            ((= sb 1)
                             (setq v (if (/= *usseair-why* 0)
                                         0
                                         (usseair-smp-gather sh tex bank num n ty xy))))
                            ((= lod-mode 3)
                             (if (= d 3)
                                 (let* ((ga (usseair-source-v4 sh cpu 3 0 0))
                                        (gb (usseair-source-v4 sh cpu 3 0 1))
                                        (g0 (air-ais-extractelt sh +air-aty-f32+ ga (air-ais-const-i32 sh 0)))
                                        (g1 (air-ais-extractelt sh +air-aty-f32+ ga (air-ais-const-i32 sh 1)))
                                        (g2 (air-ais-extractelt sh +air-aty-f32+ ga (air-ais-const-i32 sh 2)))
                                        (h0 (air-ais-extractelt sh +air-aty-f32+ gb (air-ais-const-i32 sh 0)))
                                        (h1 (air-ais-extractelt sh +air-aty-f32+ gb (air-ais-const-i32 sh 1)))
                                        (h2 (air-ais-extractelt sh +air-aty-f32+ gb (air-ais-const-i32 sh 2)))
                                        (dx (usseair-v3f32 sh g0 g1 g2))
                                        (dy (usseair-v3f32 sh h0 h1 h2)))
                                   (declare (type u32 ga gb g0 g1 g2 h0 h1 h2 dx dy))
                                   (if (/= *usseair-why* 0)
                                       0
                                       (progn
                                         (setq v (air-ais-sample-cube-grad sh tex samp xyz dx dy))
                                         1)))
                                 (let* ((g (usseair-source-v4 sh cpu 3))
                                        (gx (air-ais-extractelt sh +air-aty-f32+ g (air-ais-const-i32 sh 0)))
                                        (gy (air-ais-extractelt sh +air-aty-f32+ g (air-ais-const-i32 sh 1)))
                                        (gz (air-ais-extractelt sh +air-aty-f32+ g (air-ais-const-i32 sh 2)))
                                        (gw (air-ais-extractelt sh +air-aty-f32+ g (air-ais-const-i32 sh 3))))
                                   (declare (type u32 g gx gy gz gw))
                                   (if (/= *usseair-why* 0)
                                       0
                                       (progn
                                         (setq v (air-ais-sample-grad
                                                  sh tex samp xy
                                                  (usseair-v2f32 sh gx gy)
                                                  (usseair-v2f32 sh gz gw)))
                                         1)))))
                            ((or (= lod-mode 1) (= lod-mode 2))
                             (let ((lv (usseair-source-v4 sh cpu 3))
                                   (lod (air-ais-const-f32 sh 0)))
                               (declare (type u32 lv lod))
                               (if (/= *usseair-why* 0)
                                   0
                                   (progn
                                     (setq lod (air-ais-extractelt sh +air-aty-f32+ lv
                                                                   (air-ais-const-i32 sh 0)))
                                     (if implicit
                                         (progn
                                           (if (= d 3)
                                               (setq v (air-ais-sample-cube sh tex samp xyz 0 lod))
                                               (setq v (air-ais-sample-bias sh tex samp xy lod)))
                                           1)
                                         (let ((lod2 (if (= lod-mode 1) (air-ais-const-f32 sh 0) lod)))
                                           (if (= d 3)
                                               (setq v (air-ais-sample-cube sh tex samp xyz 1 lod2))
                                               (setq v (air-ais-sample-lod sh tex samp xy lod2)))
                                           1))))))
                            (t
                             (if (= d 3)
                                 (progn
                                   (setq v (air-ais-sample-cube sh tex samp xyz (if implicit 0 1) 0))
                                   1)
                                 (progn
                                   (if implicit
                                       (setq v (air-ais-sample sh tex samp xy))
                                       (setq v (air-ais-sample-lod sh tex samp xy (air-ais-const-f32 sh 0))))
                                   1))))
                          (if (= v 0)
                              0
                              (if (= sb 1)
                                  1
                                  (usseair-store-typed sh v bank num ty mask)))))))))))

    (defun usseair-data-buffer (sh)
      "the location of the VLDST data buffer parameter, adding it on first use -> 0 on failure"
      (declare (type air-shader sh))
      (when (= *usseair-data-buf* 0)
        (setq *usseair-data-buf*
              (air-ais-add-param sh +air-ap-buf-dev-rw+ +air-aty-ptr-i32-dev+
                                 +air-data-buffer-slot+ 0)))
      *usseair-data-buf*)

    (defun usseair-vldst-word (sh cpu o k i)
      "the i32 value of word I of VLDST's source slot K"
      (declare (type air-shader sh) (type isa.usse:usse cpu)
               (type isa.usse::usse-ops o) (type (unsigned-byte 4) k) (type u32 i))
      (let* ((bank (aref (isa.usse::uo-bank o) k))
             (num (wrap 32 (+ (aref (isa.usse::uo-num o) k) i))))
        (declare (type (unsigned-byte 8) bank) (type u32 num))
        (cond
          ((= bank isa.usse:+b-imm+) (air-ais-const-i32 sh num))
          ((<= bank 4)
           (air-ais-cast sh +air-aty-i32+ +air-cast-bitcast+
                         (usseair-word sh bank (if (= bank 4) (* 4 num) num))))
          (t (setq *usseair-why* 4) (air-ais-const-i32 sh 0)))))

    (defun usseair-vldst (sh cpu insn)
      "translate VLDST INSN through the VLDST data buffer -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type (unsigned-byte 64) insn))
      (let* ((o (isa.usse::usse-ops cpu))
             (size (isa.usse::ops-vldst o insn))
             (op (ldb (byte 2 59) insn))
             (moe (ldb (byte 1 53) insn))
             (mc (ldb (byte 4 44) insn))
             (dt (ldb (byte 2 36) insn))
             (prim (ldb (byte 1 39) insn))
             (a (usseair-vldst-word sh cpu o 1 0))
             (b0 (usseair-vldst-word sh cpu o 2 0))
             (b (if (/= (aref (isa.usse::uo-bank o) 2) isa.usse:+b-imm+)
                    (air-ais-binop sh +air-aty-i32+ +air-binop-sub+ b0
                                       (air-ais-const-i32 sh #x10000))
                    b0))
             (base (air-ais-binop sh +air-aty-i32+ +air-binop-add+ a b))
             (addr (if (= moe 0)
                       (air-ais-binop sh +air-aty-i32+ +air-binop-add+ base
                                        (air-ais-const-i32 sh 4))
                       base)))
        (declare (type u32 size op moe mc dt prim a b0 b base addr))
        (usseair-nums o 0 1)
        (if (or (and (/= op 1) (/= op 2)) (= dt 3) (/= *usseair-why* 0))
            (progn (when (= *usseair-why* 0) (setq *usseair-why* 4)) 0)
            (if (= op 1)
                (let* ((c (usseair-vldst-word sh cpu o 3 0))
                       (addr2 (air-ais-binop sh +air-aty-i32+ +air-binop-add+ addr c))
                       (bank (if (= prim 1) isa.usse:+b-pa+ isa.usse:+b-temp+))
                       (dest (ldb (byte 7 21) insn))
                       (words (floor (* size (+ mc 1)) 4))
                       (buf (usseair-data-buffer sh)))
                  (declare (type u32 c addr2 bank dest words buf))
                  (if (or (/= *usseair-why* 0) (= buf 0))
                      (progn (when (= *usseair-why* 0) (setq *usseair-why* 4)) 0)
                      (progn
                        (dotimes (i words)
                          (let* ((idx (air-ais-binop sh +air-aty-i32+ +air-binop-add+
                                                     (air-ais-binop sh +air-aty-i32+ +air-binop-lshr+
                                                                    addr2 (air-ais-const-i32 sh 2))
                                                     (air-ais-const-i32 sh i)))
                                 (v (air-ais-buffer-load sh buf +air-aty-i32+
                                                         +air-aty-ptr-i32-dev+ idx 0)))
                            (declare (type u32 idx v))
                            (setf (aref *usseair-bank* (+ (* bank 256) (+ dest i)))
                                  (air-ais-cast sh +air-aty-f32+ +air-cast-bitcast+ v))))
                        1)))
                (let ((words (+ mc 1))
                      (buf (usseair-data-buffer sh)))
                  (declare (type u32 words buf))
                  (if (= buf 0)
                      (progn (setq *usseair-why* 4) 0)
                      (progn
                        (dotimes (i words)
                          (when (= *usseair-why* 0)
                            (let* ((val (usseair-vldst-word sh cpu o 3 i))
                                   (idx (air-ais-binop sh +air-aty-i32+ +air-binop-add+
                                                       (air-ais-binop sh +air-aty-i32+ +air-binop-lshr+
                                                                      addr (air-ais-const-i32 sh 2))
                                                       (air-ais-const-i32 sh i))))
                              (declare (type u32 val idx))
                              (if (= *usseair-why* 0)
                                  (air-ais-buffer-store sh buf +air-aty-i32+
                                                        +air-aty-ptr-i32-dev+ idx val 0)))))
                        (if (= *usseair-why* 0) 1 0))))))))

    (defun usseair-out-index (sh kind idx)
      "the interface output index of output KIND IDX in SH, or #xFFFFFFFF"
      (declare (type air-shader sh) (type (unsigned-byte 8) kind idx))
      (let ((iface (air-ash-iface sh)) (pos 0) (res #xFFFFFFFF) (found 0))
        (declare (type shade-iface iface) (type u32 pos res found))
        (dotimes (s 32)
          (when (and (= found 0) (logbitp s (sif-out-used iface)))
            (if (and (= (aref (sif-out-kind iface) s) kind)
                     (= (aref (sif-out-index iface) s) idx))
                (progn (setq res pos found 1))
                (setq pos (+ pos 1)))))
        res))

    (defun usseair-hand-result (r)
      "a hand lowering's 1/0 result, giving a refusal reason when 0"
      (declare (type u32 r))
      (if (= r 1)
          1
          (progn
            (when (= *usseair-why* 0) (setq *usseair-why* 4))
            0)))

    (defun usseair-emit (sh cpu o w k cls dt dtype intdt bank num mask frag)
      "emit one repeat of the instruction decoded in O for fragment flag FRAG, -> 1 or 0"
      (declare (type air-shader sh) (type isa.usse:usse cpu) (type isa.usse::usse-ops o)
               (type (unsigned-byte 64) w) (type s32 k cls)
               (type (unsigned-byte 8) dt dtype)
               (type u32 intdt bank num mask frag))
      (if (and (>= cls 19) (/= cls 24) (/= cls 25) (/= cls 26) (/= cls 27))
          1
          (progn
            (when (or (= (usseair-v16nmad-p k) 1)
                      (= (usseair-v16nmad-ds-p k) 1)
                      (= k +usseair-nmad16-dot+))
              (air-ais-use-v2f16 sh))
            (cond
              ((= cls 1) (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2)))
              ((= cls 2)
               (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2)
                     (aref *usseair-src* 3) (usseair-source-v4 sh cpu 3))
               (when (or (= k +usseair-vmad2+) (= k +usseair-vmad+))
                 (setf (aref *usseair-src* 1) (usseair-source-v4 sh cpu 1))))
              ((= cls 3)
               (setf (aref *usseair-src* 2) (usseair-source-f32-comp sh cpu 2)))
              ((= cls 4)
               (setf (aref *usseair-src* 2) (usseair-source-i4 sh cpu 2)
                     (aref *usseair-src* 3) (usseair-vbw-src sh cpu w)))
              ((= cls 5)
               (dotimes (s 3)
                 (let ((fv (usseair-source-v4 sh cpu (+ s 1))))
                   (declare (type u32 fv))
                   (setf (aref *usseair-src* (+ s 1))
                         (air-ais-cast sh +air-aty-v4i32+ +air-cast-bitcast+ fv)))))
              ((= cls 6)
               (setf (aref *usseair-src* 1) (usseair-source-i4-comp sh cpu 1)
                     (aref *usseair-src* 2) (usseair-source-i4-comp sh cpu 2)
                     (aref *usseair-src* 3) (usseair-source-i4-comp sh cpu 3)))
              ((or (= cls 8) (= cls 9))
               (setf (aref *usseair-src* 2) (usseair-source-bits sh cpu 2)
                     (aref *usseair-src* 3) (usseair-source-bits sh cpu 3)))
              ((= cls 10)
               (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2)
                     (aref *usseair-src* 3) (usseair-source-v4 sh cpu 3)))
              ((= cls 12)
               (setf (aref *usseair-src* 2) (usseair-source-v4 sh cpu 2)))
              ((or (= cls 11) (>= cls 13)) nil)
              (t
               (setf (aref *usseair-src* 1) (usseair-source-i4 sh cpu 1)
                     (aref *usseair-src* 2) (usseair-source-i4 sh cpu 2)
                     (aref *usseair-src* 3) (usseair-source-i4 sh cpu 3))))
            (if (/= *usseair-why* 0)
                0
                (if (or (= cls 11) (>= cls 13))
                    (cond
                      ((= cls 27) (usseair-hand-result (usseair-smp sh cpu o w frag)))
                      ((= cls 26)
                       (if (/= (ldb (byte 1 41) w) 0)
                           (progn (setq *usseair-why* 4) 0)
                           (progn
                             (setq *usseair-branch-offset* (isa.usse::usse-branch-offset w)
                                   *usseair-branched* 1)
                             1)))
                      ((= cls 25)
                       (let ((di (usseair-out-index sh (gfx-code shade-slot depth) 0)))
                         (declare (type u32 di))
                         (if (or (/= frag 1) (= di #xFFFFFFFF))
                             (progn (setq *usseair-why* 4) 0)
                             (let ((v (usseair-source-v4 sh cpu 1)))
                               (declare (type u32 v))
                               (if (/= *usseair-why* 0)
                                   0
                                   (progn
                                     (setq *usseair-depth*
                                           (air-ais-extractelt sh +air-aty-f32+ v
                                                              (air-ais-const-i32 sh 0))
                                           *usseair-depth-index* di
                                           *usseair-depth-written* 1)
                                     1))))))
                      ((= cls 24)
                       (if (= frag 1)
                           (progn
                             (if (= *usseair-harness* 1)
                                 (air-ais-harness-kill sh)
                                 (air-ais-kill sh))
                             1)
                           (progn (setq *usseair-why* 4) 0)))
                      ((= cls 18) (usseair-hand-result (usseair-i8mad2 sh cpu w)))
                      ((= cls 17) (usseair-hand-result (usseair-i8mad sh cpu w)))
                      ((= cls 16) (usseair-hand-result (usseair-sop3 sh cpu w)))
                      ((= cls 15) (usseair-hand-result (usseair-sop2m sh cpu w)))
                      ((= cls 14) (usseair-hand-result (usseair-sop2 sh cpu w)))
                      ((= cls 13) (usseair-hand-result (usseair-vpck sh cpu w)))
                      (t (usseair-hand-result (usseair-vdual sh cpu w))))
                    (let ((v 0))
                      (declare (type u32 v))
                      (if (= cls 10)
                          (let ((n (if (and (= k +usseair-vdp+)
                                            (/= (isa.usse::uo-smask o) 15))
                                       3 4)))
                            (declare (type u32 n))
                            (setq v (usseair-splat-f32
                                     sh (usseair-dot sh (aref *usseair-src* 2)
                                                     (aref *usseair-src* 3) n))))
                          (if (= cls 12)
                              (let ((a (aref *usseair-src* 2)))
                                (declare (type u32 a))
                                (if (= (air-ais-fragment-p sh) 1)
                                    (if (or (= k +usseair-nmad-dsx+)
                                            (= k +usseair-nmad16-dsx+))
                                        (setq v (air-ais-dfdx sh a))
                                        (setq v (air-ais-dfdy sh a)))
                                    (setq v (air-ais-const-v4f32 sh 0 0 0 0))))
                              (setq v (usseair-plan-src sh k *usseair-src* cpu w))))
                      (cond
                        ((= v 0)
                         (setq *usseair-why* 3)
                         0)
                        ((= cls 9)
                         (let ((chan (ldb (byte 3 +usseair-vtst-chan+) w))
                               (pn (ldb (byte 2 +usseair-vtst-pdst+) w)))
                           (declare (type u32 chan pn))
                           (if (and (< chan 4) (< pn 4))
                               (progn
                                 (setf (aref *usseair-pred* pn)
                                       (air-ais-extractelt
                                        sh +air-aty-i32+ v (air-ais-const-i32 sh chan)))
                                 1)
                               (progn (setq *usseair-why* 3) 0))))
                        (t
                         (let ((bv v))
                           (declare (type u32 bv))
                           (if (or (= cls 5) (and (= cls 8) (= dt 5)))
                               (setq bv (air-ais-cast sh +air-aty-v4f32+ +air-cast-bitcast+ bv)))
                           (cond
                             ((= intdt 1) (usseair-store-int sh bv bank num mask dtype))
                             ((= dtype 4) (usseair-store-f16 sh bv bank num mask))
                             (t (usseair-store sh bv bank num mask)))
                           1)))))))))

    (defun usseair-harness-in (sh)
      "the harness inputs: slots 0-15 PA words 0-63, 16-31 SA words 0-63"
      (declare (type air-shader sh))
      (dotimes (s 32)
        (let* ((v (air-ais-harness-load sh s))
               (bank (if (< s 16) 1 3))
               (base (* 4 (if (< s 16) s (- s 16)))))
          (declare (type u32 v bank base))
          (dotimes (c 4)
            (setf (aref *usseair-bank* (+ (* bank 256) (+ base c)))
                  (air-ais-extractelt sh +air-aty-f32+ v
                                           (air-ais-const-i32 sh c))))))
      nil)

    (defun usseair-harness-out (sh)
      "the harness outputs: slots 0-7 O 0-31, 8-23 temporaries 0-63, 24-27 internal
       registers 0-15, 28 P0-P3 (1.0 bits when set, else zero)"
      (declare (type air-shader sh))
      (dotimes (s 29)
        (let ((v 0))
          (declare (type u32 v))
          (if (= s 28)
              (let ((mask (air-ais-undef sh +air-aty-v4i32+)))
                (declare (type u32 mask))
                (dotimes (p 4)
                  (let ((pv (aref *usseair-pred* p)) (w 0))
                    (declare (type u32 pv w))
                    (if (= pv 0)
                        (setq w (air-ais-const-i32 sh 0))
                        (setq w (air-ais-binop sh +air-aty-i32+ +air-binop-mul+ pv
                                                    (air-ais-const-i32 sh #x3F800000))))
                    (setq mask (air-ais-insertelt sh +air-aty-v4i32+ mask w
                                                        (air-ais-const-i32 sh p)))))
                (setq v (air-ais-cast sh +air-aty-v4f32+ +air-cast-bitcast+ mask)))
              (let ((bank (cond ((< s 8) 2) ((< s 24) 0) (t 4)))
                    (base (cond ((< s 8) (* 4 s)) ((< s 24) (* 4 (- s 8))) (t (* 4 (- s 24))))))
                (declare (type u32 bank base))
                (setq v (usseair-v4 sh bank base))))
          (air-ais-harness-store sh s v)))
      nil)

    (defun usseair-program (sh addr count fragment out)
      "translate the COUNT USSE instructions at ADDR into SH's module, which the caller has begun as a
       stage and whose interface declares its output, and export it: a fragment's colour from the
       parameter bank at OUT (the GXP header's output register), a vertex's clip position from the OUT
       bank -> the module's length, or 0 when nothing was translated or the program was refused"
      (declare (type air-shader sh) (type u32 addr count fragment out))
      (let* ((cpu *usseair-cpu*) (o (isa.usse::usse-ops *usseair-cpu*))
               (w 0) (k 0) (bank 0) (num 0) (mask 0) (v 0))
        (declare (type isa.usse:usse cpu) (type (unsigned-byte 64) w) (type s32 k)
                 (type u32 bank num mask v))
        (setq *usseair-steps* 0 *usseair-refused* 0 *usseair-refused-at* 0 *usseair-why* 0
              *usseair-killed* 0 *usseair-depth* 0 *usseair-depth-written* 0
              *usseair-depth-index* 0 *usseair-branched* 0 *usseair-branch-offset* 0
              *usseair-data-buf* 0)
        (dotimes (i 4096) (setf (aref *usseair-bank* i) 0))
        (dotimes (p 4) (setf (aref *usseair-pred* p) 0))
        (usseair-inc-reset)
        (when (= *usseair-harness* 1) (usseair-harness-in sh))
        (when (and (= *usseair-harness* 0) (= fragment 1) (= (air-ash-reads-color sh) 1))
          (usseair-color-in sh))
        (let ((pc 0) (next 0))
          (declare (type u32 pc next))
          (dotimes (icount count)
            (when (and (< pc count) (= *usseair-why* 0) (= *usseair-killed* 0))
              (setq next (wrap 32 (+ pc 1)) *usseair-branched* 0)
            (setq w (mem-read 64 (wrap 32 (+ addr (* 8 pc))) :le)
                  k (isa.usse:usse-decode w))
            (cond
              ((/= (isa.usse:usse-predicate w) 0)
               (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
              ((= k +usseair-limm+)
               (isa.usse:usse-reset cpu 0)
               (isa.usse:usse-execute cpu w)
               (setq o (isa.usse::usse-ops cpu))
               (usseair-nums o 0 1)
               (setq bank (aref (isa.usse::uo-bank o) 0) num (aref *usseair-num* 0)
                     mask (isa.usse::uo-mask o))
               (if (or (> bank 4) (/= (aref (isa.usse::uo-type o) 0) 8)
                       (and (= bank 4) (> num 3)))
                   (setq *usseair-why* 4 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1))
                   (progn
                     (usseair-store sh (usseair-literal sh w) bank num mask)
                     (setq *usseair-steps* (+ *usseair-steps* 1)))))
              ((= k +usseair-vldst+)
               (isa.usse:usse-reset cpu 0)
               (if (= (usseair-vldst sh cpu w) 1)
                   (setq *usseair-steps* (+ *usseair-steps* 1))
                   (progn
                     (when (= *usseair-why* 0) (setq *usseair-why* 4))
                     (setq *usseair-refused-at* pc
                           *usseair-refused* (+ *usseair-refused* 1)))))
              ((= (usseair-op-class k) 0)
               (setq *usseair-why* 2 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
              (t
               (isa.usse:usse-reset cpu 0)
               (usseair-inc-restore (isa.usse::usse-ops cpu))
               (usseair-dep-restore cpu)
               (isa.usse:usse-execute cpu w)
               (setq o (isa.usse::usse-ops cpu))
               (usseair-inc-save o)
               (let* ((cls (usseair-op-class k))
                      (dt (aref (isa.usse::uo-type o) 0))
                      (dtype (usseair-load-type bank dt))
                      (intdt (usseair-int-type-p dtype))
                      (skip (if (or (= k +usseair-smlsi+) (= k +usseair-smbo+) (= k +usseair-smp+)) 1 0)))
                 (declare (type s32 cls) (type (unsigned-byte 8) dt dtype)
                          (type u32 intdt skip))
                 (usseair-nums o 0 skip)
                 (setq bank (aref (isa.usse::uo-bank o) 0) num (aref *usseair-num* 0)
                       mask (isa.usse::uo-mask o))
                 (cond
                   ((if (or (= cls 9) (>= cls 19))
                        nil
                        (or (> bank 4) (and (= bank 4) (> num 3))
                            (cond ((or (= cls 4) (= cls 6) (= cls 7)) (/= intdt 1))
                                  ((= cls 8) (if (= dt 5) nil (/= intdt 1)))
                                  ((= cls 10)
                                   (if (= k +usseair-nmad16-dot+)
                                       (not (or (= dt 4) (= dt 5)))
                                       (/= dt 5)))
                                  ((= cls 11) (not (or (= dt 4) (= dt 5))))
                                  ((= cls 12)
                                   (if (= (usseair-v16nmad-ds-p k) 1)
                                       (not (or (= dt 4) (= dt 5)))
                                       (/= dt 5)))
                                  ((= cls 13)
                                   (not (or (= dt 0) (= dt 1) (= dt 3) (= dt 4) (= dt 5)
                                            (= dt 6) (= dt 7))))
                                  ((or (= cls 14) (= cls 15) (= cls 16)
                                       (= cls 17) (= cls 18)) (/= dt 6))
                                  ((or (= cls 19) (= cls 20) (= cls 21) (= cls 22) (= cls 23) (= cls 24) (= cls 25) (= cls 26) (= cls 27)) nil)
                                  ((= (usseair-v16nmad-p k) 1) (not (or (= dt 4) (= dt 5))))
                                  (t (/= dt 5)))))
                    (setq *usseair-why* 4 *usseair-refused-at* pc *usseair-refused* (+ *usseair-refused* 1)))
                   (t
                    (let ((ok 1)
                          (rpt (if (>= cls 19) 0 (isa.usse::uo-count o))))
                      (declare (type u32 ok rpt))
                      (dotimes (rep (+ rpt 1))
                        (when (= ok 1)
                          (usseair-nums o rep skip)
                          (let ((num2 (aref *usseair-num* 0)))
                            (declare (type u32 num2))
                            (if (and (= bank 4) (> num2 3))
                                (progn (setq *usseair-why* 4 ok 0))
                                (setq ok (usseair-emit sh cpu o w k cls dt dtype
                                                       intdt bank num2 mask fragment))))))
                      (if (= ok 1)
                          (progn
                            (setq *usseair-steps* (+ *usseair-steps* 1))
                            (when (and (= cls 24) (= *usseair-harness* 1))
                              (setq *usseair-killed* 1)))
                          (progn
                            (when (= *usseair-why* 0) (setq *usseair-why* 4))
                            (setq *usseair-refused-at* pc
                                  *usseair-refused* (+ *usseair-refused* 1))))))))))
              (when (= *usseair-branched* 1)
                (setq next (wrap 32 (+ pc *usseair-branch-offset*))
                      *usseair-branched* 0))
              (setq pc next)))
          (when (and (= *usseair-why* 0) (= *usseair-killed* 0) (< pc count))
            (setq *usseair-why* 4)))
        (if (or (/= *usseair-why* 0) (= *usseair-steps* 0))
            0
            (if (= *usseair-harness* 1)
                (progn
                  (if (= *usseair-killed* 0)
                      (progn
                        (setq *usseair-out* 0)
                        (usseair-harness-out sh))
                      nil)
                  (air-ais-finish sh))
                (progn
                  (if (= fragment 1)
                      (setq *usseair-out* (usseair-v4 sh 1 out))
                      (setq *usseair-out* (usseair-v4 sh 2 0)))
                  (air-ais-out sh 0 *usseair-out*)
                  (when (= *usseair-depth-written* 1)
                    (air-ais-out sh *usseair-depth-index* *usseair-depth*))
                  (air-ais-finish sh))))))
    ))
