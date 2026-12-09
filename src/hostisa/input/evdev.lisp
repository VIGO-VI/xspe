;;;; evdev.lisp - the input host XSPE_INPUT_HOST=evdev (tools/ctil/resolute/unix/evdev.c on main): the kernel's
;;;; /dev/input/event* opened non-blocking, read in the pump; a helper thread blocked in read() is a choice.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md, "Input back ends". The pump's calls as commands; :delivers what reaches the guest side
;;;; (hidsolve, src/lib/hidpath.lisp: (device :form :stream|:events|:sample :encoding :by CALL :cost (:ops N)));
;;;; :thread (:forced WAY) where the platform runs it. Costs marked estimate are not measured.

(in-package :isel)

(defhostisa input-evdev :row ("XSPE_INPUT_HOST" "evdev") :pump hidb-pump :events 2 :blocking-read read-device
  :delivers ((keyboard :form :events :encoding :linux-key :by read-device :cost (:ops 6))
             (pointer :form :events :encoding :linux-abs :by read-device :cost (:ops 8))
             (pad :form :events :encoding :linux-key-abs :by read-device :cost (:ops 8))))

;; one read() of struct input_event a device and wakeup; EAGAIN when empty
(defhostcmd input-evdev read-device :kind :poll :fd t :cost (:cpu 900 :p99 3000))   ; estimate
(defhostcmd input-evdev hidb-pump :kind :poll :fd t :cost (:cpu 2000 :p99 6000)     ; estimate: two devices
  :splits ((read-device) (read-device)))
