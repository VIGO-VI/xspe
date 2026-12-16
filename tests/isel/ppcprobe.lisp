;;;; ppcprobe.lisp - what the ppc host layer offers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((h (isel-host :ppc)) (tiles (funcall (host-entry h :tiles))))
  (format t "ppc host tiles: ~D~%" (length tiles))
  (format t "ops: ~{~A~^ ~}~%" (mapcar (lambda (tl) (getf tl :op)) tiles))
  (format t "kinds: ~{~A~^ ~}~%"
          (remove-duplicates (loop for tl in tiles append (getf tl :okinds)))))
