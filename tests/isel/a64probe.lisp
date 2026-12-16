;;;; a64probe.lisp - what the a64 host of the shared builder offers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(let* ((h (isel-host :a64)) (tiles (funcall (host-entry h :tiles))))
  (format t "a64 host tiles: ~D~%" (length tiles))
  (format t "ops: ~{~A~^ ~}~%" (mapcar (lambda (tl) (getf tl :op)) tiles))
  (format t "kinds: ~{~A~^ ~}~%"
          (remove-duplicates (loop for tl in tiles append (getf tl :okinds)))))
(let ((i (find-insn 'isa.wasm::wasm (find-symbol "I32.ADD" :isa.wasm))))
  (format t "i32.add writes: ~S~%" (guest-writes i (guest-assumptions i))))
