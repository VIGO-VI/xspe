;;;; select.lisp - the run loop's deadline wait by select (XSPE_WAIT_HOST=select), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". select(2), the oldest floor (4.2BSD): an fd_set each call, FD_SETSIZE fds at most, the deadline a timeval. Its fds: any below FD_SETSIZE. Measured by tests/hostisa/waitlate.c on fbsd-srv (FreeBSD 15, load 20, 2026-12-09), each timeout asked 1/16 short and waited again (the kernel's 5 % allowed deviation).

(in-package :isel)

(defhostisa wait-select :row ("XSPE_WAIT_HOST" "select"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-select mux-wait :kind :wait :on :kernel :fd t :late 3100 :p99 1040000)
