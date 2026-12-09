;;;; audout.lisp - the audio state's ring in each sample format the host may choose, and a host that paces
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The mixer writes the ring in the host's format (src/lib/audout.lisp, HOST-AUDIO-INFO 5) in place. Each
;;;; case opens the reference host's ring anew in one format (S16LE, S16BE, S8, U8), writes 2000 frames of a
;;;; signal of our own (a ramp over the whole s16 range on the left, its negation on the right, saturated), and
;;;; checks each sample the host was given against the format's rule (core's AUD-S16-S8, AUD-S16-U8). Then a
;;;; host that paces the machine (a card, HOST-AUDIO-INFO 6): 10 periods into a ring of 4, nothing dropped, the
;;;; mixer waits for the card, and the frames are those of the host that plays at once.
;;;;
;;;; The same file in two other builds (a build model first, tests/lib/tests.cmake): lib_audout_store, a host that
;;;; keeps the ring itself (audio-store: ALSA's, the servers', ASIO's): each period begun (HOST-AUDIO-BEGIN), each
;;;; frame through HOST-AUDIO-STORE at its place in the period, nothing in guest memory, at once and paced: the
;;;; bytes those of an s16le ring of the signal, hashed here. lib_audout_free, a build with no wait
;;;; (XSPE_AUDIO_PACE=free: audio-free): the card is never waited for, and what does not fit is dropped.

(in-package :lib)

(defun ao-l (i) (aud-sat16 (- (* 37 i) 32768)))
(defun ao-r (i) (aud-sat16 (- 32767 (* 37 i))))

(defun ao-reset (fmt card)
  (setq *aout-state* 0 *aout-committed* 0 *aout-played* 0 *aout-dropped* 0 *aout-skip* 0
        *ref-aout-format* fmt *ref-aout-card* card *ref-aout-played* 0 *ref-aout-waits* 0
        *ref-aout-frames* 0 *ref-aout-commits* 0 *ref-aout-hash* 2166136261 *ref-aout-kept* nil
        *ref-aout-keep* t))

(defun ao-want (fmt x)
  (case fmt
    ((0 1) x)
    (2 (aud-s16-s8 x))
    (t (aud-s16-u8 x))))

(defun ao-run (fmt card n)
  (ao-reset fmt card)
  (aout-start 0)
  (dotimes (i n) (aout-frame (ao-l i) (ao-r i)))
  (let ((kept (coerce (reverse *ref-aout-kept*) 'vector)) (bad 0))
    (dotimes (i (length kept))
      (let ((x (if (evenp i) (ao-l (floor i 2)) (ao-r (floor i 2)))))
        (unless (= (aref kept i) (ao-want fmt x)) (setq bad (+ bad 1)))))
    (values (length kept) bad *ref-aout-hash*)))

;; the signal's bytes as an s16le ring holds them, FNV-1a: what a host that keeps the ring must be given
(defun ao-hash (n)
  (let ((h 2166136261))
    (dotimes (i n)
      (dolist (x (list (ao-l i) (ao-r i)))
        (dolist (b (list (ldb (byte 8 0) x) (ldb (byte 8 8) x)))
          (setq h (ldb (byte 32 0) (* (logxor h b) 16777619))))))
    h))

(build-case
 (:audio-store
  (dolist (card '(nil t))
    (setq *ref-aout-begins* 0)
    (multiple-value-bind (n bad h) (ao-run 0 card 2560)
      (format t "the host's own ring~A: ~D samples stored, ~D not as the rule, ~D dropped, ~D periods begun, ring at ~D; the frames ~A~%"
              (if card ", paced" "") n bad (aout-dropped) *ref-aout-begins* *aout-ea*
              (if (= h (ao-hash 2560)) "as the s16le ring's" "DIFFERENT")))))
 (:audio-free
  (ao-run 0 nil 2560)
  (format t "no wait in the build: ~D frames given at once, ~D dropped~%" *ref-aout-frames* (aout-dropped))
  (ao-run 0 t 2560)
  (format t "no wait in the build, a card: ~D frames given, ~D dropped, ~D waits~%"
          *ref-aout-frames* (aout-dropped) *ref-aout-waits*))
 (t
  (dolist (f '((0 "s16le") (1 "s16be") (2 "s8") (3 "u8")))
    (multiple-value-bind (n bad h) (ao-run (first f) nil 2000)
      (format t "~A: ~D samples given, ~D not as the rule, bytes a sample ~D, FNV-1a ~8,'0X~%"
              (second f) n bad *aout-width* h)))

  ;; the rules by hand: -32768, -1, 0, 32767 to s8 -128 -1 0 127, to u8 0 127 128 255 (as an 8-bit card's silence)
  (format t "s8 ~{~D~^ ~}, u8 ~{~D~^ ~}~%" (mapcar (lambda (x) (aud-s16-s8 x)) '(-32768 -1 0 32767))
          (mapcar (lambda (x) (aud-s16-u8 x)) '(-32768 -1 0 32767)))

  (let ((h0 (nth-value 2 (ao-run 0 nil 2560))))
    (ao-run 0 t 2560)
    (format t "a card that paces: ~D frames given, ~D dropped, ~D waits; the frames ~A~%"
            *ref-aout-frames* (aout-dropped) *ref-aout-waits*
            (if (= h0 *ref-aout-hash*) "as the host that plays at once" "DIFFERENT")))))
