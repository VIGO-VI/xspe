;;;; gcnair.lisp - GCN's ALU opcodes -> AIR: each lane body covered by AIR operations, as plans.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The pair front-end of GCN (src/isa/gcn, the PS4's shader ISA) as a
;;;; guest and AIR (src/isa/air) as a host. The guest reading is
;;;; guest-gcn.lisp's: one lane's value write over its sources. The host
;;;; tiles are the AIR host layer's integer or float set (air.lisp), priced
;;;; by the AIR cost model. The cheapest cover of each lane body becomes a
;;;; plan, and the plan is kept only when prove-same proves it against the
;;;; GCN semantics. A covering that refutes is not a covering: the opcode is
;;;; named as uncovered, not kept with a wrong plan.
;;;;
;;;; The 64-bit opcodes (two dwords), the mask writes (VCC, EXEC), the moves
;;;; and the memory, branch and image opcodes are not one 32-bit lane value,
;;;; so they are named as the translator's work.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(gcn-air-host gcn-air-tilings print-gcnair-tilings prove-gcnair print-gcnair-proofs))

  (defun gcn-air-tiles (kind)
    "the AIR host's tiles for a lane of KIND that the builder can write, the shifts unguarded
     because the GCN masks their count"
    (let ((tiles (remove-if-not (lambda (tile) (assoc (getf tile :op) *air-emit-ops* :test #'equal))
                                (if (eq kind :f32)
                                    (append (air-float-tiles *air-fenv*) (air-int-tiles))
                                    (air-int-tiles)))))
      (if (eq kind :u32)
          (mapcar (lambda (tile)
                    (if (member (getf tile :op) '("shl" "lshr" "ashr") :test #'equal)
                        (tile-unguarded tile)
                        tile))
                  tiles)
          tiles)))

  (defun gcn-air-host (kind)
    "the AIR host table for a lane of KIND, as spuair.lisp's is for the SPU"
    (list :tiles (lambda () (gcn-air-tiles kind))
          :leaf-p #'air-leaf-p
          :cost #'air-tile-cost
          :operand #'gpu-operand-value
          :alternatives (and (eq kind :f32) #'air-scalar-alternatives)
          :emitter #'air-emit-step))

  (defvar *gcnair-tilings* nil)
  (defvar *gcnair-proofs* nil)

  (defun gcn-air-top-p (form name)
    "1 when FORM is a top-level (NAME ...) write"
    (and (consp form) (symbolp (car form)) (string= (symbol-name (car form)) name)))

  (defun gcn-air-d-write-p (sem)
    "1 when SEM's body has a top-level (GCN-D V) write"
    (dolist (f (isa.gcn:gcns-body sem) nil)
      (when (and (gcn-air-top-p f "GCN-D") (= (length f) 2)) (return t))))

  (defun gcn-air-scc-write-p (sem)
    "1 when SEM writes SCC and writes no D: a compare, whose value is the SCC result"
    (and (not (gcn-air-d-write-p sem))
         (let ((found nil))
           (dolist (f (isa.gcn:gcns-body sem) nil)
             (when (and (gcn-air-top-p f "GCN-SET-SCC") (= (length f) 2)) (setq found t)))
           found)))

  (defun gcn-air-scc-read-p (x)
    "1 when X reads (GCN-SCC); the translator has no bank for a later consumer until it is wired"
    (cond ((atom x) nil)
          ((and (consp x) (symbolp (car x)) (string= (symbol-name (car x)) "GCN-SCC")) t)
          (t (dolist (y x nil) (when (gcn-air-scc-read-p y) (return t))))))

  (defun gcn-air-copy-p (sem)
    "SEM's whole value write is one source register's value, (GCN-D (GCN-S N)): a copy, not a
     compare (which writes SCC) and not a legacy MAC, whose description is (GCN-D (GCN-S 0))
     although the hardware reads the destination (D = D * S0 + S1), so covering it would silently
     drop the multiply-accumulate until tools/gcngen/sem.c carries the erratum"
    (let ((b (isa.gcn:gcns-body sem)))
      (and (consp b) (null (cdr b)) (consp (car b))
           (eq (car (car b)) 'isa.gcn::gcn-d)
           (let ((v (second (car b))))
             (and (consp v) (null (cddr v)) (eq (car v) 'isa.gcn::gcn-s)
                  (integerp (second v))
                  (not (eq (isa.gcn:gcns-name sem) 'isa.gcn::v_mac_legacy_f32)))))))

  (defun gcn-air-compute ()
    "the proved coverings and the proofs. The superoptimizer is off here: its snip makes a masked
     shift count a free variable, and a free count is what a bounded evaluator cannot carry (the
     plain cover keeps the mask)."
    (let ((out nil) (proofs nil) (*isel-superopt-enabled* nil))
      (dolist (sem (isa.gcn:gcn-sem-list) (progn (setq *gcnair-proofs* (nreverse proofs)) (nreverse out)))
        (when (= (isa.gcn:gcns-width sem) 32)
          (multiple-value-bind (params body sources kind) (gcn-lane-map sem)
            (when params
              (let ((x (first (lane-tilings (list sem)
                                            (lambda (s)
                                              (multiple-value-bind (p b a k) (gcn-lane-map s)
                                                (declare (ignore k))
                                                (values p b a)))
                                            (gcn-air-host kind) kind))))
                (when (and x (second x))
                  (let ((back (mapcar #'cons (fourth x) (fifth x))))
                    (if (and (consp (third x)) (eq (car (third x)) :leaf))
                        ;; a copy: the plan is the source itself, at no cost, and the check is
                        ;; that the described body IS that source and nothing else
                        (if (gcn-air-copy-p sem)
                            (let ((plan (list (list :leaf
                                                    (list :s (or (position (second (third x))
                                                                           (fourth x) :test #'equal)
                                                                 0))))))
                              (push (list (isa.gcn:gcns-name sem)
                                          (list :proved :lemma "identity: the value is its source"))
                                    proofs)
                              (push (list (isa.gcn:gcns-name sem) kind 0 plan plan) out))
                            (push (list (isa.gcn:gcns-name sem) kind nil nil nil) out))
                        (let* ((plan (sublis-leaves back (third x)))
                               (host (catch 'unprovable
                                       (host-plan-expr (leaves-back plan (mapcar #'cons sources params))
                                                       (gcn-air-host kind))))
                               (r (if (and (consp host) (eq (car host) :unsupported))
                                      host
                                      (prove-same body host
                                                  :fields (mapcar (lambda (p) (cons p 32)) params)))))
                          (if (eq (car r) :proved)
                              (progn
                                (push (list (isa.gcn:gcns-name sem) r) proofs)
                                (push (list (isa.gcn:gcns-name sem) kind (second x)
                                            (sublis back (plan-ssa-kinds (third x))) plan)
                                      out))
                              (push (list (isa.gcn:gcns-name sem) kind nil nil nil) out))))))))))))))

  (defun gcn-air-tilings ()
    "for each 32-bit GCN opcode with a value write: (name kind cost ssa plan), cost nil when no
     AIR tile covers it or the covering refutes"
    (or *gcnair-tilings* (setq *gcnair-tilings* (gcn-air-compute))))

  (defun print-gcnair-tilings ()
    "the proved coverings, one a line, then the count and the declared gaps"
    (let ((ts (gcn-air-tilings)) (*print-pretty* nil))
      (dolist (x ts)
        (when (third x)
          (format t "~(~A~) ~(~A~) [~D]~{ ~S~}~%" (first x) (second x) (third x) (fourth x))))
      (format t "gcn -> air: ~D 32-bit value writes, ~D covered by AIR operations~%"
              (length ts) (count-if #'third ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'third ts)))))

  (defun prove-gcnair ()
    "((name status microseconds) ...) for every kept GCN covering by AIR"
    (gcn-air-tilings)
    *gcnair-proofs*)

  (defun print-gcnair-proofs ()
    (let ((r (prove-gcnair)))
      (prove-report "gcn -> air" r)
      (dolist (x r)
        (unless (eq (car (second x)) :proved)
          (error "gcn -> air: ~A is ~A" (first x) (second x))))))
