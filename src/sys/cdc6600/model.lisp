;;;; model.lisp - the CDC 6600 as a model of src/sys/cyber: ten PPs, the 6600's CP, 128K words of central memory.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C6000HR] section 1: ten peripheral processors on twelve channels (0 to
;;;; 13 octal), the central processor, up to 131072 words of central memory.
;;;; The channels of the equipment are those of DtCyber's NOS 2.8.7 set
;;;; ([DTCYBER] NOS2.8.7/cyber.ini): the console 10, the tapes 13, the
;;;; 844 disk 11; the clock on 14 *(unverified: [C6000HR] puts the real-time
;;;; clock on channel 14 on the 6600 with the clock option)*. One round of
;;;; the barrel is a major cycle, 1 microsecond: each PP one instruction,
;;;; the CP ten (100 ns minor cycles; [C6000HR] gives the times of each
;;;; instruction, the round takes an average).

(in-package :sys.cyber)

(defconstant +pp-count+ 10)
(defconstant +cm-words-max+ #o400000)
(defconstant +cm-words-default+ #o400000)
(defconstant +cp-per-round+ 10)
(defconstant +chan-console+ #o10)
(defconstant +chan-tape+ #o13)
(defconstant +chan-disk+ #o11)
(defconstant +chan-clock+ #o14)
(defconstant +scr+ 0 "no status and control register: the 6000 series has none")
(defconstant +mt-ctl+ 669 "the tape controller of the 6000 series' time *(unverified)*: KRONOS 2.1's deadstart tape is on one in [DTCYBER] KRONOS2.1/cyber.ini")

(defmacro pp-step (p) `(isa.cdc12::pp6000-step ,p))
(defmacro cp-step (c) `(isa.cdc60::cdc6600-step ,c))
