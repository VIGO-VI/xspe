;;;; audstore.lisp - a build model whose audio host keeps the ring itself (audio-store: XSPE_AUDIO_HOST=alsa, pulse, pipewire, asio), for lib_audout_store.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :core)
(defmodel build :family build :role :build :features (:audio-store))
