;;;; rsxairemit.lisp - the RSX guest onto AIR: the generated emitter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The plans are rsxair.lisp's. DEFINE-AIR-EMITTER turns each plan into a
;;;; case of RSXAIR-PLAN, the function a vertex translator calls at run time.
;;;; A step's kinds are kept (PLAN-SSA-KINDS), so AIR-EMIT-STEP writes each
;;;; instruction at its own type; a leaf is resolved by the caller's LEAF
;;;; function, which gives the AIR id of the RSX operand it names.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun rsx-air-lane-const-form (x kind)
    "the AIR vector constant of the 32-bit integer X at KIND"
    (case kind
      (:f32 `(isa.air::ais-const-v4f32 sh ,x ,x ,x ,x))
      (:u32 `(isa.air::ais-const-v4i32 sh ,x ,x ,x ,x))
      (:bool (if (= x 0)
                 `(isa.air::ais-icmp sh isa.air::+aty-v4i1+ isa.air::+icmp-eq+
                                     (isa.air::ais-const-v4i32 sh 1 1 1 1)
                                     (isa.air::ais-const-v4i32 sh 0 0 0 0))
                 `(isa.air::ais-icmp sh isa.air::+aty-v4i1+ isa.air::+icmp-eq+
                                     (isa.air::ais-const-v4i32 sh 0 0 0 0)
                                     (isa.air::ais-const-v4i32 sh 0 0 0 0))))
      (otherwise (error "rsxair: no lane constant of kind ~S" kind))))

  (defun rsx-air-lane-plan-kind (plan)
    "the result kind of a lane plan: its root operation's kind, or a branch's when it is static"
    (case (car plan)
      (:leaf :f32)
      (:static (or (and (third plan) (rsx-air-lane-plan-kind (third plan)))
                   (and (fourth plan) (rsx-air-lane-plan-kind (fourth plan)))
                   :f32))
      (:op (third plan))
      (otherwise :f32)))

  (defun rsx-air-lane-form (plan lane &optional (kind :f32))
    "the AIR builder form for PLAN, a lane plan on the vector LANE producing KIND"
    (labels ((emit (p k)
               (case (car p)
                 (:leaf
                  (let ((x (second p)))
                    (cond ((eq x lane) x)
                          ((integerp x) (rsx-air-lane-const-form x k))
                          (t (error "rsxair: unknown lane leaf ~S" x)))))
                 (:static
                  (let ((then (third p)) (else (fourth p)))
                    (unless (and then else)
                      (error "rsxair: a static choice has an uncovered branch"))
                    (list 'if (second p) (emit then k) (emit else k))))
                 (:op
                  (destructuring-bind (op rk okinds &rest subs) (cdr p)
                    (let ((args (loop for s in subs for sub-kind in okinds
                                      collect (emit s sub-kind))))
                      (air-emit-step (list* '%v op rk okinds args) 'sh (air-lane-code rk 4)))))
                 (otherwise (error "rsxair: unknown plan node ~S" p)))))
      (emit plan kind)))

  (defun rsx-air-vec-form (plan)
    "the AIR builder form for PLAN, a vector plan of the RSX DEFVECs"
    (labels ((form (p)
               (ecase (car p)
                 (:vleaf (second p))
                 (:vstatic
                  (let ((then (third p))
                        (else (fourth p)))
                    (unless (and then else)
                      (error "rsxair: a static vector choice has an uncovered branch"))
                    (list 'if (second p) (form then) (form else))))
                 (:shuffle
                  `(let ((%v ,(form (second p)))
                         (%s ,(third p)))
                     (isa.air::ais-swizzle sh %v %s)))
                 (:merge
                  `(let ((%o ,(form (second p)))
                         (%n ,(form (third p)))
                         (%m ,(fourth p)))
                     (isa.air::ais-merge sh %o %n %m)))
                 (:select
                  `(let ((%c ,(form (second p)))
                         (%n ,(form (third p)))
                         (%o ,(form (fourth p))))
                     (isa.air::ais-select sh isa.air::+aty-v4f32+ %c %n %o)))
                 (:lanes
                  (let* ((lplan (second p))
                         (vplan (third p))
                         (lane (fourth p))
                         (kind (rsx-air-lane-plan-kind lplan)))
                    `(let ((,lane ,(form vplan)))
                       ,(rsx-air-lane-form lplan lane kind)))))))
      (form plan)))

  (defmacro define-rsx-air-lanes ()
    `(progn
       ,@(mapcar (lambda (name)
                   (multiple-value-bind (params body) (rsx-air-lane-body name)
                     (declare (ignore body))
                     (multiple-value-bind (cost plan) (rsx-air-lane-plan name)
                       (unless cost (error "rsxair: no cover of lane function ~S" name))
                       (let ((miss (rsx-air-lane-uncovered plan)))
                         (when miss (error "rsxair: lane function ~S has no cover where ~S" name miss)))
                       (let ((lane (first params)))
                         `(defun ,(intern (format nil "RSXAIR-LANE-~A" (symbol-name name)) :isel) (sh ,@params)
                            ,(format nil "~(~A~) on the v4f32 ~(~A~), as matched (cost ~D)" name lane cost)
                            (declare (type isa.air::air-shader sh) (type u32 ,lane)
                                     (type u8 ,@(rest params))
                                     (ignorable ,@(rest params)))
                            ,(rsx-air-lane-form plan lane :f32))))))
                 *rsx-air-lanes*)))

  (define-rsx-air-lanes)

  (defmacro define-rsx-air-vecs ()
    `(progn
       ,@(mapcar (lambda (name)
                   (multiple-value-bind (cost plan params) (rsx-air-vec-plan name)
                     (unless cost (error "rsxair: no cover of vector function ~S" name))
                     `(defun ,(intern (format nil "RSXAIR-VEC-~A" (symbol-name name)) :isel)
                          (sh ,@(mapcar #'first params))
                        ,(format nil "~(~A~) on v4f32 ids, as matched (cost ~D)" name cost)
                        (declare (type isa.air::air-shader sh)
                                 ,@(mapcar (lambda (p)
                                             `(type ,(if (eq (second p) 'vec4) 'u32 (second p)) ,(first p)))
                                           params)
                                 (ignorable ,@(mapcar #'first params)))
                        ,(rsx-air-vec-form plan))))
                 *rsx-air-vecs*)))

  (define-rsx-air-vecs)

  (defun rsx-air-source (form)
    "the form that reads source FORM from the SOURCES array; a constant leaf is a v4f32 constant"
    (cond
      ((integerp form) `(isa.air::ais-const-v4f32 sh ,form ,form ,form ,form))
      ((and (consp form)
            (member (symbol-name (car form)) '("VP-SRC" "FP-SRC" "VP-SRCX" "FP-SRCX") :test #'string=))
       (let ((k (second form)))
         (if (member (symbol-name (car form)) '("VP-SRCX" "FP-SRCX") :test #'string=)
             `(isa.air::ais-swizzle sh (aref sources ,k) 0)
             `(aref sources ,k))))
      (t 0)))

  (define-air-emitter rsxair-plan rsx-air-emit-plans (isa name cost ssa sources)
    :params (sh plan sources) :kind plan :source rsx-air-source))
