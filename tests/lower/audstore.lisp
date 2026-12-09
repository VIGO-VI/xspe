;;;; audstore.lisp - the audio state's mixer on a host that keeps the ring itself, lowered to C
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A build whose host keeps the ring itself (audio-store: the unix resolute's ALSA, PulseAudio and PipeWire hosts,
;;;; the win32 resolute's ASIO host; tests/lib/audstore.lisp the build model) begins each period
;;;; (HOST-AUDIO-BEGIN) and gives each frame to HOST-AUDIO-STORE, inline in the resolute's header
;;;; (src/lib/audout.lisp). Here the test's header (lower/audstore.h) is that host's store; the unix resolute keeps no
;;;; ring, so the mixer's state is set as AOUT-START leaves it for such a host. 1024 frames of a signal of our own
;;;; (two ramps) through AOUT-FRAME: the store is given each, at its place in the period, in order, 4 periods begun,
;;;; and the bytes it was given (s16le, L then R) hash as the frames made here. tests/CMakeLists.txt: lower_audstore.
(in-package :lib)

(defhost host-test-store-hash () u32 0)
(defhost host-test-store-count () u32 0)
(defhost host-test-store-order () u32 0)
(defhost host-test-store-begins () u32 0)

(defun as-fnv (h x)
  "H after the two bytes of the s16 X, low first (FNV-1a, 32 bits)"
  (declare (type u32 h) (type s32 x))
  (let ((a (logand (logxor h (logand x #xFF)) #xFFFFFFFF)))
    (declare (type u32 a))
    (setq a (logand (* a 16777619) #xFFFFFFFF))
    (setq a (logand (logxor a (logand (ash x -8) #xFF)) #xFFFFFFFF))
    (logand (* a 16777619) #xFFFFFFFF)))

(define-entry main "main" ()
  (setq *aout-state* 1 *aout-ea* 0 *aout-frames* 256 *aout-period* 256 *aout-rate* 48000
        *aout-pace* 0 *aout-chans* 2 *aout-width* 2 *aout-format* 0 *aout-at* 0 *aout-fill* 0)
  (let ((h 2166136261))
    (declare (type u32 h))
    (dotimes (k 1024)
      (let ((l (- (logand (* k 37) #xFFFF) 32768)) (r (- (logand (* k 101) #xFFFF) 32768)))
        (declare (type s32 l r))
        (aout-frame l r)
        (setq h (as-fnv (as-fnv h l) r))))
    (host-write-string "frames stored: ")
    (host-write-udec (host-test-store-count))
    (host-newline)
    (host-write-string "out of their place in the ring: ")
    (host-write-udec (host-test-store-order))
    (host-newline)
    (host-write-string "periods begun: ")
    (host-write-udec (host-test-store-begins))
    (host-newline)
    (host-write-string "frames committed: ")
    (host-write-udec *aout-committed*)
    (host-write-string ", dropped: ")
    (host-write-udec (aout-dropped))
    (host-newline)
    (host-write-string (if (= h (host-test-store-hash)) "the bytes stored are the frames made" "the bytes stored DIFFER"))
    (host-newline))
  0)
