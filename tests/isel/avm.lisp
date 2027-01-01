;;;; avm.lisp - AVM1 -> AVM1, AVM2 -> AVM2, and AVM1 -> AVM2 stack pair tilings (src/isel/avm1.lisp, avm2.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :isel)
(flet ((run-pair (guest host hfn tiles-fn moves-fn gres-fn gprw-fn why-fn)
         (let* ((h (funcall hfn host))
                (ts (insn-pair-tilings guest h
                                       :result gres-fn
                                       :uwidth (lambda (insn)
                                                 (let ((w (funcall gprw-fn (insn-isa insn))))
                                                   (lambda (x) (cond ((and (consp x) (eq (car x) :reg)) w)
                                                                     ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                                                     (t nil))))))))
           (print-pair-tilings guest ts
                               :header (format nil "~(~A -> ~A~): ~D ~(~A~) stack tiles, ~D local/arg moves"
                                               guest host (length (funcall tiles-fn host)) host (length (funcall moves-fn host)))
                               :arrow-dest t
                               :traps-p nil
                               :summary-fn (lambda (rows)
                                             (format t "~(~A~): ~D instructions with one result, ~D covered~%"
                                                     guest (length rows) (count-if #'second rows)))
                               :others-fn (lambda (others)
                                            (declare (ignore others))
                                            (let ((why (make-hash-table)))
                                              (dolist (i (isa-insn-list guest))
                                                (let ((r (funcall why-fn i))) (when r (push (insn-name i) (gethash r why)))))
                                              (dolist (r '(:writes :control :state :sp :unknown))
                                                (format t "no result (~(~A~)): ~D~%" r (length (gethash r why))))))))))
  (run-pair 'isa.avm1::avm1 'isa.avm1::avm1 #'avm1-host #'avm1-tiles #'avm1-moves #'avm1-guest-result #'avm1-gpr-width #'avm1-why-not)
  (run-pair 'isa.avm2::avm2 'isa.avm2::avm2 #'avm2-host #'avm2-tiles #'avm2-moves #'avm2-guest-result #'avm2-gpr-width #'avm2-why-not)
  (run-pair 'isa.avm1::avm1 'isa.avm2::avm2 #'avm2-host #'avm2-tiles #'avm2-moves #'avm1-guest-result #'avm1-gpr-width #'avm1-why-not))
