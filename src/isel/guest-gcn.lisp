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
