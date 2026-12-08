;;;; cdc160.lisp - the CDC 160: 4096 words, the 12-bit one's complement accumulator, 62 instructions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [CDC160PM]: one bank of 4096 12-bit words, the A and P registers, the
;;;; modes n d i f b; 03 and 14-17 are the logical sum. How P advances is
;;;; not said there: taken as the 160-A's *(unverified)*.

(in-package :isa.cdc12)

(defcdc12 cdc160
  :doc "CDC 160: 4096 words, A of 12 bits, the logical sum"
  :line :c160 :awidth 12 :wwidth 12 :banks 1 :pstep :ones :channels 1
  :features (:lsum))
