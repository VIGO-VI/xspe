;;;; grvx64.lisp - print grv's plans on AVX2's dword lanes (src/isel/grvrules.lisp, src/isel/x86lanes.lisp; cmake/isplans.cmake runs it).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :isel)
(grv-dump-host-plans :x86-lanes (isel-host :x86-lanes) 'define-grvx64-plans)
