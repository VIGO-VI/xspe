;;;; hmodel.lisp - the build's models of its host (cmake/buildmodel.cmake): host-model, host-dynamic-p, host-model-case
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;; first without <build>/gen/buildmodel.lisp (every family native), then with what cmake/buildmodel.cmake writes
;; for a partial build (the CPU at x86-64-v2, the GPU dynamic); each a constant when it expands

(in-package :core)

(defun show-host-models ()
  (format t "cpu ~(~A~) gpu ~(~A~) window ~(~A~)~%" (host-model :cpu) (host-model :gpu) (host-model :window))
  (format t "dynamic cpu ~A gpu ~A~%" (host-dynamic-p :cpu) (host-dynamic-p :gpu))
  (format t "case ~A~%" (host-model-case :gpu (:dynamic "run-time checks") (:native "probed") (t "baseline"))))
(show-host-models)

(defmodel host-facts :role :facts :build-model "native"
  :cpu :x86-64-v2
  :gpu :dynamic
  :window :native)
(defun show-host-models-2 ()
  (format t "cpu ~(~A~) gpu ~(~A~) window ~(~A~)~%" (host-model :cpu) (host-model :gpu) (host-model :window))
  (format t "dynamic cpu ~A gpu ~A~%" (host-dynamic-p :cpu) (host-dynamic-p :gpu))
  (format t "case ~A~%" (host-model-case :gpu (:dynamic "run-time checks") (:native "probed") (t "baseline")))
  (format t "cpu case ~A~%" (host-model-case :cpu ((:x86-64-v2 :x86-64-v3) "a level") (t "other"))))
(show-host-models-2)
