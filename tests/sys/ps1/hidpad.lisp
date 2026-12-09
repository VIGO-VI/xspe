;; hidpad.lisp - the PS1 analog pad's solve onto the abstract HID state (src/sys/ps1/sio.lisp PS1-PAD), and its
;; switch halfword proved against its rule and against the wire before the state (sio.lisp at 74f277d5e,
;; PAD-SWITCHES-WIRE: host-pad-state's 16 bits inverted): tests/lib/hidprove.lisp
(in-package :sys.ps1)

(lib::hid-check-pad 'ps1-pad '(logand (lognot b) #xFFFF))
