;;;; model.lisp - the Cyber 175 as a model of src/sys/cyber: twenty PPs, the 175's CP, 256K words of central memory.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [C170HR] section 1: the 175 with ten or twenty PPs (the second barrel's
;;;; channels 20 to 33), the central processor with the 175's floating
;;;; point, up to 262144 words of central memory. The PPs' channel
;;;; instructions take bit 5 of d (no hang), the monitor exchange jumps are
;;;; there (src/isa/cdc12 pp170). The equipment's channels are those of
;;;; DtCyber's NOS 2.8.7 set, as on the 6600 (src/sys/cdc6600/model.lisp).

(in-package :sys.cyber)

(defconstant +pp-count+ 20)
(defconstant +cm-words-max+ #o1000000)
(defconstant +cm-words-default+ #o1000000)
(defconstant +cp-per-round+ 10)
(defconstant +chan-console+ #o10)
(defconstant +chan-tape+ #o13)
(defconstant +chan-disk+ #o11)
(defconstant +chan-clock+ #o14)
(defconstant +mt-ctl+ 679 "the tape controller: NOS 2.8.7's deadstart tape is on one in [DTCYBER] NOS2.8.7/cyber.ini")
(defconstant +scr+ 1 "the status and control register on channel 16 and 36 ([C170HR] 5-46)")

(defmacro pp-step (p) `(isa.cdc12::pp170-step ,p))
(defmacro cp-step (c) `(isa.cdc60::cyber175-step ,c))
