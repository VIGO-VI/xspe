;;;; guest-gcn.lisp - the GCN's ALU semantics read as one lane's map: what the AIR pair matches.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A GCN opcode's semantics (src/isa/gcn/gen/sem.lisp) is a list of
;;;; statements, the value write (GCN-D V) among them. V is one lane's
;;;; expression over the sources (GCN-S i), the old destination (GCN-D),
;;;; SCC, VCC and the literals. Read here as a lane body over those leaves,
;;;; it is what the AIR pair covers with air.lisp's tiles. The SCC and VCC
;;;; writes are status flags the GPU does not model, so they are dropped and
;;;; named, as the SPU's FPSCR writes are.
;;;;
;;;; The 64-bit opcodes (two dwords), the compare writes (VCC, EXEC) and the
;;;; memory, branch and image opcodes are not one 32-bit lane value, so they
;;;; have no reading here and stay the translator's work.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(gcn-lane-map gcn-lane-kind gcn-source-leaf-p))

  (defun gcn-source-leaf-p (x)
    "a source form of a GCN lane's semantics"
    (and (consp x) (symbolp (car x))
         (member (symbol-name (car x))
                 '("GCN-S" "GCN-D" "GCN-SCC" "GCN-VCC" "GCN-EXEC" "GCN-LANE" "GCN-K" "GCN-SIMM16")
                 :test #'string=)))

  (defun gcn-lane-value (body)
    "the value of BODY's (GCN-D V) write, or its (GCN-SET-SCC V) write when it writes no D"
    (let ((scc nil))
      (dolist (f body nil)
        (when (and (consp f) (symbolp (car f)) (= (length f) 2))
          (cond ((string= (symbol-name (car f)) "GCN-D")
                 (return-from gcn-lane-value (second f)))
                ((string= (symbol-name (car f)) "GCN-SET-SCC") (setq scc (second f))))))
      scc))

  (defun gcn-collect-sources (x out)
    (cond ((atom x) out)
          ((eq (car x) 'quote) out)
          ((gcn-source-leaf-p x) (if (member x out :test #'equal) out (append out (list x))))
          (t (dolist (y (cdr x) out) (setq out (gcn-collect-sources y out))))))

  (defun gcn-lane-kind (body)
    "the lane kind of BODY: :f32 when it reads a float primitive, else :u32"
    (if (gpu-float-form-p body) :f32 :u32))

  (defun gcn-default-nan-tree (body)
    "BODY with each core float primitive in a default-NaN ISA wrapped by FP-DEFAULT-NAN-BODY"
    (cond ((atom body) body)
          ((eq (car body) 'quote) body)
          (t (let ((form (cons (car body) (mapcar #'gcn-default-nan-tree (cdr body)))))
               (fp-default-nan-body 'isa.gcn::gcn form)))))

  (defun gcn-lane-map (sem)
    "-> lane params, the lane body, the source forms and the lane kind of SEM's (GCN-D V) write,
     or nil when it has no value write"
    (let* ((value (gcn-lane-value (isa.gcn:gcns-body sem))))
      (when value
        (let* ((sources (gcn-collect-sources value nil))
               (params (loop for i from 0 below (length sources) collect (intern (format nil "S~D" i) :isel)))
               (body (sublis (mapcar #'cons sources params) value :test #'equal))
               (kind (gcn-lane-kind body))
               ;; the covered f32 ops whose described body reads core float primitives:
               ;; their NaN rule is GCN's declared default (src/isa/gcn/fpmode.lisp)
               (body (if (member (isa.gcn:gcns-name sem)
                                 '(isa.gcn::v_add_f32 isa.gcn::v_sub_f32
                                   isa.gcn::v_subrev_f32 isa.gcn::v_mul_f32
                                   isa.gcn::v_trunc_f32 isa.gcn::v_rndne_f32
                                   isa.gcn::v_mul_legacy_f32))
                         (gcn-default-nan-tree body)
                         body)))
          (values params body sources kind))))))

;;; ---- the AIR host's lane cover and emitter ------------------------------------------------
;;; The AIR host layer is loaded only in builds with AIR as a host, so these definitions exist only
;;; there. The GCN -> SPIR-V pair (gcnspv.lisp) loads this file without them.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (when (fboundp 'air-int-tiles)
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
      "the AIR host table for a lane of KIND, as guest-spu.lisp's is for the SPU"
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
                                (push (list (isa.gcn:gcns-name sem) kind nil nil nil) out)))))))))))))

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

    ;; the GCN register files hold 32-bit patterns; an f32 plan's sources are bitcast from those
    ;; bits and its result back to them, as the AIR instructions require typed operands
    (defun gcnair-cast (kind lanes form)
      "FORM, an AIR id of bits, as the operand of KIND (bitcast to f32)"
      (if (eq kind :f32) (air-bitcast-form :f32 lanes form) form))

    (defun gcnair-uncast (kind lanes form)
      "FORM, the result of KIND (f32), as the 32-bit pattern the GCN register file holds"
      (if (eq kind :f32) (air-bitcast-form :u32 lanes form) form))

    (define-air-emitter gcnair-plan gcn-air-tilings (name kind cost ssa plan)
      :coerce gcnair-cast :result-coerce gcnair-uncast)))
