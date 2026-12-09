;;;; x11_xinput.lisp - the input host XSPE_INPUT_HOST=x11_xinput (tools/ctil/resolute/hid/hidx11.c on main): events parsed from
;;;; the window's own X connection. The read is the window's (host_win_pump drains the connection once); this
;;;; table adds no read of its own, only the parse: its pump is a :poll sharing the window's fd.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "Input back ends". The pump's calls as commands; :delivers what reaches the guest side
;;;; (hidsolve, src/lib/hidpath.lisp: (device :form :stream|:events|:sample :encoding :by CALL :cost (:ops N)));
;;;; :thread (:forced WAY) where the platform runs it. Costs marked estimate are not measured.

(in-package :isel)

(defhostisa input-x11_xinput :row ("XSPE_INPUT_HOST" "x11_xinput") :pump hidb-pump :events 2 :shares-read (:window win-pump)
  :delivers ((keyboard :form :events :encoding :x-keycode :by hidb-pump :cost (:ops 6))   ; evdev code + 8
             (pointer :form :events :encoding :abstract :by hidb-pump :cost (:ops 6))))

(defhostcmd input-x11_xinput hidb-pump :kind :poll :fd t :cost (:cpu 300 :p99 1200))   ; estimate: the parse alone
