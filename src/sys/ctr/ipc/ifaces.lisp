;;;; ifaces.lisp - the 3DS's IPC interfaces that ScarletNX's CTR .swipc files first declared.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Their commands are declared where their bodies are (DEFCTR-COMMAND, src/sys/ctr/service); the other
;;;; interfaces, in their services' files. First taken from ScarletNX's CTR .swipc files ([SCARLETNX]).

(in-package :sys.ctr.hle)

(defctr-interface "snx::ctr::srv" :services ("srv:") :commands ())
(defctr-interface "snx::ctr::apt_wire" :services ("APT:S") :commands ())
(defctr-interface "snx::ctr::fs_wire" :services ("fs:USER") :commands ())
(defctr-interface "snx::ctr::file_wire" :services () :commands ())
(defctr-interface "snx::ctr::hid" :services ("hid:USER") :commands ())
(defctr-interface "snx::ctr::irrst" :services ("ir:rst") :commands ())
(defctr-interface "snx::ctr::ptm" :services ("ptm:sysm") :commands ())
