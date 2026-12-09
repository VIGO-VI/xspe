;;;; rawinput.lisp - the input host rawinput (Windows, declared: no resolute yet): WM_INPUT on the window's pump
;;;; thread, GetRawInputBuffer there; forced: the messages come on the thread that owns the window.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "Input back ends". The pump's calls as commands; :delivers what reaches the guest side
;;;; (hidsolve, src/lib/hidpath.lisp: (device :form :stream|:events|:sample :encoding :by CALL :cost (:ops N)));
;;;; :thread (:forced WAY) where the platform runs it. Costs marked estimate are not measured.

(in-package :isel)

(defhostisa input-rawinput :row ("XSPE_INPUT_HOST" "rawinput") :pump hidb-pump :events 2
  :thread (:forced :helper)
  :delivers ((keyboard :form :events :encoding :pc-set1 :by get-raw-input-buffer :cost (:ops 6))  ; MakeCode
             (pointer :form :events :encoding :abstract :by get-raw-input-buffer :cost (:ops 6))
             (pad :form :stream :encoding :hid-report :by get-raw-input-buffer :cost (:ops 20))))

(defhostcmd input-rawinput get-raw-input-buffer :kind :issue :cost (:cpu 3000 :p99 10000))   ; estimate
(defhostcmd input-rawinput hidb-pump :kind :poll :cost (:cpu 200 :p99 800))   ; estimate: the handoff's copy
