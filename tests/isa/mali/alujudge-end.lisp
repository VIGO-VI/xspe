;;;; alujudge-end.lisp - the counts of tests/isa/alujudge.lisp on the Mali semantics, after NIR's folds.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.mali)

(nir-judge:judge-report
 (format nil "model ~(~A~) (v~D, flush-to-zero mode ~D: ~A)" (mali-model) (mali-arch) *mali-judge-ftz*
         (ecase *mali-judge-ftz* (0 "preserve subnormals") (1 "DX11, 32-bit flushed") (2 "always"))))
(format t "folds of operations no way writes on the model:~:[ none~;~:*~:{ ~A ~D~}~]~%"
        (mapcar (lambda (c) (list (car c) (cdr c))) (nir-judge:judge-unwritten)))
(format t "operations of the map NIR's folds did not reach:~:[ none~;~:*~{ ~A~}~]~%"
        (loop for row in *mali-alu-map*
              unless (member (first row) (nir-judge:judge-ops) :test #'string=) collect (first row)))
(when (> (nir-judge:judge-count :bad) 0)
  (error "~D values disagree with NIR's folds" (nir-judge:judge-count :bad)))
