;;;; package.lisp - the ISA.AGAL package: the shader programs of Flash Player's Stage3D.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :isa.agal
  (:use :cl :core)
  (:export
    #:agal #:agal-execute #:agal-word #:agal-src #:+agal-head+ #:+agal-token+ #:+agal-varying+ #:+agal-depth+
    ;; the check of a program (check.lisp)
    #:agal-check #:*agal-token* #:*agal-operand* #:*agal-value* #:*agal-stage* #:*agal-samplers* #:*agal-derives*
    #:*agal-kills* #:*agal-reads*
    ;; runs (run.lisp)
    #:agal-run #:agal-run-quad #:*agal-quad* #:agal-lane
    ;; compile time
    #:agal-assemble))
