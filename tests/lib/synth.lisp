;;;; synth.lisp - the synth host's solver on the build's chip: its tables, notes, a tone, a chord, silence.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Run once a chip (tests/lib/audopl2.lisp, audopl3.lisp, audspkr.lisp: the build model's switches). The
;;;; tables against the chip's law: each playable pitch's code within 50 cents, the frequency rising with the
;;;; pitch, the level codes rising with the attenuation. Then the writes the reference host takes
;;;; (*REF-SYNTH-LOG*, src/lib/audout.lisp) for: a keynote sequence (C4, then E4 and G4 added, then C4 off,
;;;; all off), a 440 Hz sine, a 440 + 659.26 Hz chord, silence.

(in-package :lib)

(defun st-hz (code)
  (case (aout-synth-chip)
    (1 (/ 1193182d0 code))
    (t (/ (* (logand code 1023) 49716d0) (expt 2d0 (- 20 (ash code -10)))))))

(defun st-tables ()
  (let ((n 0) (worst 0d0) (up 1) (last 0d0) (lup 1))
    (dotimes (p 2048)
      (let ((c (aref *syn-pitch* p)))
        (unless (= c #xFFFF)
          (let* ((hz (st-hz c)) (want (* 440d0 (expt 2d0 (/ (- (/ p 16d0) 69) 12d0))))
                 (e (abs (* 1200d0 (/ (log (/ hz want)) (log 2d0))))))
            (setq n (+ n 1) worst (max worst e))
            (when (< hz last) (setq up 0))
            (setq last hz)))))
    (dotimes (q 255) (when (< (aref *syn-level* (+ q 1)) (aref *syn-level* q)) (setq lup 0)))
    (format t "chip ~d voices ~d budget ~d~%" (aout-synth-chip) +syn-voices+ +syn-budget+)
    (format t "pitches playable ~d, worst ~d cents (at most 50: ~d), rising ~d; levels rising ~d~%"
            n (round worst) (if (<= worst 50d0) 1 0) up lup)
    (format t "level codes: 0 dB ~d, 6 dB ~d, 24 dB ~d, 47 dB ~d~%"
            (aref *syn-level* 0) (aref *syn-level* 24) (aref *syn-level* 96) (aref *syn-level* 188))))

(defun st-log (what)
  "the writes since the last, oldest first, those of a voice's registers compact"
  (let ((l (reverse *ref-synth-log*)))
    (format t "~a: ~d writes~%" what (length l))
    (dolist (w l) (format t "  ~3,'0x=~2,'0x @~d~%" (first w) (second w) (third w)))
    (setq *ref-synth-log* nil)))

(defun st-open ()
  (setq *aout-state* 0 *aout-committed* 0 *aout-played* 0 *aout-dropped* 0 *aout-skip* 0 *aout-fill* 0
        *ref-aout-card* nil *ref-synth-chip* (aout-synth-chip))
  (format t "open ~d~%" (aout-start 0))
  (st-log "start"))

(defparameter *w* (make-aud-wt))
(defparameter *wi* (make-aud-wti))

(defun st-notes ()
  ;; a piano (class 2: 1 + instrument 1), looped, sampled at 22050 Hz at its root C4
  (setf (aud-wt-voices *w*) 4 (aref (aud-wti-mode *wi*) 1) +wt-loop+ (aref (aud-wti-lend *wi*) 1) 1000
        (aref (aud-wti-root *wi*) 1) 60 (aref (aud-wti-rate *wi*) 1) 22050
        (aref (aud-wti-attack *wi*) 1) 8192 (aref (aud-wti-decay *wi*) 1) 64 (aref (aud-wti-sustain *wi*) 1) 16384
        (aref (aud-wti-release *wi*) 1) 2048)
  (aud-wt-key-on *w* 0 *wi* 1 60 127 0)
  (format t "notes ~d~%" (aout-synth-notes *w* *wi*))
  (st-log "C4 on")
  (dotimes (k 8) (aud-wt-notes-frame *w* *wi*))
  (aud-wt-key-on *w* 1 *wi* 1 64 100 0)
  (aud-wt-key-on *w* 2 *wi* 1 67 64 0)
  (aout-synth-notes *w* *wi*)
  (st-log "E4 G4 on")
  (dotimes (k 8) (aud-wt-notes-frame *w* *wi*))
  (aout-synth-notes *w* *wi*)
  (st-log "held")
  (aud-wt-key-off *w* *wi* 0)
  (aout-synth-notes *w* *wi*)
  (st-log "C4 off")
  (aud-wt-key-off *w* *wi* 1) (aud-wt-key-off *w* *wi* 2)
  (aout-synth-notes *w* *wi*)
  (st-log "all off"))

(defun st-pcm (what f1 f2 frames)
  "FRAMES of sines F1 and F2 Hz (0: none), each at a quarter of full scale, into the output"
  (dotimes (i frames)
    (let* ((t0 (/ i 44100d0))
           (x (round (+ (if (> f1 0) (* 8192d0 (sin (* 2d0 3.141592653589793d0 f1 t0))) 0d0)
                        (if (> f2 0) (* 8192d0 (sin (* 2d0 3.141592653589793d0 f2 t0))) 0d0)))))
      (aout-frame x x)))
  (st-log what))

(st-tables)
(st-open)
(st-notes)
(st-pcm "sine 440 Hz" 440d0 0d0 8192)
(st-pcm "chord 440 + 659.26 Hz" 440d0 659.2551d0 8192)
(st-pcm "silence" 0d0 0d0 8192)
