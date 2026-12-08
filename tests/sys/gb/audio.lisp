;;;; audio.lisp - the Game Boy's sound out through the audio state: the stream's hash at the host's rate.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; No CPU runs: the case writes NR10-NR52 as the GBSM83 would and moves the
;;;; devices an M-cycle at a time (GB-MCYCLE), so the APU's frames go out
;;;; through the audio state's output (src/lib/audout.lisp) to the reference
;;;; host. The four channels play: a square with its sweep, a square, the
;;;; wave channel, the noise, on both sides at NR50's 7 and 3.
;;;;
;;;; Today's output, before the audio state, as the check: the frames were
;;;; f32 of level / 4096 in blocks of 256 to HOST-AUDIO-BLOCK. Its reference
;;;; gave 25 blocks, the sum of the f32 words' bits 1436024832 and an FNV-1a of
;;;; them in order D758C5C5. The levels come back from the s16 exactly (s16 / 8;
;;;; 32767 is 4096, saturated), so the same numbers from the new frames show the
;;;; stream unchanged; only the step to s16 changed (level x 8, where the
;;;; platform's x 32767 / 4096 truncated two neighbouring levels to the same
;;;; value).

(in-package :sys.gb)

(defun cycles (n) (dotimes (i n) (gb-mcycle)))
(setq *ref-aout-keep* t)

(setq *boot-on* 0 *cart-rom-size* 0 *cart-mbc* +mbc-none+ *cart-ram-size* 0 *cart-rtc* 0 *cart-battery* 0
      *audio-on* 1)
(gb-power-on)
(gb-write8 #xFF40 0)
(setq *if* 0)

(defun w (a v) (gb-write8 a v))

(w #xFF26 #x80)                          ; sound on
(w #xFF24 #x73)                          ; left 7, right 3
(w #xFF25 #xF6)                          ; CH1-CH4 left, CH2 and CH3 right
(dotimes (k 16) (w (+ #xFF30 k) (logand #xFF (* 17 k))))
(w #xFF10 #x24) (w #xFF11 #x80) (w #xFF12 #xF3) (w #xFF13 #x40) (w #xFF14 #x87)
(w #xFF16 #x40) (w #xFF17 #xA7) (w #xFF18 #x90) (w #xFF19 #x86)
(w #xFF1A #x80) (w #xFF1C #x20) (w #xFF1D #x10) (w #xFF1E #x87)
(w #xFF21 #xF1) (w #xFF22 #x52) (w #xFF23 #x80)
(cycles 70224)                           ; a frame: 17556 M-cycles x 4
(w #xFF24 #x37)
(w #xFF22 #x5A) (w #xFF23 #x80)
(cycles 70224)

(let ((kept (coerce (reverse *ref-aout-kept*) 'vector)) (sum 0) (h 2166136261) (n (* 25 512)))
  (dotimes (i n)
    (let* ((s (aref kept i)) (level (if (= s 32767) 4096 (/ s 8)))
           (b (f32-bits (/ (float level 1.0) 4096.0))))
      (setq sum (ldb (byte 32 0) (+ sum b)) h (ldb (byte 32 0) (* (logxor h b) 16777619)))))
  (format t "the out: ~D frames in ~D periods at ~D Hz, FNV-1a ~8,'0X~%" *ref-aout-frames* *ref-aout-commits*
          (aout-rate) *ref-aout-hash*)
  (format t "as today's 25 blocks: sum ~D, FNV-1a ~8,'0X: ~A~%" sum h
          (if (and (= sum 1436024832) (= h #xD758C5C5)) "the same" "DIFFERENT")))
