;;;; spl.lisp - csrng and spl's GenerateRandomBytes: the services' random bytes.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;; Ported from ScarletNX's src/nx/hle/services/misc.c ([SCARLETNX]; at
;;;; 6954af42), which fills the buffer from the host's generator.
;;;;
;;;; The interfaces are declared here (DEFIPC-COMMAND), as
;;;; ScarletNX's misc.swipc first declared them (src/sys/horizon/ipc/ifaces.lisp).
;;;;
;;;;   * csrng's GenerateRandomBytes (B buffer) and spl's (C buffer) fill
;;;;     the whole buffer. The bytes are RAND64's (rand.lisp), eight from
;;;;     each word, low byte first: a sequence that the deterministic
;;;;     scheduler repeats, not a console's generator.

(in-package :sys.horizon.service)

(defun spl-random-bytes (a size)
  "SIZE random bytes at A"
  (declare (type (unsigned-byte 64) a size))
  (let ((w 0))
    (declare (type (unsigned-byte 64) w))
    (dotimes (i size)
      (when (= (logand i 7) 0) (setq w (rand64)))
      (ww8 (+ a i) (logand w #xFF))
      (setq w (ash w -8))))
  rc-ok)

(defipc-command "nn::spl::detail::IRandomInterface" 0 "GenerateRandomBytes"
  :buffers ((data #x6))
  (if (= data 0) rc-ok (spl-random-bytes data data-size)))

(defipc-command "nn::spl::detail::IGeneralInterface" 0 "GetConfig"
  :args ((config-item u32))
  :outs ((value u64))
  :stub t)

(defipc-command "nn::spl::detail::IGeneralInterface" 7 "GenerateRandomBytes"
  :buffers ((data #xA))
  (if (= data 0) rc-ok (spl-random-bytes data data-size)))
