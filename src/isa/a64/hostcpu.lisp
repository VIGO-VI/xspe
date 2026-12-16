;;;; hostcpu.lisp - the A64 host CPU's model (HOST): the features cmake/hostcpu.c found.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A build is made for the machine that runs its kit (README, "Builds are specific to the building system"). On
;;;; an A64 host its features are read at configure time (cmake/hostcpu.cmake: AT_HWCAP, AT_HWCAP2, the SVE vector
;;;; length and the tagged-address state) and loaded as one form, from <build>/gen/hostcpu.lisp:
;;;;
;;;;   (defmodel host :family a64 :isa a64 :role :host :vendor "Arm"
;;;;     :hwcap #xefffffff :hwcap2 #x805ef3ff :sve-vl 16 :tagged-addr #x1
;;;;     :source "native" :features (:fp16 :lse :dotprod :sve :sve2 :i8mm :bf16 :mte ...))
;;;;
;;;; core's CPU model mechanism (docs/norm.md, topic 9): the model named HOST of role :host is the build CPU. The
;;;; guest's model is the ISA's (ISA-MODEL) and stays so: these helpers ask for HOST by name. A feature the tree
;;;; does not describe yet (SVE2, i8mm, MTE: src/isa/a64/README.md) is still a fact of the host, so a later
;;;; description can use it without a new probe.

(in-package :isa.a64)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun a64-host-model ()
    "the building CPU's A64 model (HOST)"
    (let ((m (find-model 'host nil)))
      (unless (and m (eq (getf m :family) 'a64))
        (error "no A64 build CPU: load <build>/gen/hostcpu.lisp (cmake/hostcpu.cmake)"))
      'host))

  (defun a64-host-features ()
    "the building CPU's A64 feature keywords, or :all"
    (model-features (a64-host-model)))

  (defun a64-host-has-p (feature)
    "does the building CPU have FEATURE?"
    (model-has-all (a64-host-model) (list feature)))

  (defun a64-host-prop (key)
    "the building CPU's property KEY (an error when it has none)"
    (model-prop (a64-host-model) key))

  (defun a64-host-sve-vl ()
    "the building CPU's SVE vector length in bytes, or 0 without SVE"
    (or (getf (find-model (a64-host-model)) :sve-vl) 0))

  (defun a64-host-mte-p ()
    "are tagged addresses enabled on the building CPU? (MTE)"
    (plusp (or (getf (find-model (a64-host-model)) :tagged-addr) 0))))
