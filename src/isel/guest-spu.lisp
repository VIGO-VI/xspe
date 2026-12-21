;;;; guest-spu.lisp - the SPU's semantics read as lane maps: what both roles (guest and host) match.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An SPU instruction whose semantics is a 32-bit lane map (VMAP) is read
;;;; here as lane variables and a lane body over its operands. The SPU -> SPIR-V
;;;; pair (spuspv.lisp) and the SPU -> AIR cover (guest-spu.lisp's AIR section) both cover this
;;;; one reading; files.cmake loads this file before either pair, and before
;;;; the SPU host layer, so the reading is written once.
;;;;
;;;; The FPSCR's writes (the float instructions' status flags) are not part
;;;; of the lane map: a GPU does not model the SPU's float status, so they are
;;;; dropped and counted as a declared gap, never as a silent wrong value.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(fpscr-write-p spu-lane-map-body spu-lane-map))

  (defun fpscr-write-p (form)
    "a write of the SPU's FPSCR (the float instructions' status flags): the
     register (:rf fpscr) as CANON reads it"
    (and (consp form) (eq (car form) 'setf) (consp (second form))
         (eq (car (second form)) :rf) (string= (symbol-name (second (second form))) "FPSCR")))

  (defun spu-lane-map-body (insn)
    "INSN's body canonical, progns flattened, without its FPSCR flag writes:
     a covering here gives the lane values, the status flags of the
     extended-range float instructions (fa, csflt, frest ...) are not
     modelled on the GPU"
    (labels ((flat (f) (if (and (consp f) (eq (car f) 'progn)) (mapcan #'flat (cdr f)) (list f))))
      (remove-if #'fpscr-write-p (mapcan #'flat (insn-canon insn)))))

  (defun spu-lane-map (insn)
    "-> lane variables, lane body and operands of INSN's 32-bit lane map
     (LANE-MAP of its one write, the FPSCR's apart), or nil"
    (let ((v (lane-write (spu-lane-map-body insn))))
      (and v (lane-map v (mapcar (lambda (f) (cons (first f) (third f))) (insn-fields insn)))))))

;;; ---- the AIR host's lane cover -------------------------------------------------------------
;;; The AIR host layer is loaded only in builds with AIR as a host, so these definitions exist only
;;; there. The SPU -> SPIR-V pair (spuspv.lisp) loads this file without them.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (when (fboundp 'air-int-tiles)
    (export '(spu-air-tiles spu-air-host spu-air-tilings print-spu-air-tilings
              prove-spu-air print-spu-air-proofs))

    (defun spu-air-tiles (&optional (lanes 4))
      "the AIR host's integer and boolean tiles at LANES that the builder can write"
      (remove-if-not (lambda (tile) (assoc (getf tile :op) *air-emit-ops* :test #'equal))
                     (air-int-tiles lanes)))

    (defun spu-air-alternatives (expr kind)
      "the scalar alternatives of the SPU AIR host: the core vocabulary and a narrow sign extension"
      (append (vocabulary-alternatives expr kind)
              (air-wrap-product-alternatives expr kind)
              (air-narrow-sext-alternatives expr kind)))

    (defun spu-air-host (&optional (lanes 4))
      "the AIR host table for a lane of words, as spv.lisp's :spv-int is for SPIR-V"
      (list :tiles (lambda () (spu-air-tiles lanes))
            :leaf-p #'air-leaf-p
            :cost #'air-tile-cost
            :operand #'gpu-operand-value
            :alternatives #'spu-air-alternatives
            :emitter #'air-emit-step))

    (defun spu-air-tilings (&optional (lanes 4))
      "for each SPU 32-bit lane map: (name cost ssa plan), cost nil when the AIR
       tiles cover none (LANE-TILINGS), its lane variables back to the guest
       operands"
      (mapcar (lambda (x)
                (destructuring-bind (insn cost plan params args) x
                  (let ((back (mapcar #'cons params args)))
                    (list (insn-name insn) cost (sublis back (and cost (plan-ssa-kinds plan)))
                          (and cost (sublis-leaves back plan))))))
              (lane-tilings (isa-insn-list 'isa.spu::spu) #'spu-lane-map (spu-air-host lanes) :u32)))

    (defun print-spu-air-tilings ()
      "the AIR coverings, one a line, then the count and the declared gaps"
      (let ((ts (spu-air-tilings)) (*print-pretty* nil))
        (dolist (x ts)
          (when (second x)
            (format t "~(~A~) [~D]~{ ~S~}~%" (first x) (second x) (third x))))
        (format t "spu -> air: ~D 32-bit lane maps, ~D covered by AIR operations~%"
                (length ts) (count-if #'second ts))
        (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts)))))

    (defun prove-spu-air ()
      "((name status microseconds) ...) for every SPU lane covering by AIR"
      (loop for (name cost ssa plan) in (spu-air-tilings)
            when plan
              collect (multiple-value-bind (r us)
                          (timed
                            (multiple-value-bind (params body args)
                                (spu-lane-map (find-insn 'isa.spu::spu name))
                              (let ((host (catch 'unprovable
                                            (host-plan-expr (leaves-back plan (mapcar #'cons args params))
                                                            (spu-air-host)))))
                                (if (eq (car host) :unsupported)
                                    host
                                    (prove-same `(wrap 32 ,body) `(wrap 32 ,host)
                                                :fields (mapcar (lambda (p) (cons p 32)) params))))))
                        (list name r us))))

    (defun print-spu-air-proofs ()
      (prove-report "spu -> air" (prove-spu-air)))

    (define-air-emitter spuair-plan spu-air-tilings (name cost ssa plan))))
