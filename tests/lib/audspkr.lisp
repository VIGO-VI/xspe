;;;; audspkr.lisp - a build model whose audio host is the speaker (XSPE_AUDIO_HOST=speaker), for the synth tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :core)
(defmodel build :family build :role :build :features (:audio-synth :audio-speaker))
