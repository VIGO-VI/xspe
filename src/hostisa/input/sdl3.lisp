;;;; sdl3.lisp - the input host (XSPE_INPUT_HOST=sdl3): hidb_pump as a poll.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, docs/hid.md. hidb_pump (tools/ctil/resolute/hid/hid.c) reads the devices without waiting: a
;;;; poll, nothing to schedule beyond its price (the guest's own poll samples the state).
;;;; Its price: see :cost.

(in-package :isel)

(defhostisa input-sdl3 :row ("XSPE_INPUT_HOST" "sdl3"))

(defhostcmd input-sdl3 hidb-pump :kind :poll :fd t :cost (:cpu 3000 :p99 12000))   ; SDL_PumpEvents + the pads: declared
