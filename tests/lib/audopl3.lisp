;;;; audopl3.lisp - a build model whose audio host is the opl3 (XSPE_AUDIO_HOST=opl3), for the synth tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :core)
(defmodel build :family build :role :build :features (:audio-synth :audio-opl3))
