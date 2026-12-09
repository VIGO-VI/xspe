;;;; audsyn.lisp - the n64 build's model with the synth host's switches added (audio-synth, audio-opl2), for n64_synth.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; XSPE_AUDIO_HOST=opl2 is a DOS build's; this eval test of the N64's audio path on the OPL2's solver loads it
;;;; after the build's own model (gen/build.lisp) and before LIB.
(in-package :core)
(eval-when (:compile-toplevel :load-toplevel :execute)
  (let ((m (copy-list (find-model 'build nil))))
    (setf (getf m :features) (append '(:audio-synth :audio-opl2) (getf m :features)))
    (register-model 'build m)))
