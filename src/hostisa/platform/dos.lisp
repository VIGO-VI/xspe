;;;; dos.lisp - the MS-DOS host (XSPE_PLATFORM=dos): its display's vblank and waits, as a command ISA. Declared.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. No threads, no kernel wait: the run loop's deadline wait is a poll of the clock (and of the
;;;; display's retrace) until the deadline. The display: the VGA's vertical retrace bit (port 3DAh bit 3, the only
;;;; vblank there is, read by a poll), or VBE 3.0's scheduled flip (function 4F07h, BL 02h: the display start set at
;;;; the next retrace; 4F07h BL 04h reads whether it happened). Declared, not measured (86Box: tools/dosload).

(in-package :isel)

(defhostisa dos
  :row ("XSPE_PLATFORM" "dos")
  :clock :pit
  :shows-picture t
  :resources ((vram :slots 2) (crtc :surface))
  :sources ((retrace :kind :periodic :latch-real 100000 :latch-real-verified nil))
  :scanout (:source retrace :complete poll-retrace :poll poll-retrace :issue vbe-schedule-flip))

(defhostcmd dos vbe-schedule-flip
  :kind :issue :operands ((page :slot)) :writes (crtc) :gives flipped :holds (vram :until flipped))   ; 4F07h BL 02h
(defhostcmd dos vbe-flip-done :kind :poll :takes flipped)                                         ; 4F07h BL 04h
(defhostcmd dos poll-retrace :kind :poll :takes flipped)                                          ; in al, 3DAh: bit 3
;; the run loop's waits: no thread to hand to; the deadline wait polls the clock
(defhostcmd dos helper-handoff :kind :issue :cost (:cpu 1000000000))   ; none: priced out
(defhostcmd dos mux-wait :kind :wait :on :kernel :late 0 :p99 55000)   ; a poll of the PIT: its tick
(defhostcmd dos kernel-wait :kind :wait :on :kernel :cost (:cpu 0))
