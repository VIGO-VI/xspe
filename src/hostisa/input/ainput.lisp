;;;; ainput.lisp - the input host XSPE_INPUT_HOST=ainput (tools/ctil/resolute/android/ainput.c on main): the
;;;; activity's AInputQueue drained without a wait (hasEvents, getEvent, preDispatchEvent, finishEvent).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "Input back ends". The pump's calls as commands; :delivers what reaches the guest side
;;;; (hidsolve, src/lib/hidpath.lisp: (device :form :stream|:events|:sample :encoding :by CALL :cost (:ops N)));
;;;; :thread (:forced WAY) where the platform runs it. Costs marked estimate are not measured.

(in-package :isel)

(defhostisa input-ainput :row ("XSPE_INPUT_HOST" "ainput") :pump hidb-pump :events 2
  :delivers ((keyboard :form :events :encoding :android-keycode :by drain-queue :cost (:ops 8))
             (touch :form :events :encoding :abstract :by drain-queue :cost (:ops 10))
             (pad :form :events :encoding :android-axis :by drain-queue :cost (:ops 12))))

(defhostcmd input-ainput drain-queue :kind :poll :fd t :cost (:cpu 4000 :p99 20000))   ; estimate (binder-free, IME first)
(defhostcmd input-ainput hidb-pump :kind :poll :fd t :cost (:cpu 4000 :p99 20000) :splits ((drain-queue)))
