;;;; pp6000.lisp - the peripheral processor of the CDC 6000 series (6400, 6500, 6600, 6700).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C6000HR] (not read: its scans have no text), [C170HR] for the PP
;;;; instructions the Cyber 170 keeps, [DTCYBER] for what the two differ in:
;;;; 4096 words, A of 18 bits, twelve channels (0-13), the exchange jump
;;;; 26 with the monitor forms MXN and MAN of the CEJ/MEJ option (ops.lisp)
;;;; *(unverified against [C6000HR])*.

(in-package :isa.cdc12)

(defcdc12 pp6000
  :doc "CDC 6000 series PP: A of 18 bits, twelve channels"
  :line :pp :awidth 18 :wwidth 12 :banks 1 :pstep :binary :channels 12
  :features ())
