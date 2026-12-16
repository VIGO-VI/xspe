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
