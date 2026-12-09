;;;; epoll.lisp - the run loop's deadline wait by epoll (XSPE_WAIT_HOST=epoll), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". Linux's epoll: epoll_ctl once per fd, epoll_pwait2 (Linux 5.11) with a timespec deadline (epoll_wait's milliseconds plus a timerfd before it). Its fds: any but regular files. Declared, compiled only where Linux is (not here). Measured by tests/hostisa/waitlinux.c on a Linux 6.12 host (Debian 13, 6 cores, idle, 2026-12-09): late 77 us (the timer slack, 50 us by default), a wake by an fd 26 us.

(in-package :isel)

(defhostisa wait-epoll :row ("XSPE_WAIT_HOST" "epoll"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-epoll mux-wait :kind :wait :on :kernel :fd t :late 76600 :p99 161000)
