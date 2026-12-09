;;;; port.lisp - the run loop's deadline wait by port (XSPE_WAIT_HOST=port), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". Solaris and illumos event ports: port_associate per fd (one-shot: re-associated after each event), port_getn with a timespec deadline. Declared. The :late numbers are estimates until measured.

(in-package :isel)

(defhostisa wait-port :row ("XSPE_WAIT_HOST" "port"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-port mux-wait :kind :wait :on :kernel :fd t :late 60000 :p99 150000)
