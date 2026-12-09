;;;; none.lisp - the input host XSPE_INPUT_HOST=none: no device, slot 0 a pad with nothing pressed.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "Input back ends". The pump's calls as commands; :delivers what reaches the guest side
;;;; (hidsolve, src/lib/hidpath.lisp: (device :form :stream|:events|:sample :encoding :by CALL :cost (:ops N)));
;;;; :thread (:forced WAY) where the platform runs it. Costs marked estimate are not measured.

(in-package :isel)

(defhostisa input-none :row ("XSPE_INPUT_HOST" "none") :pump hidb-pump :events 0
  :delivers ((pad :form :sample :encoding :abstract :by hidb-pump :cost (:ops 1))))

(defhostcmd input-none hidb-pump :kind :poll :cost (:cpu 40 :p99 90))     ; estimate: a function call and a clear
