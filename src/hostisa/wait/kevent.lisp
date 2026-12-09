;;;; kevent.lisp - the run loop's deadline wait by kevent (XSPE_WAIT_HOST=kevent), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". kqueue's kevent (FreeBSD, the other BSDs, macOS): EVFILT_READ changes and the wait in one call; the deadline its timespec timeout (EVFILT_TIMER's NOTE_NSECONDS the other form). Its fds: the X connection, OSS's and ALSA's poll descriptors, a DRM fd, evdev, sockets, pipes. Measured by tests/hostisa/waitlate.c on fbsd-srv (FreeBSD 15, load 20, 2026-12-09), each timeout asked 1/16 short and waited again (the kernel's 5 % allowed deviation).

(in-package :isel)

(defhostisa wait-kevent :row ("XSPE_WAIT_HOST" "kevent"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-kevent mux-wait :kind :wait :on :kernel :fd t :late 3600 :p99 28000)
