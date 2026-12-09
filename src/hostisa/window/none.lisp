;;;; none.lisp - no window system (XSPE_WINDOW_HOST=none): a picture offscreen (--headless, --dump-frames).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. Nothing is scanned out: the picture is kept for a shot or a dump. The schedule paces.

(in-package :isel)

(defhostisa none-window
  :row ("XSPE_WINDOW_HOST" "none")
  :shows-picture t
  :scanout (:issue keep-picture))

(defhostcmd none-window keep-picture :kind :issue :cost (:cpu 0))
