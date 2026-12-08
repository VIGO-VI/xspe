;;;; sys.lisp - the IA-64 system instructions: privileged at CPL 3, refused at CPL 0 (the machine's work), and the few an application may use.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; This description is the application level ([ITANIUM] Vol. 1): no
;;;; translation, no interruption delivery, no control registers. The
;;;; instructions of Vol. 2 that only privilege level 0 may run are a
;;;; Privileged Operation fault at another level, as the architecture says,
;;;; and refused (+refused-system+) at level 0, where a machine would have
;;;; to give them meaning. Those an application may run:
;;;;
;;;;   probe.r, probe.w (.fault)   every address readable and writable: 1
;;;;                               (the machine's translation would answer)
;;;;   mov r1=pmd[r3]              refused: the performance monitors
;;;;   epc                         refused: the promotion pages
;;;;   br.ia                       refused (branch.lisp): IA-32
;;;;   mov r1=psr                  privileged (only psr.um is the user's)

(in-package :isa.ia64)

(defmacro privileged ()
  `(if (/= (reg-field psr cpl) 0)
       (raise :privileged)
       (refuse +refused-system+)))

(defia64 ("rfi" "bsw" "ssm" "rsm" "itc" "itr" "ptc" "ptr" "tak" "thash" "ttag" "tpa" "vmsw") :any (privileged))
(defia64 ("mov") (:r1 :psr) (privileged))
(defia64 ("mov") (:psr.l :r2) (privileged))
(defia64 ("mov") (:r1 :cr3) (privileged))
(defia64 ("mov") (:cr3 :r2) (privileged))
(defia64 ("mov") (:rr_r3 :r2) (privileged))
(defia64 ("mov") (:r1 :rr_r3) (privileged))
(defia64 ("mov") (:pkr_r3 :r2) (privileged))
(defia64 ("mov") (:r1 :pkr_r3) (privileged))
(defia64 ("mov") (:dbr_r3 :r2) (privileged))
(defia64 ("mov") (:r1 :dbr_r3) (privileged))
(defia64 ("mov") (:ibr_r3 :r2) (privileged))
(defia64 ("mov") (:r1 :ibr_r3) (privileged))
(defia64 ("mov") (:pmc_r3 :r2) (privileged))
(defia64 ("mov") (:r1 :pmc_r3) (privileged))
(defia64 ("mov") (:pmd_r3 :r2) (privileged))
(defia64 ("mov") (:msr_r3 :r2) (privileged))
(defia64 ("mov") (:r1 :msr_r3) (privileged))
(defia64 ("mov") (:r1 :pmd_r3) (refuse +refused-system+))
(defia64 ("epc") :any (refuse +refused-system+))

;; probe (M38, M39, M40): the target 1, or no fault
(defia64 ("probe") (:r1 :r3 :r2)
  (check-gr-target r1)
  (when (or (= (gnat r3) 1) (= (gnat r2) 1)) (raise :nat-consumption))
  (set-gr r1 1 0))
(defia64 ("probe") (:r1 :r3 :immu2)
  (check-gr-target r1)
  (when (= (gnat r3) 1) (raise :nat-consumption))
  (set-gr r1 1 0))
(defia64 ("probe") (:r3 :immu2)
  (when (= (gnat r3) 1) (raise :nat-consumption)))

;; the data access hints (9500): mov dahr = imm16 a hint; mov r1=dahr[r3]
;; reads 0 *(unverified)*
(defia64 ("mov") (:dahr3 :immu16))
(defia64 ("mov") (:r1 :dahr_r3)
  (check-gr-target r1)
  (set-gr r1 0 0))
