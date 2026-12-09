;;;; dos.lisp - the input host XSPE_INPUT_HOST=dos (tools/ctil/resolute/dos/hiddos.c): the 8042 by the loader's
;;;; IRQ 1 ring, the gameport at 201h. The keyboard IRQ is forced (the hardware's); the gameport's axes are a
;;;; timing loop (fire 201h, count until each axis bit drops), the expensive part, up to ~1.1 ms at full scale.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "Input back ends". The pump's calls as commands; :delivers what reaches the guest side
;;;; (hidsolve, src/lib/hidpath.lisp: (device :form :stream|:events|:sample :encoding :by CALL :cost (:ops N)));
;;;; :thread (:forced WAY) where the platform runs it. Costs marked estimate are not measured.

(in-package :isel)

(defhostisa input-dos :row ("XSPE_INPUT_HOST" "dos") :pump hidb-pump :events 2
  ;; forced: IRQ 1 fills the ring whatever the schedule (an interrupt, not a thread: no handoff); the pump
  ;; that reads the ring and the gameport is placed by the solver like any other
  :producer (:irq 1 :fills kbd-ring-read)
  :delivers ((keyboard :form :stream :encoding :pc-set1 :by kbd-ring-read :cost (:ops 4))
             (keyboard :form :events :encoding :usage :by hidb-pump :cost (:ops 10))
             (pad :form :sample :encoding :abstract :by hidb-pump :cost (:ops 16))))

(defhostcmd input-dos kbd-ring-read :kind :poll :cost (:cpu 300 :p99 600))        ; estimate, a 486: the ring's bytes
(defhostcmd input-dos joy-buttons :kind :poll :cost (:cpu 1000 :p99 1500))        ; estimate: one inb 201h on ISA
(defhostcmd input-dos joy-axes :kind :poll :cost (:cpu 600000 :p99 1100000))      ; estimate: the RC timing loop
(defhostcmd input-dos hidb-pump :kind :poll :cost (:cpu 601300 :p99 1102100)
  :splits ((kbd-ring-read) (joy-buttons) (joy-axes)))
