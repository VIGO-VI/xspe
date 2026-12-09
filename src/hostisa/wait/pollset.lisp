;;;; pollset.lisp - the run loop's deadline wait by pollset (XSPE_WAIT_HOST=pollset), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". AIX's pollset_create / pollset_ctl / pollset_poll with a millisecond timeout. Declared. The :late numbers are estimates until measured.

(in-package :isel)

(defhostisa wait-pollset :row ("XSPE_WAIT_HOST" "pollset"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-pollset mux-wait :kind :wait :on :kernel :fd t :late 1000000 :p99 1100000)
