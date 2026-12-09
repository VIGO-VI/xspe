;;;; io.lisp - the external equipment of a CDC 1604, with none attached: a machine defines these again.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C1604RM] chapter 3: EXF 0 selects (an equipment's code, a channel's
;;;; selections), EXF 7 senses (full exit when the condition holds), EXF 1-6
;;;; starts buffer channel j at the address, INT and OUT move a block
;;;; through the selected equipment. The internal codes (faults, channel
;;;; active) are the CPU's own (sem.lisp); these are the rest:
;;;;
;;;;   (cdc48-exf-select cpu code)   nil: no equipment, the selection is lost
;;;;   (cdc48-exf-sense cpu code)    0: no condition holds (a half exit)
;;;;   (cdc48-transfer cpu kind m n) a buffer (KIND 1-6), INT (8) or OUT (9)
;;;;        of N words at M -> 1 when started; here refused (+refused-io+)
;;;;   (cdc48-channel-active cpu c)  0: every buffer channel inactive

(in-package :isa.cdc48)

(defun cdc48-exf-select (cpu code)
  (declare (type cdc48 cpu) (type (unsigned-byte 32) code) (ignore cpu code))
  nil)

(defun cdc48-exf-sense (cpu code)
  (declare (type cdc48 cpu) (type (unsigned-byte 32) code) (ignore cpu code))
  (the (unsigned-byte 32) 0))

(defun cdc48-transfer (cpu kind m n)
  (declare (type cdc48 cpu) (type (unsigned-byte 32) kind m n) (ignore kind m n))
  (setf (cdc48-refused cpu) +refused-io+ (cdc48-exc cpu) +exc-refused+)
  (the (unsigned-byte 32) 0))

(defun cdc48-channel-active (cpu c)
  (declare (type cdc48 cpu) (type (unsigned-byte 32) c) (ignore cpu c))
  (the (unsigned-byte 32) 0))
