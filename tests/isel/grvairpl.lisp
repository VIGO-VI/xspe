;;;; grvairpl.lisp - the AIR back end's plans' kinds (isel_grvair): expanded by grvexp.lisp, bounded, or of no form.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(format t "expanded:~{ ~A~}~%"
        (loop for row in (grv-kind-list) for k from 1
              when (= (aref *grvair-expanded* k) 1) collect (first row)))
