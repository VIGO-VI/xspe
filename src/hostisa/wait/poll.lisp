;;;; poll.lisp - the run loop's deadline wait by poll (XSPE_WAIT_HOST=poll), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". poll(2), the portable floor (every Unix since SVR3; HP-UX and old SysV have only this): the fds in a pollfd array each call, the deadline in milliseconds with the rest slept (clock_nanosleep). Its fds: any. Measured by tests/hostisa/waitlate.c on fbsd-srv (FreeBSD 15, load 20, 2026-12-09), each timeout asked 1/16 short and waited again (the kernel's 5 % allowed deviation).

(in-package :isel)

(defhostisa wait-poll :row ("XSPE_WAIT_HOST" "poll"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-poll mux-wait :kind :wait :on :kernel :fd t :late 1900 :p99 1190000)
