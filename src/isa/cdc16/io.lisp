;;;; io.lisp - the A/Q channel of a CDC 1700, with no equipment on it: a machine defines these again.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C1700RM] section 5: INP and OUT give the word in Q to the A/Q
;;;; channel as the equipment's address; the equipment answers with a
;;;; Reply (the word moves) or a Reject. A machine sets XSPE_CDC16_IO OFF
;;;; and defines:
;;;;
;;;;   (cdc16-io-in cpu q)     the word read, or +io-reject+ (the
;;;;                           equipment's Reject) or +io-internal+ (the
;;;;                           processor's own)
;;;;   (cdc16-io-out cpu q a)  0 for a Reply, or +io-reject+ or +io-internal+
;;;;
;;;; With no equipment no Reply comes: the processor's timeout is a Reject
;;;; *(unverified: [C1700RM] 5-2 names the Reject a device sends; the one
;;;; for an address nobody answers is taken as the same here)*.

(in-package :isa.cdc16)

(defun cdc16-io-in (cpu q)
  (declare (type cdc16 cpu) (type (unsigned-byte 32) q) (ignore cpu q))
  (the (unsigned-byte 32) +io-reject+))

(defun cdc16-io-out (cpu q a)
  (declare (type cdc16 cpu) (type (unsigned-byte 32) q a) (ignore cpu q a))
  (the (unsigned-byte 32) +io-reject+))
