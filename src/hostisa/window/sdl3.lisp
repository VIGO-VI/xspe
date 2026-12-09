;;;; sdl3.lisp - the sdl3 window back end (XSPE_WINDOW_HOST=sdl3) showing a picture in memory: strict primitives.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. SDL 3's SDL_RenderPresent (window/winsdl.c: the streaming texture's update and the present) is a
;;;; strict primitive: with vsync it blocks to the vblank, without it returns at once; SDL_PumpEvents a poll. No
;;;; stamp of the vblank: the schedule paces (the :pace anchor). Declared, not measured (no SDL 3 kit built here).

(in-package :isel)

(defhostisa sdl3-window
  :row ("XSPE_WINDOW_HOST" "sdl3")
  :clock :monotonic
  :shows-picture t
  :resources ((texture :surface))
  :scanout (:poll pump-events :issue render-present))

(defhostcmd sdl3-window render-present :kind :sync :on :vblank :reads (texture))
(defhostcmd sdl3-window pump-events :kind :poll)
