;;;; refuse-bifrost.lisp - a Bifrost model (v7) has no Valhall decoder: asking for its instructions is refused, naming why.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.mali)

(format t "model ~(~A~): Valhall decoder ~:[absent~;present~]~%" (mali-model) (va-model-p))
(va-instructions)
