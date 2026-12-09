;;;; audfree.lisp - a build model whose audio host is never waited for (audio-free: XSPE_AUDIO_PACE=free), for lib_audout_free.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :core)
(defmodel build :family build :role :build :features (:audio-free))
