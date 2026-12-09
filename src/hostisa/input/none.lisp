;;;; none.lisp - the input host (XSPE_INPUT_HOST=none): hidb_pump as a poll.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, docs/hid.md. hidb_pump (tools/ctil/resolute/hid/hid.c) reads the devices without waiting: a
;;;; poll, nothing to schedule beyond its price (the guest's own poll samples the state).
;;;; Its price: see :cost.

(in-package :isel)

(defhostisa input-none :row ("XSPE_INPUT_HOST" "none"))

(defhostcmd input-none hidb-pump :kind :poll :cost (:cpu 40 :p99 90))     ; measured: see docs/hostisa.md, "hidb_pump"
