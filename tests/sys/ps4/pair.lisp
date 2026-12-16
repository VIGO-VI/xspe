;;;; pair.lisp - the PS4's machine glue with no pair: PM4PAIR's defaults answer (ps4_pair).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; src/sys/ps4/gpu.lisp and display.lisp are compiled and run here without
;;;; PM4VK, with the pair's host-neutral half only. A name of the pair package in
;;;; those files stops the test, which is the seam a second host needs: the
;;;; machine asks PM4PAIR for a draw, a dispatch, a read-back and a target's
;;;; image, and PM4VK answers them all on Vulkan.

(in-package :pm4pair)

;; a pair defines each of these again; the default keeps the machine loading
(format t "draw ~s~%" (present-ps4-draw nil))
(format t "dispatch ~s~%" (present-ps4-dispatch nil))
(format t "read target ~d~%" (present-ps4-read-target 0 1 1 4))
(format t "counts ~d ~d ~d ~d~%" *ps4-draws* *ps4-skips* *ps4-dispatches* *ps4-dispatch-skips*)
