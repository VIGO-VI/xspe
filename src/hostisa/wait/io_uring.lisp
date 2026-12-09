;;;; io_uring.lisp - the run loop's deadline wait by io_uring (XSPE_WAIT_HOST=io_uring), as a command ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "The deadline wait". Linux's io_uring (5.1; POLL_ADD multishot 5.13): each fd's IORING_OP_POLL_ADD and an IORING_OP_TIMEOUT for the deadline (or LINK_TIMEOUT) in the SQ ring, one io_uring_enter to submit and wait, completions read from the CQ ring with no syscall; reads and recvs of the woken fds submitted in the same enter. Gated by the build model (native: the running kernel's features; dynamic: epoll when io_uring_setup fails). Declared: no Linux here, and FreeBSD's linuxulator has no io_uring. Measured by tests/hostisa/waitlinux.c (raw io_uring_setup / io_uring_enter, the rings mmapped, an absolute TIMEOUT) on a Linux 6.12 host (Debian 13, idle, 2026-12-09): late 29 us, a wake by an fd 28 us; the kit's framewait.h has no io_uring branch yet (refused at build).

(in-package :isel)

(defhostisa wait-io_uring :row ("XSPE_WAIT_HOST" "io_uring"))

;; the frame's one wait: its lateness past the deadline (median, p99), ns
(defhostcmd wait-io_uring mux-wait :kind :wait :on :kernel :fd t :late 29000 :p99 108000)
