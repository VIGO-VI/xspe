;; hidpad.lisp - the NES controller's solve onto the abstract HID state (src/sys/nes/pad.lisp NES-PAD), its button
;; transform proved against its rule and against the mapping before the state (pad.lisp at 72243926a, PAD-SET: circle
;; A, cross B, select, start, up, down, left, right: tests/lib/hidprove.lisp); then its direct path from a PC
;; keyboard's set-1 bytes (src/lib/hidpath.lisp HID-PAD-KBD-TABLE), proved by SAT over E0h seen (1 bit), the byte (8)
;; and the buttons before (8): the table's step equals the composition through the abstract state, the host's decode
;; (HID-SET1-INVERSE), the keyboard as a pad (HID-KEYPAD-BITS) and the pad's own transform on that one button;
;; and the path each input host gets, priced on intel486.
(in-package :sys.nes)

(lib::hid-check-pad 'nes-pad
  '(logior (if (= (logand (ash b -13) 1) 1) #x01 0) (if (= (logand (ash b -14) 1) 1) #x02 0)
           (if (= (logand b 1) 1) #x04 0) (if (= (logand (ash b -3) 1) 1) #x08 0)
           (if (= (logand (ash b -4) 1) 1) #x10 0) (if (= (logand (ash b -6) 1) 1) #x20 0)
           (if (= (logand (ash b -7) 1) 1) #x40 0) (if (= (logand (ash b -5) 1) 1) #x80 0)))

(format t "keyboard: ~:[composed~;~:*refused: ~a~]~%" (lib::hid-pad-kbd-refusal 'nes-pad))
(let ((tab (lib::hid-pad-kbd-table 'nes-pad)) (n 0))
  (dotimes (i 512) (unless (= (aref tab i) 0) (incf n)))
  (format t "  table: ~d of 512 bytes press or release a button~%" n)
  (dotimes (e0 2)
    (dotimes (b 128)
      (let ((k (aref tab (+ (* e0 256) b))))
        (unless (= k 0) (format t "  ~:[~;E0 ~]~2,'0X -> bit ~d~%" (= e0 1) b (- k 1)))))))

(let* ((w (intern "B" *package*))
       (transform (lib::hid-pad-buttons-expr 'nes-pad w 0))
       (fields '((e0 . 1) (byte . 8) (s . 8)))
       (ref `(let* ((u (aref ,(lib::hid-set1-inverse) (logior (ash e0 7) (logand byte 127))))
                    (ab (aref ,(lib::hid-keypad-bits) u))
                    (reply (if (or ,@(mapcar (lambda (r) `(= byte ,r)) lib::*hid-set1-replies*)) 1 0))
                    (,w (if (or (= ab 0) (= reply 1)) 0 (ash 1 (- ab 1))))
                    (nb (logand ,transform 255)))
               (if (= nb 0) s (if (logbitp 7 byte) (logand s (logxor nb 255)) (logior s nb)))))
       (dir `(let ((k (aref ,(coerce *pad-kbd-table* 'simple-vector) (logior (ash e0 8) byte))))
               (if (= k 0) s (if (logbitp 7 byte) (logand s (logxor (ash 1 (- k 1)) 255)) (logior s (ash 1 (- k 1)))))))
       (assume '(and (/= byte #xE0) (/= byte #xE1))))
  (format t "  proof: ~(~a~)~%" (car (isel:prove-same ref dir :fields fields :assume assume)))
  ;; not vacuous: the table with A's key moved to B's bit is refuted
  (let ((bad (copy-seq (coerce *pad-kbd-table* 'simple-vector))))
    (dotimes (i 512) (when (= (aref bad i) 1) (setf (aref bad i) 2)))
    (format t "  proof, A's key on B: ~(~a~)~%"
            (car (isel:prove-same ref `(let ((k (aref ,bad (logior (ash e0 8) byte))))
                                         (if (= k 0) s (if (logbitp 7 byte) (logand s (logxor (ash 1 (- k 1)) 255))
                                                           (logior s (ash 1 (- k 1))))))
                                  :fields fields :assume assume)))))

(dolist (host '(:dos :sdl3 :none))
  (let ((lib:*hid-path-decisions* nil))
    (lib:hid-path-choose :pad :nes-pad *nes-pad-paths* :host host :model 'isa.i386::intel486 :script (not (eq host :dos)))
    (lib:hid-path-report)))
