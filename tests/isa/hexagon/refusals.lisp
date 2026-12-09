;;;; refusals.lisp - the instructions the description of one model refuses (hex-refusal-count, printed).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.hexagon)

(hex-refusal-count nil t)
(format t "hvx ~D~%" (hex-refusal-count '+refused-hvx+))
