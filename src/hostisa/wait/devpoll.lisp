;;;; devpoll.lisp - the run loop's deadline wait by devpoll (XSPE_WAIT_HOST=devpoll), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". Solaris's /dev/poll: the fds written once, ioctl DP_POLL with a millisecond timeout. Declared. The :late numbers are estimates until measured.

(in-package :isel)

(defhostisa wait-devpoll :row ("XSPE_WAIT_HOST" "devpoll"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-devpoll mux-wait :kind :wait :on :kernel :fd t :late 1000000 :p99 1100000)
