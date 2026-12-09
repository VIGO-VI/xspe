;;;; refuse-isa.lisp - a model's other shader ISA is refused, naming why: Valhall's on a Bifrost model, Bifrost's on a Valhall one.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.mali)

(format t "model ~(~A~): Valhall decoder ~:[absent~;present~], Bifrost decoder ~:[absent~;present~]~%" (mali-model)
        (va-model-p) (bi-model-p))
(if (va-model-p) (bi-states :fma) (va-instructions))
