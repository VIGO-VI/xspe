;;;; cdc7600.lisp - the CDC 7600 central processor: the 6600's instructions, LCM in place of ECS.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C7600RM] *(unverified: the manual is not read yet)*. The 7600 keeps the
;;;; 6600's computational instructions; its block copies with large core
;;;; memory (011, 012), RX and WX on LCM (014, 015), its exchange exit
;;;; (013) and its input/output multiplexer are not described here: they
;;;; are refused (cdc60-refused).

(in-package :isa.cdc60)

(defcdc60 cdc7600
  :doc "CDC 7600 central processor (computational instructions)"
  :series :s7600 :rawidth 18
  :features (:lcm :ecsword))
