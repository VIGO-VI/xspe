;;;; sdl3.lisp - the input host XSPE_INPUT_HOST=sdl3 (tools/ctil/resolute/sdl3/hidsdl.c).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "Input back ends". The pump's calls as commands; :delivers what reaches the guest side
;;;; (hidsolve, src/lib/hidpath.lisp: (device :form :stream|:events|:sample :encoding :by CALL :cost (:ops N)));
;;;; :thread (:forced WAY) where the platform runs it. Costs marked estimate are not measured.

(in-package :isel)

(defhostisa input-sdl3 :row ("XSPE_INPUT_HOST" "sdl3") :pump hidb-pump :events 2
  ;; SDL's own event thread on some platforms (Android, the web): forced there; on unix the pump is ours
  :thread (:forced nil)
  :delivers ((keyboard :form :events :encoding :usage :by hidb-pump :cost (:ops 8))
             (pointer :form :events :encoding :abstract :by hidb-pump :cost (:ops 6))
             (pad :form :sample :encoding :abstract :by hidb-pump :cost (:ops 24))))

;; SDL_PumpEvents dominates (6 us, the coordinator's figure for SDL 3 on X11); the pads' reads after it
(defhostcmd input-sdl3 sdl-pump-events :kind :poll :fd t :cost (:cpu 6000 :p99 14000))
(defhostcmd input-sdl3 pad-read :kind :poll :cost (:cpu 500 :p99 1000))          ; estimate
(defhostcmd input-sdl3 hidb-pump :kind :poll :fd t :cost (:cpu 6500 :p99 15000) :splits ((sdl-pump-events) (pad-read)))
