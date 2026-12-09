;;;; sw.lisp - the software rasterizer's picture (XSPE_GPU=sw, the screen resolute) as work of the frame's program.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The raster is the kit's own CPU work, divisible by rows. Its price here is a fill of
;;;; the picture (tests/hostisa/frameloop.c calibrate, fbsd-srv, 2026-12-09: 33.7 us for 640 x 480).

(in-package :isel)

(defhostisa screen :row ("XSPE_GPU" "sw") :resources ((pic :slots 2)))

(defhostcmd screen raster
  :kind :work :writes (pic)
  :cost (:cpu 0 :per ((:pixels 110))))        ; ns a thousand pixels
