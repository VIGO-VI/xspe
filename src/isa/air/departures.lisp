;;;; departures.lisp - Apple Metal AIR departures from IEEE 754-2008 (#3988, VIGO-VI/xspe#46).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Measured hardware departures where Metal's AIR intrinsics differ from the
;;;; specification in src/isa/air/flt.lisp.

(in-package :isa.air)

(defdeparture isa.air "air.fmin" (a b)
  :driver "apple-metal" :versions "*" :off t
  :seen "Apple M5, macOS 27.2.1 (VIGO-VI/xspe#46): air.fmin(+0.0, -0.0) returned +0.0 instead of minNum's -0.0")

(defdeparture isa.air "air.fmax" (a b)
  :driver "apple-metal" :versions "*" :off t
  :seen "Apple M5, macOS 27.2.1 (VIGO-VI/xspe#46): air.fmax(+0.0, -0.0) returned -0.0 instead of maxNum's +0.0")
