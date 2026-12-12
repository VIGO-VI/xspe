;;;; usseair.lisp - USSE programs -> AIR: each USSE operation covered by AIR operations, as plans.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pair front-end of the PS Vita's USSE (src/isa/usse) as a guest and
;;;; AIR (src/isa/air) as a host, as ussespv.lisp is for SPIR-V. The guest
;;;; reading is guest-usse.lisp's, written once for both pairs; the host tiles
;;;; are the AIR host layer's integer and float sets (air.lisp), priced by the
;;;; AIR cost model, with the bitcasts between a float lane and its bits. The
;;;; cheapest cover of each lane body becomes a plan, and the static choices
;;;; on the decoded types are kept as ussespv.lisp keeps them.
;;;;
;;;; A host op the AIR builder cannot write is not a tile (air.lisp's
;;;; *AIR-EMIT-OPS*), so the cover cannot choose one. The operations left
;;;; uncovered are named, not silently dropped.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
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
                    (or (and (eq kind :u32) (member expr leaves)) (and (member kind '(:u32 :f32)) (usseair-const-p expr))))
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
    "PLAN's value (a lane) on BINDINGS ((variable value) ...: the lane variables, the fields, the static
     leaves as variables), each step its operation's AIR semantics (src/isa/air, under *AIR-FENV*),
     each static choice evaluated; :none where a choice has no plan"
    (labels ((ty (k) (ecase k (:f32 'isa.air::f32) (:u32 'isa.air::i32) (:bool 'isa.air::i1)))
             (static (form) (eval `(let ,bindings (declare (ignorable ,@(mapcar #'first bindings))) ,form)))
             (value (p)
               (cond ((null p) (throw 'none :none))
                     ((eq (car p) :leaf) (let ((x (second p)))
                                           (cond ((integerp x) x)
                                                 ((assoc x bindings) (second (assoc x bindings)))
                                                 (t (ldb (byte 32 0) (static x))))))
                     ((eq (car p) :static) (value (if (static (second p)) (third p) (fourth p))))
                     (t (destructuring-bind (op rkind okinds &rest subs) (cdr p)
                          (let ((fn (eval `(function ,(isa.air:air-sem-lambda op (ty rkind) :ops (mapcar #'ty okinds)
                                                                                    :fenv *air-fenv*)))))
                            (apply fn (mapcar #'value subs))))))))
      (catch 'none (value plan)))))
