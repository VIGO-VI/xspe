;;;; main.lisp - a CDC 6000 / Cyber 170 mainframe as a program: deadstart from a tape, the console's screens in a window.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The entry of the binary of XSPE_MACHINE=cdc6600 or cy175 (docs/run.md):
;;;; kit [options] TAPE. TAPE is a deadstart tape image (TAP form,
;;;; mt679.lisp), mounted on unit 0 of the 679 tapes on the tape channel.
;;;; The machine powers on and deadstarts (dstart.lisp): the panel's program
;;;; reads the tape's first record into PP 0, and the tape's loader goes on
;;;; from there. A frame is 20000 rounds of the barrel, 20 ms of the
;;;; machine's time: the console's screens are shown (show.lisp), a host key
;;;; is offered to the console's keyboard, and with --text-every N the
;;;; characters the console drew are printed as text every N frames.
;;;;
;;;; --hda .. --hdz name the disk units on the disk channel, in order
;;;; (the nearest thing the machine has to QEMU's hard disks); the disks
;;;; are not described yet (dd844.lisp): they are opened and kept.
;;;; --cm sets the central memory's size in words. The panel's word 10 (level, display, CMR deck)
;;;; comes from --ds-level and --cmr-deck.

(defpackage :sys.cyber.main
  (:use :cl :core :lib :sys.cyber :run))

(in-package :sys.cyber.main)

(declaim (type u64 *opt-cm* *opt-text* *opt-level* *opt-deck* *frames*)
         (type (simple-array u32 (26)) *opt-hd*))
(defparameter *opt-cm* 0)
(defparameter *opt-text* 0)
(defparameter *opt-level* 0)
(defparameter *opt-deck* 1)
(defparameter *frames* 0)
(defvar *opt-hd* (make-array 26 :element-type 'u32 :initial-element arg-none))

(defconstant +frame-rounds+ 20000)

(define-machine-options "TAPE: a deadstart tape image (TAP form: 32-bit little-endian record lengths around each record)"
  (:shorthand "--hda" *opt-hd* "FILE" "a disk unit on the disk channel: --hda the first, --hdb the second (not described yet: kept)" :through "--hdz")
  (:number "--cm" *opt-cm* "WORDS" "the central memory's size in 60-bit words (default: the model's; at most its maximum)")
  (:number "--ds-level" *opt-level* "N" "the deadstart level in the panel's word 10 (default 0)" :range (0 3))
  (:number "--cmr-deck" *opt-deck* "N" "the CMR deck number in the panel's word 10 (default 1: CMRD01)" :range (0 63))
  (:number "--text-every" *opt-text* "N" "every N frames, print the characters the console drew as text (default 0: never)"))

(define-state :packages (:sys.cyber :sys.cyber.main))

(defun apply-options ()
  (setq *cm-words* (if (or (= *opt-cm* 0) (> *opt-cm* +cm-words-max+)) +cm-words-default+ (wrap 32 *opt-cm*)))
  (panel-set 10 (logior (ash *opt-level* 9) (wrap 32 *opt-deck*)))
  nil)

(defun open-arg (i)
  "host argument I as a file -> its handle, or a negative number"
  (declare (type u32 i))
  (let* ((p (stage-alloc 4096)) (n (if (= i arg-none) -1 (host-arg i p 4000))))
    (declare (type s32 n))
    (if (<= n 0) -1 (host-file-open p (wrap 32 n)))))

(defun machine-size () (+ +scr-w+ (* 65536 +scr-h+)))

(define-machine-counters :frames *frames* :insns (+ *pp-insns* *cp-insns*) :clock *usec* :loaded ((apply-options)))

(defun machine-peek (address)
  "central memory's word at ADDRESS / 8 as bytes, big-endian"
  (declare (type u32 address))
  (wrap 8 (ash (cm-word (ash address -3)) (- (* 8 (- 7 (logand address 7)))))))

(defun machine-boot ()
  (apply-options)
  (cyber-power-on)
  (setf (aref *ch-eq* +chan-console+) 2 (aref *ch-eq* +chan-tape+) 3 (aref *ch-eq* +chan-clock+) 4
        (aref *ch-eq* +chan-disk+) 5)
  (let ((h (open-arg *opt-image*)))
    (if (< h 0)
        (progn (say 0 "cyber: the deadstart tape does not open") fmt-e-io)
        (progn
          (mt-attach 0 h)
          (dotimes (u 26)
            (unless (= (aref *opt-hd* u) arg-none)
              (let ((d (open-arg (aref *opt-hd* u))))
                (if (< d 0)
                    (say 0 "cyber: disk " (udec u) " does not open")
                    (dd-attach u d)))))
          (deadstart)
          (say 1 "cyber: deadstart, " (udec +pp-count+) " PPs, " (udec *cm-words*) " words of central memory")
          fmt-ok))))

(defun machine-run (until)
  "a frame: +frame-rounds+ rounds, the screens shown, a key offered"
  (declare (type u64 until) (ignore until))
  (cyber-run +frame-rounds+)
  (setq *frames* (+ *frames* 1))
  (dsp-show)
  (dsp-frame-end)
  (sys.cyber::dsp-poll-keys)
  (when (and (/= *opt-text* 0) (= (mod *frames* *opt-text*) 0))
    (say 0 "frame " (udec *frames*) " console:")
    (dsp-text-dump))
  (if (= *cyber-stop* 0)
      +run-go+
      (progn (say 0 "cyber: PP " (udec (- *cyber-stop* 1)) " stopped at " (hex (pp-pc (- *cyber-stop* 1)) 4)
                  " (an instruction its model refuses)")
             +run-fault+)))

(defun machine-status ()
  (say 0 "ok frame " (udec *frames*) " pp " (udec *pp-insns*) " cp " (udec *cp-insns*) " pp0 p "
       (hex (pp-pc 0) 4)))

(defun machine-summary (real-us)
  (declare (type u64 real-us))
  (say 0 "run: PP instructions " (udec *pp-insns*) ", CP instructions " (udec *cp-insns*)
       ", rounds " (udec *rounds*) ", console characters " (udec *dsp-chars*))
  (mt-say)
  (say-run-times *usec* real-us *frames* (+ *pp-insns* *cp-insns*))
  nil)

(define-machine-entry)
