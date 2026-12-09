;; hidpad.lisp - the GameCube controller's solve onto the abstract HID state (src/sys/gc/si.lisp GC-PAD), and its
;; button transform proved against its rule and against the mapping before the state (si.lisp at 74f277d5e,
;; PAD-BUTTONS: cross A, square B, circle X, triangle Y, start, the d-pad, L2 L, R2 R, R1 Z): tests/lib/hidprove.lisp
(in-package :sys.gc)

(lib::hid-check-pad 'gc-pad
  '(logior (if (= (logand (ash b -14) 1) 1) #x0100 0) (if (= (logand (ash b -15) 1) 1) #x0200 0)
           (if (= (logand (ash b -13) 1) 1) #x0400 0) (if (= (logand (ash b -12) 1) 1) #x0800 0)
           (if (= (logand (ash b -3) 1) 1) #x1000 0) (if (= (logand (ash b -4) 1) 1) #x0008 0)
           (if (= (logand (ash b -6) 1) 1) #x0004 0) (if (= (logand (ash b -7) 1) 1) #x0001 0)
           (if (= (logand (ash b -5) 1) 1) #x0002 0) (if (= (logand (ash b -8) 1) 1) #x0040 0)
           (if (= (logand (ash b -9) 1) 1) #x0020 0) (if (= (logand (ash b -11) 1) 1) #x0010 0)))
