;;;; io.lisp - the devices a CDC 12-bit processor talks to, with none attached: a machine defines them again.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A body calls these; a machine (a 6000's PPs and their channels, a
;;;; 160-A's equipment) loads its own definitions in place of this file
;;;; (files.cmake: XSPE_CDC12_IO OFF), as the 6502's bus does. Here no
;;;; equipment is attached:
;;;;
;;;;   (cdc12-cm-read cpu a) (cdc12-cm-write cpu a v)  the central memory's
;;;;        60-bit word at absolute address A (18 bits): the core memory's
;;;;        64 bits, big-endian, at 8 A, the layout of src/isa/cdc60 (its
;;;;        README), so a PP and the CP of a test see one memory
;;;;   (cdc12-chan-active cpu ch) (cdc12-chan-full cpu ch)  0 or 1: every
;;;;        channel inactive and empty
;;;;   (cdc12-chan-activate cpu ch) (cdc12-chan-disconnect cpu ch)
;;;;   (cdc12-chan-function cpu ch code)  1 when the function is taken: no
;;;;        equipment takes one (the PP waits)
;;;;   (cdc12-chan-in cpu ch)  a 12-bit word, or more than 12 bits when none
;;;;        is there: none (the PP waits)
;;;;   (cdc12-chan-out cpu ch w)  1 when the word is taken: none is
;;;;   (cdc12-exchange cpu a kind)  1 when the central processor exchanged
;;;;        with the package at A; with no central processor, refused
;;;;   (cdc12-cp-address cpu)  the central processor's P: refused
;;;;   (cdc12-io-function cpu code) (cdc12-io-in cpu) (cdc12-io-out cpu w)
;;;;        the 160's normal channel: no equipment (an external function is
;;;;        not answered: SEL; input waits)

(in-package :isa.cdc12)

(defun cdc12-cm-read (cpu a)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) a) (ignore cpu))
  (the (unsigned-byte 64) (wrap 60 (mem-read 64 (* 8 (wrap 18 a)) :be))))

(defun cdc12-cm-write (cpu a v)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) a) (type (unsigned-byte 64) v) (ignore cpu))
  (mem-write 64 (* 8 (wrap 18 a)) (wrap 60 v) :be)
  nil)

(defun cdc12-chan-active (cpu ch)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) ch) (ignore cpu ch))
  (the (unsigned-byte 32) 0))

(defun cdc12-chan-full (cpu ch)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) ch) (ignore cpu ch))
  (the (unsigned-byte 32) 0))

(defun cdc12-chan-activate (cpu ch)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) ch) (ignore cpu ch))
  nil)

(defun cdc12-chan-disconnect (cpu ch)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) ch) (ignore cpu ch))
  nil)

(defun cdc12-chan-function (cpu ch code)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) ch code) (ignore cpu ch code))
  (the (unsigned-byte 32) 0))

(defun cdc12-chan-in (cpu ch)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) ch) (ignore cpu ch))
  (the (unsigned-byte 32) #x10000))

(defun cdc12-chan-out (cpu ch w)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) ch w) (ignore cpu ch w))
  (the (unsigned-byte 32) 0))

(defun cdc12-exchange (cpu a kind)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) a kind) (ignore a kind))
  (setf (cdc12-refused cpu) +refused-no-cp+ (cdc12-exc cpu) +exc-refused+)
  (the (unsigned-byte 32) 1))

(defun cdc12-cp-address (cpu)
  (declare (type cdc12 cpu))
  (setf (cdc12-refused cpu) +refused-no-cp+ (cdc12-exc cpu) +exc-refused+)
  (the (unsigned-byte 32) 0))

(defun cdc12-io-function (cpu code)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) code) (ignore cpu code))
  (the (unsigned-byte 32) 0))

(defun cdc12-io-in (cpu)
  (declare (type cdc12 cpu) (ignore cpu))
  (the (unsigned-byte 32) #x10000))

(defun cdc12-io-out (cpu w)
  (declare (type cdc12 cpu) (type (unsigned-byte 32) w) (ignore cpu w))
  (the (unsigned-byte 32) 0))
