;;;; package.lisp - the DEV.PS2 package: an i8042 keyboard controller with a PS/2 keyboard and mouse.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :dev.ps2
  (:use :cl :core :lib :dev)
  (:export
    #:i8042 #:make-i8042 #:i8042-reset #:i8042-read #:i8042-write #:i8042-lines #:i8042-a20 #:i8042-reset-request
    #:i8042-key #:i8042-mouse #:i8042-mouse-buttons #:i8042-pad #:i8042-keys-sent
    #:+key-esc+ #:+key-enter+ #:+key-tab+ #:+key-space+ #:+key-backspace+ #:+key-up+ #:+key-down+ #:+key-left+
    #:+key-right+ #:+key-lctrl+ #:+key-lalt+ #:+key-lshift+ #:+key-f1+ #:+key-f2+ #:+key-y+ #:+key-n+
    #:+key-pgup+ #:+key-pgdn+))
