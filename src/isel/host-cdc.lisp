;;;; host-cdc.lisp - what the CDC hosts share (src/isel/c12.lisp, c60.lisp, c48.lisp, c16.lisp): the one's complement axioms of the e-graph.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Loaded before each CDC host layer (XSPE_ISEL_FAMILY_cdc12 and _cdc60
;;;; are cdc). The axioms are true for every integer (DEFAXIOM: they only
;;;; steer the search, PROVE-SAME proves what it extracts), so any host's
;;;; saturation may use them; tests/isel/c12.lisp proves each instance at
;;;; 12, 18 and 60 bits.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; The complement of an n-bit word is its xor with n ones, the
  ;; lognot under the wrap; the subtractive adder's A - B - borrow
  ;; ([CDC160ARM] 2-1, src/isa/cdc12/state.lisp's OC-SUB) is A + not B +
  ;; the carry out, the end-around adder's spelling, which a two's
  ;; complement host's add-with-carry tiles cover.
  (defaxiom oc-ones (w) (ones w) (- (ash 1 w) 1) :when w)
  (defaxiom oc-xor-ones (w x m) (wrap w (logxor x m)) (wrap w (lognot x))
    :when (and w m (= m (1- (ash 1 w)))) :both t)
  (defaxiom oc-sub-borrow (a b) (- a b (b2i (< a b))) (+ a (lognot b) (- 1 (b2i (< a b)))) :both t))
