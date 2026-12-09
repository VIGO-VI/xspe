;;;; audopl2.lisp - a build model whose audio host is the opl2 (XSPE_AUDIO_HOST=opl2), for the synth tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :core)
(defmodel build :family build :role :build :features (:audio-synth :audio-opl2))
