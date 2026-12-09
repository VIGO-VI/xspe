;; hidgame.lisp - a PC gameport's axis from its one-shot's time (src/lib/hid.lisp HID-GAMEPORT-AXIS): the pot's
;; model's ends, and the axis at its ends, its centre, between, past its ends and with no pot. hidgame.c prints
;; the same lines from the dos back end's C (hid.h ctil_hid_gameport_axis); both are checked against one golden.
(in-package :lib)

;; the centre of the model's pot (24.2 us + 0.011 us * 50 kOhm, in ns) and 86Box's (24 us + 11 * 50.4 us)
(dolist (mid '(574200 578000 1000))
  (let ((lo (hid-gameport-lo mid)) (hi (hid-gameport-hi mid)))
    (format t "mid ~d: lo ~d hi ~d~%" mid lo hi)
    (dolist (raw (list 0 1 lo (+ lo 1) (floor (+ lo mid) 2) (- mid 1) mid (+ mid 1) (floor (+ mid hi) 2)
                       (- hi 1) hi (+ hi 1) (* hi 2)))
      (format t "  ~d -> ~d~%" raw (hid-gameport-axis raw lo mid hi)))))
(format t "no centre: ~d ~d~%" (hid-gameport-axis 500 600 600 900) (hid-gameport-axis 500 100 600 600))
