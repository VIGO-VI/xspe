;;;; sync.lisp - the nn functions of the family sync with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook sync-sleep-for "_ZNSt3__111this_thread9sleep_forERKNS_6chrono8durationIxNS_5ratioILl1ELl1000000000EEEEE"
  :family sync :ret :void :args ((duration :addr)))

(defhook sync-steady-now "_ZNSt3__16chrono12steady_clock3nowEv"
  :family sync :ret :i64 :args ())

(defhook sync-system-now "_ZNSt3__16chrono12system_clock3nowEv"
  :family sync :ret :i64 :args ())
