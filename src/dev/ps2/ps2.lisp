;;;; ps2.lisp - an i8042 keyboard controller, its PS/2 keyboard and mouse, fed from the host's pad and pointer.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The PC's 8042 as [QEMU-PC] models it (hw/input/pckbd.c with its
;;;; "extended-state", hw/input/ps2.c; read for facts), at ports 60h (data)
;;;; and 64h (status, command), IRQ 1 for the keyboard and IRQ 12 for the
;;;; mouse (I8042-LINES: bit 0 and bit 1):
;;;;
;;;; - Status: OBF, SELFTEST (after AAh), CMD (the last write was 64h's),
;;;;   UNLOCKED, MOUSE_OBF. When the output buffer is empty it is marked
;;;;   full for the first source waiting: the controller's own reply, the
;;;;   keyboard's queue, the mouse's, a port's only while it is enabled in
;;;;   the command byte; reading 60h takes the byte from that source then,
;;;;   lowers the lines and marks the buffer for the next source waiting at
;;;;   once (QEMU's throttle is off). With nothing there 60h reads the last
;;;;   byte again.
;;;; - The command byte (20h, 60h): KBD_INT, MOUSE_INT, SYS, the two
;;;;   disable bits, KCC (translation to set 1). Commands A7h, A8h, A9h
;;;;   (00h), AAh (55h), ABh (00h), ADh, AEh, C0h (80h), D0h, D1h (A20 and
;;;;   reset from the output port), D2h, D3h, D4h (to the mouse), DDh, DFh,
;;;;   F0h-FFh (FEh: a reset pulse). Writing a device re-enables its port.
;;;; - The keyboard: ACK FAh, RESEND FEh for an unknown command, F2h (ID
;;;;   ABh 41h translated, ABh 83h not), EEh, EDh, F0h (00h reads the set:
;;;;   43h, 41h or 3Fh translated), F3h, F4h, F5h, F6h, FAh, FCh, FFh (FAh
;;;;   AAh). Replies go before key data waiting and a new command drops
;;;;   replies not yet read (QEMU's command queue); 16 bytes at most.
;;;;   Keys while scanning is disabled are dropped.
;;;; - The keys (I8042-KEY): a key is its set-2 make code, bit 8 the E0h
;;;;   prefix; it is sent in set 2 (break F0h) or, with KCC, in set 1 (the
;;;;   make code with bit 7 for the break), for the keys listed below (their
;;;;   set-1 codes are QEMU's translate_table's). Set 3 and other keys are
;;;;   refused, said once.
;;;; - The mouse: E6h, E7h, E8h, E9h (ACK, status, resolution, rate),
;;;;   EAh, EBh (a packet), ECh, EEh (wrap: bytes echoed), F0h, F2h (the
;;;;   ID: 0, 3 after rates 200 100 80, 4 after 200 200 80), F3h, F4h,
;;;;   F5h, F6h, FFh (FAh AAh ID); packets of 3 bytes (4 for IDs 3 and 4)
;;;;   while it is enabled in stream mode, movement clamped to -127..127
;;;;   (I8042-MOUSE).
;;;; - The host (I8042-PAD): the pad's buttons as keys (cross Enter,
;;;;   circle Esc, square Space, triangle Tab, the D-pad the arrows,
;;;;   select Backspace, start F1, L1 PgUp, R1 PgDn, L2 Ctrl, R2 Shift),
;;;;   and the pointer (src/lib's host-pointer: touched is the left
;;;;   button) as the mouse's movement over a screen the machine names.

(in-package :dev.ps2)

;;; keys: the set-2 make code, bit 8 for the E0h prefix
(defconstant +key-esc+ #x76)
(defconstant +key-enter+ #x5A)
(defconstant +key-tab+ #x0D)
(defconstant +key-space+ #x29)
(defconstant +key-backspace+ #x66)
(defconstant +key-up+ #x175)
(defconstant +key-down+ #x172)
(defconstant +key-left+ #x16B)
(defconstant +key-right+ #x174)
(defconstant +key-lctrl+ #x14)
(defconstant +key-lalt+ #x11)
(defconstant +key-lshift+ #x12)
(defconstant +key-f1+ #x05)
(defconstant +key-f2+ #x06)
(defconstant +key-y+ #x35)
(defconstant +key-n+ #x31)
(defconstant +key-pgup+ #x17D)
(defconstant +key-pgdn+ #x17A)

;;; the status and command byte's bits ([QEMU-PC] pckbd.c)
(defconstant +st-obf+ #x01)
(defconstant +st-selftest+ #x04)
(defconstant +st-cmd+ #x08)
(defconstant +st-unlocked+ #x10)
(defconstant +st-mouse-obf+ #x20)
(defconstant +mode-kbd-int+ #x01)
(defconstant +mode-mouse-int+ #x02)
(defconstant +mode-kbd-off+ #x10)
(defconstant +mode-mouse-off+ #x20)
(defconstant +mode-kcc+ #x40)
;;; the waiting sources (pending)
(defconstant +pend-ctrl-kbd+ #x04)
(defconstant +pend-ctrl-aux+ #x08)
(defconstant +pend-kbd+ #x10)
(defconstant +pend-aux+ #x20)
;;; the queues in the baseline's words
(defconstant +kq+ 0)
(defconstant +mq+ 16)
(defconstant +qsize+ 16)
;;; reasons refused
(defconstant +rf-set3+ 0)
(defconstant +rf-key+ 1)
(defconstant +rf-cmd+ 2)

(defstruct (kbc (:include dev) (:conc-name kc-))
  (status 0 :type u32)
  (mode 0 :type u32)
  (outport 0 :type u32)
  (pending 0 :type u32)
  (wcmd 0 :type u32)                      ; the controller command whose data byte is next, 0 none
  (cbdata 0 :type u32)                    ; the controller's reply
  (obdata 0 :type u32)                    ; the byte 60h last gave
  (obsrc 0 :type u32)                     ; where the full output buffer's byte comes from: 1 keyboard, 2 mouse, 4 controller
  (reset-request 0 :type u32)             ; 1: the CPU was asked to reset (FEh, D1h bit 0 clear); the board clears it
  ;; the keyboard
  (kr 0 :type u32) (kn 0 :type u32)       ; its queue: the first byte, the bytes
  (kc 0 :type u32)                        ; command replies at the queue's front not yet read
  (kcmd 0 :type u32)                      ; the command whose data byte is next, 0 none
  (kscan 1 :type u32)
  (kset 2 :type u32)
  (kled 0 :type u32)
  (keys-sent 0 :type u64)
  (pad 0 :type u32)                       ; the pad's buttons last seen
  ;; the mouse
  (mr 0 :type u32) (mn 0 :type u32)
  (mcmd 0 :type u32)
  (mstatus 0 :type u32)                   ; 40h remote, 20h enabled, 10h 2:1 scaling
  (mres 2 :type u32)
  (mrate 100 :type u32)
  (mtype 0 :type u32)
  (mdetect 0 :type u32)
  (mwrap 0 :type u32)
  (mdx 0 :type s32)
  (mdy 0 :type s32)
  (mbuttons 0 :type u32)
  (px #xFFFFFFFF :type u32)               ; the pointer last seen, #xFFFFFFFF none
  (py 0 :type u32))

(defmacro q (c i) `(aref (dev-regs ,c) ,i))

;;; ---- the devices' queues -------------------------------------------------------------------

(defun kq-put (c b)
  "a byte at the keyboard queue's end"
  (declare (type kbc c) (type u32 b))
  (when (< (kc-kn c) +qsize+)
    (setf (q c (+ +kq+ (logand (+ (kc-kr c) (kc-kn c)) 15))) (logand b #xFF)
          (kc-kn c) (+ (kc-kn c) 1)))
  nil)

(defun kq-reply (c n b1 b2 b3)
  "the keyboard's reply of N bytes (B1 B2 B3) at the queue's front, replies not yet read dropped first"
  (declare (type kbc c) (type u32 n b1 b2 b3))
  (setf (kc-kr c) (logand (+ (kc-kr c) (kc-kc c)) 15) (kc-kn c) (- (kc-kn c) (kc-kc c)) (kc-kc c) 0)
  (when (> (+ (kc-kn c) n) +qsize+)                                    ; room for the reply: the oldest keys go
    (setf (kc-kn c) (- +qsize+ n)))
  (setf (kc-kr c) (logand (- (+ (kc-kr c) 16) n) 15) (kc-kn c) (+ (kc-kn c) n) (kc-kc c) n)
  (setf (q c (+ +kq+ (kc-kr c))) b1)
  (when (> n 1) (setf (q c (+ +kq+ (logand (+ (kc-kr c) 1) 15))) b2))
  (when (> n 2) (setf (q c (+ +kq+ (logand (+ (kc-kr c) 2) 15))) b3))
  nil)

(defun kq-take (c)
  (declare (type kbc c))
  (if (= (kc-kn c) 0)
      (q c (+ +kq+ (logand (+ (kc-kr c) 15) 15)))                       ; empty: the last byte again (QEMU)
      (let ((b (q c (+ +kq+ (kc-kr c)))))
        (declare (type u32 b))
        (setf (kc-kr c) (logand (+ (kc-kr c) 1) 15) (kc-kn c) (- (kc-kn c) 1))
        (when (> (kc-kc c) 0) (setf (kc-kc c) (- (kc-kc c) 1)))
        b)))

(defun mq-put (c b)
  (declare (type kbc c) (type u32 b))
  (when (< (kc-mn c) +qsize+)
    (setf (q c (+ +mq+ (logand (+ (kc-mr c) (kc-mn c)) 15))) (logand b #xFF)
          (kc-mn c) (+ (kc-mn c) 1)))
  nil)

(defun mq-take (c)
  (declare (type kbc c))
  (if (= (kc-mn c) 0)
      (q c (+ +mq+ (logand (+ (kc-mr c) 15) 15)))
      (let ((b (q c (+ +mq+ (kc-mr c)))))
        (declare (type u32 b))
        (setf (kc-mr c) (logand (+ (kc-mr c) 1) 15) (kc-mn c) (- (kc-mn c) 1))
        b)))

;;; ---- the controller's output buffer and lines ----------------------------------------------

(defun pending (c)
  "the sources waiting, a port's only while its command-byte disable bit is clear"
  (declare (type kbc c))
  (let ((p (logior (if (> (kc-kn c) 0) +pend-kbd+ 0) (if (> (kc-mn c) 0) +pend-aux+ 0)
                   (logand (kc-pending c) (logior +pend-ctrl-kbd+ +pend-ctrl-aux+)))))
    (declare (type u32 p))
    (logand p (logior (wrap 32 (lognot (kc-mode c))) (logior +pend-ctrl-kbd+ +pend-ctrl-aux+)))))

(defun lines-update (c)
  "IRQ 1 (bit 0) and IRQ 12 (bit 1) from OBF, its source and the command byte"
  (declare (type kbc c))
  (let ((s (kc-status c)) (m (kc-mode c)))
    (declare (type u32 s m))
    (setf (dev-irq c)
          (cond ((not (logbitp 0 s)) 0)
                ((logbitp 5 s) (if (logbitp 1 m) 2 0))
                ((and (logbitp 0 m) (not (logbitp 4 m))) 1)
                (t 0))))
  nil)

(defun ob-fill (c)
  "the output buffer marked full for the first source waiting ([QEMU-PC] kbd_update_irq), when it is empty; its
   byte is taken when 60h is read"
  (declare (type kbc c))
  (unless (logbitp 0 (kc-status c))
    (let ((p (pending c)))
      (declare (type u32 p))
      (unless (= p 0)
        (cond ((/= (logand p +pend-ctrl-kbd+) 0)
               (setf (kc-obsrc c) 4 (kc-status c) (logior (kc-status c) +st-obf+)))
              ((/= (logand p +pend-ctrl-aux+) 0)
               (setf (kc-obsrc c) 4 (kc-status c) (logior (kc-status c) +st-obf+ +st-mouse-obf+)))
              ((/= (logand p +pend-kbd+) 0)
               (setf (kc-obsrc c) 1 (kc-status c) (logior (kc-status c) +st-obf+)))
              (t (setf (kc-obsrc c) 2 (kc-status c) (logior (kc-status c) +st-obf+ +st-mouse-obf+)))))))
  (lines-update c)
  nil)

(defun ctrl-reply (c b aux)
  "the controller's own byte B for the output buffer, as the mouse's when AUX is 1"
  (declare (type kbc c) (type u32 b aux))
  (setf (kc-cbdata c) (logand b #xFF)
        (kc-pending c) (logior (logand (kc-pending c) (wrap 32 (lognot (logior +pend-ctrl-kbd+ +pend-ctrl-aux+))))
                               (if (= aux 1) +pend-ctrl-aux+ +pend-ctrl-kbd+)))
  (ob-fill c))

(defun kbc-lines (c)
  "the interrupt lines: bit 0 IRQ 1, bit 1 IRQ 12"
  (declare (type kbc c))
  (dev-irq c))

(defun kbc-a20 (c)
  "the output port's A20 gate"
  (declare (type kbc c))
  (ldb (byte 1 1) (kc-outport c)))

(defun kbc-reset-request (c)
  "1: the CPU was asked to reset (FEh, or D1h with bit 0 clear) since the board last took the request"
  (declare (type kbc c))
  (kc-reset-request c))

(defun kbc-reset-taken (c)
  "the board took the reset request"
  (declare (type kbc c))
  (setf (kc-reset-request c) 0)
  nil)

(defun kbc-keys-sent (c)
  (declare (type kbc c))
  (kc-keys-sent c))

;;; ---- the keyboard --------------------------------------------------------------------------

(defun kbd-reset (c)
  "[QEMU-PC] ps2_reset_keyboard: scanning on, set 2, the LEDs off, the queue empty"
  (declare (type kbc c))
  (setf (kc-kscan c) 1 (kc-kset c) 2 (kc-kled c) 0 (kc-kr c) 0 (kc-kn c) 0 (kc-kc c) 0 (kc-kcmd c) 0)
  nil)

(defun translating-p (c)
  (declare (type kbc c))
  (/= (logand (kc-mode c) +mode-kcc+) 0))

(defun kbd-write (c v)
  "a byte to the keyboard ([QEMU-PC] ps2_write_keyboard)"
  (declare (type kbc c) (type u32 v))
  (let ((cmd (kc-kcmd c)))
    (declare (type u32 cmd))
    (setf (kc-kcmd c) 0)
    (case cmd
      (#xFC (kq-reply c 1 #xFA 0 0))
      (#xF0 (cond ((= v 0) (kq-reply c 2 #xFA (if (translating-p c) (case (kc-kset c) (1 #x43) (2 #x41) (t #x3F))
                                                  (kc-kset c)) 0))
                  ((<= v 3) (setf (kc-kset c) v) (kq-reply c 1 #xFA 0 0))
                  (t (kq-reply c 1 #xFE 0 0))))
      (#xED (setf (kc-kled c) v) (kq-reply c 1 #xFA 0 0))
      (#xF3 (kq-reply c 1 #xFA 0 0))
      (t (case v
           (0 (kq-reply c 1 #xFA 0 0))
           (#xF2 (kq-reply c 3 #xFA #xAB (if (translating-p c) #x41 #x83)))
           (#xEE (kq-reply c 1 #xEE 0 0))
           (#xF4 (setf (kc-kscan c) 1) (kq-reply c 1 #xFA 0 0))
           ((#xF0 #xED #xF3 #xFC) (setf (kc-kcmd c) v) (kq-reply c 1 #xFA 0 0))
           (#xF5 (kbd-reset c) (setf (kc-kscan c) 0) (kq-reply c 1 #xFA 0 0))
           (#xF6 (kbd-reset c) (kq-reply c 1 #xFA 0 0))
           (#xFF (kbd-reset c) (kq-reply c 2 #xFA #xAA 0))
           (#xFA (kq-reply c 1 #xFA 0 0))
           (t (kq-reply c 1 #xFE 0 0))))))
  nil)

(defun set1-code (key)
  "the set-1 make code of KEY (a set-2 code, bit 8 E0h), 0 for a key not listed ([QEMU-PC] translate_table)"
  (declare (type u32 key))
  (case (logand key #xFF)
    (#x76 1) (#x5A #x1C) (#x0D #x0F) (#x29 #x39) (#x66 #x0E) (#x75 #x48) (#x72 #x50) (#x6B #x4B) (#x74 #x4D)
    (#x14 #x1D) (#x11 #x38) (#x12 #x2A) (#x05 #x3B) (#x06 #x3C) (#x35 #x15) (#x31 #x31) (#x7D #x49) (#x7A #x51)
    (t 0)))

(defun kbc-key (c key down)
  "KEY (its set-2 make code, bit 8 the E0h prefix) pressed (DOWN 1) or released, to the keyboard's queue"
  (declare (type kbc c) (type u32 key down))
  (when (= (kc-kscan c) 1)
    (cond ((= (kc-kset c) 3)
           (dev-refuse c +rf-set3+ "ps2: the keyboard's scan code set 3 is not described: keys dropped"))
          ((or (translating-p c) (= (kc-kset c) 1))
           (let ((s1 (set1-code key)))
             (declare (type u32 s1))
             (if (= s1 0)
                 (dev-refuse c +rf-key+ "ps2: a key with no set-1 code listed: " (hex key 3) " dropped")
                 (progn (when (logbitp 8 key) (kq-put c #xE0))
                        (kq-put c (if (= down 1) s1 (logior s1 #x80)))
                        (setf (kc-keys-sent c) (+ (kc-keys-sent c) 1))))))
          (t (when (logbitp 8 key) (kq-put c #xE0))
             (unless (= down 1) (kq-put c #xF0))
             (kq-put c (logand key #xFF))
             (setf (kc-keys-sent c) (+ (kc-keys-sent c) 1))))
    (ob-fill c))
  nil)

;;; ---- the mouse -----------------------------------------------------------------------------

(defun clamp127 (x)
  (declare (type s32 x))
  (cond ((> x 127) 127) ((< x -127) -127) (t x)))

(defun mouse-packet (c)
  "one packet of the movement and buttons ([QEMU-PC] ps2_mouse_send_packet) -> 1, or 0 with no room"
  (declare (type kbc c))
  (if (< (- +qsize+ (kc-mn c)) (if (= (kc-mtype c) 0) 3 4))
      0
      (let ((dx (clamp127 (kc-mdx c))) (dy (clamp127 (kc-mdy c))))
        (declare (type s32 dx dy))
        (mq-put c (logior 8 (if (< dx 0) #x10 0) (if (< dy 0) #x20 0) (logand (kc-mbuttons c) 7)))
        (mq-put c (logand dx #xFF))
        (mq-put c (logand dy #xFF))
        (unless (= (kc-mtype c) 0) (mq-put c 0))                        ; the wheel: none
        (setf (kc-mdx c) (- (kc-mdx c) dx) (kc-mdy c) (- (kc-mdy c) dy))
        1)))

(defun mouse-sync (c force)
  "packets while the mouse is enabled in stream mode and moved (or FORCE, a button changed)"
  (declare (type kbc c) (type u32 force))
  (when (= (logand (kc-mstatus c) #x60) #x20)
    (let ((go 1) (f force))
      (declare (type u32 go f))
      (dotimes (k 8)
        (when (and (= go 1) (or (= f 1) (/= (kc-mdx c) 0) (/= (kc-mdy c) 0)))
          (if (= (mouse-packet c) 1) (setq f 0) (setq go 0))))))
  nil)

(defun mouse-write (c v)
  "a byte to the mouse ([QEMU-PC] ps2_write_mouse)"
  (declare (type kbc c) (type u32 v))
  (let ((cmd (kc-mcmd c)))
    (declare (type u32 cmd))
    (cond
      ((= cmd #xF3)
       (setf (kc-mrate c) v (kc-mcmd c) 0)
       (setf (kc-mdetect c)
             (case (kc-mdetect c)
               (1 (case v (100 2) (200 3) (t 0)))
               (2 (when (= v 80) (setf (kc-mtype c) 3)) 0)
               (3 (when (= v 80) (setf (kc-mtype c) 4)) 0)
               (t (if (= v 200) 1 0))))
       (mq-put c #xFA))
      ((= cmd #xE8) (setf (kc-mres c) v (kc-mcmd c) 0) (mq-put c #xFA))
      ((and (= (kc-mwrap c) 1) (= v #xEC)) (setf (kc-mwrap c) 0) (mq-put c #xFA))
      ((and (= (kc-mwrap c) 1) (/= v #xFF)) (mq-put c v))
      (t (case v
           (#xE6 (setf (kc-mstatus c) (logand (kc-mstatus c) #xEF)) (mq-put c #xFA))
           (#xE7 (setf (kc-mstatus c) (logior (kc-mstatus c) #x10)) (mq-put c #xFA))
           (#xEA (setf (kc-mstatus c) (logand (kc-mstatus c) #xBF)) (mq-put c #xFA))
           (#xEE (setf (kc-mwrap c) 1) (mq-put c #xFA))
           (#xF0 (setf (kc-mstatus c) (logior (kc-mstatus c) #x40)) (mq-put c #xFA))
           (#xF2 (mq-put c #xFA) (mq-put c (kc-mtype c)))
           ((#xE8 #xF3) (setf (kc-mcmd c) v) (mq-put c #xFA))
           (#xE9 (mq-put c #xFA) (mq-put c (kc-mstatus c)) (mq-put c (kc-mres c)) (mq-put c (kc-mrate c)))
           (#xEB (mq-put c #xFA) (mouse-packet c))
           (#xF4 (setf (kc-mstatus c) (logior (kc-mstatus c) #x20)) (mq-put c #xFA))
           (#xF5 (setf (kc-mstatus c) (logand (kc-mstatus c) #xDF)) (mq-put c #xFA))
           (#xF6 (setf (kc-mrate c) 100 (kc-mres c) 2 (kc-mstatus c) 0) (mq-put c #xFA))
           (#xFF (setf (kc-mrate c) 100 (kc-mres c) 2 (kc-mstatus c) 0 (kc-mtype c) 0 (kc-mwrap c) 0
                       (kc-mr c) 0 (kc-mn c) 0)
                 (mq-put c #xFA) (mq-put c #xAA) (mq-put c 0))
           (t (mq-put c #xFE))))))
  nil)

(defun kbc-mouse (c dx dy buttons)
  "the mouse moved DX right and DY up (counts), BUTTONS (bit 0 left, 1 right, 2 middle) held"
  (declare (type kbc c) (type s32 dx dy) (type u32 buttons))
  (let ((changed (if (= (logand buttons 7) (kc-mbuttons c)) 0 1)))
    (declare (type u32 changed))
    (setf (kc-mdx c) (+ (kc-mdx c) dx) (kc-mdy c) (+ (kc-mdy c) dy) (kc-mbuttons c) (logand buttons 7))
    (when (> (kc-mdx c) 4096) (setf (kc-mdx c) 4096))
    (when (< (kc-mdx c) -4096) (setf (kc-mdx c) -4096))
    (when (> (kc-mdy c) 4096) (setf (kc-mdy c) 4096))
    (when (< (kc-mdy c) -4096) (setf (kc-mdy c) -4096))
    (mouse-sync c changed))
  (ob-fill c)
  nil)

(defun kbc-mouse-buttons (c)
  (declare (type kbc c))
  (kc-mbuttons c))

;;; ---- the controller's ports ----------------------------------------------------------------

(defun ctrl-command (c v)
  "a command to port 64h ([QEMU-PC] kbd_write_command)"
  (declare (type kbc c) (type u32 v))
  (when (= (logand v #xF0) #xF0)                                       ; pulse: bit 0 low resets
    (setq v (if (logbitp 0 v) #xFF #xFE)))
  (case v
    (#x20 (ctrl-reply c (kc-mode c) 0))
    ((#x60 #xD1 #xD2 #xD3 #xD4) (setf (kc-wcmd c) v))
    (#xA7 (setf (kc-mode c) (logior (kc-mode c) +mode-mouse-off+)))
    (#xA8 (setf (kc-mode c) (logand (kc-mode c) (wrap 32 (lognot +mode-mouse-off+)))) (ob-fill c))
    (#xA9 (ctrl-reply c 0 0))
    (#xAA (setf (kc-status c) (logior (kc-status c) +st-selftest+)) (ctrl-reply c #x55 0))
    (#xAB (ctrl-reply c 0 0))
    (#xAD (setf (kc-mode c) (logior (kc-mode c) +mode-kbd-off+)))
    (#xAE (setf (kc-mode c) (logand (kc-mode c) (wrap 32 (lognot +mode-kbd-off+)))) (ob-fill c))
    (#xC0 (ctrl-reply c #x80 0))
    (#xD0 (ctrl-reply c (kc-outport c) 0))
    (#xDD (setf (kc-outport c) (logand (kc-outport c) #xFD)))
    (#xDF (setf (kc-outport c) (logior (kc-outport c) 2)))
    (#xFE (setf (kc-reset-request c) 1))
    (#xFF nil)
    (t (dev-refuse c +rf-cmd+ "ps2: an i8042 command not described: " (hex v 2) " (ignored, as QEMU does)")))
  nil)

(defun ctrl-data (c v)
  "a byte to port 60h: the data of the command waiting, else to the keyboard ([QEMU-PC] kbd_write_data)"
  (declare (type kbc c) (type u32 v))
  (let ((w (kc-wcmd c)))
    (declare (type u32 w))
    (setf (kc-wcmd c) 0)
    (case w
      (0 (kbd-write c v)
         (setf (kc-mode c) (logand (kc-mode c) (wrap 32 (lognot +mode-kbd-off+)))))
      (#x60 (setf (kc-mode c) v))
      (#xD2 (ctrl-reply c v 0))
      (#xD3 (ctrl-reply c v 1))
      (#xD1 (setf (kc-outport c) v)
            (unless (logbitp 0 v) (setf (kc-reset-request c) 1)))
      (#xD4 (mouse-write c v)
            (setf (kc-mode c) (logand (kc-mode c) (wrap 32 (lognot +mode-mouse-off+))))))
    (lines-update c)
    (ob-fill c))
  nil)

(defun kbc-read (c port)
  "a byte from port 60h (the output buffer: emptied, the next byte waiting taken) or 64h (the status)"
  (declare (type kbc c) (type u32 port))
  (if (= (logand port 4) 4)
      (kc-status c)
      (progn
        (when (logbitp 0 (kc-status c))                                   ; [QEMU-PC] kbd_read_data
          (setf (kc-status c) (logand (kc-status c) (wrap 32 (lognot (logior +st-obf+ +st-mouse-obf+)))))
          (case (kc-obsrc c)
            (1 (setf (kc-obdata c) (kq-take c)))
            (2 (setf (kc-obdata c) (mq-take c)))
            (t (setf (kc-obdata c) (kc-cbdata c)
                     (kc-pending c) (logand (kc-pending c)
                                            (wrap 32 (lognot (logior +pend-ctrl-kbd+ +pend-ctrl-aux+)))))))
          (lines-update c)
          (mouse-sync c 0)
          (ob-fill c))
        (kc-obdata c))))

(defun kbc-write (c port v)
  "a byte to port 60h (data) or 64h (command)"
  (declare (type kbc c) (type u32 port v))
  (if (= (logand port 4) 4)
      (progn (setf (kc-status c) (logior (kc-status c) +st-cmd+))
             (ctrl-command c (logand v #xFF)))
      (progn (setf (kc-status c) (logand (kc-status c) (wrap 32 (lognot +st-cmd+))))
             (ctrl-data c (logand v #xFF))))
  nil)

(defun kbc-reset (c)
  "power-on ([QEMU-PC] kbd_reset, ps2 reset): interrupts on, both ports enabled, A20 on, the devices reset"
  (declare (type kbc c))
  (dev-reset c)
  (setf (kc-mode c) (logior +mode-kbd-int+ +mode-mouse-int+)
        (kc-status c) (logior +st-cmd+ +st-unlocked+)
        (kc-outport c) #xCF                                                ; reset, A20, the ones
        (kc-pending c) 0 (kc-wcmd c) 0 (kc-cbdata c) 0 (kc-obdata c) 0 (kc-obsrc c) 0 (kc-reset-request c) 0
        (kc-keys-sent c) 0 (kc-pad c) 0
        (kc-mr c) 0 (kc-mn c) 0 (kc-mcmd c) 0 (kc-mstatus c) 0 (kc-mres c) 2 (kc-mrate c) 100 (kc-mtype c) 0
        (kc-mdetect c) 0 (kc-mwrap c) 0 (kc-mdx c) 0 (kc-mdy c) 0 (kc-mbuttons c) 0 (kc-px c) #xFFFFFFFF (kc-py c) 0)
  (kbd-reset c)
  nil)

;;; ---- the host's pad and pointer ------------------------------------------------------------

(defun pad-key (bit)
  "the key the host pad's button BIT (src/lib pad order) stands for, 0 none"
  (declare (type u32 bit))
  (case bit
    (0 +key-backspace+) (3 +key-f1+) (4 +key-up+) (5 +key-right+) (6 +key-down+) (7 +key-left+)
    (8 +key-lctrl+) (9 +key-lshift+) (10 +key-pgup+) (11 +key-pgdn+) (12 +key-tab+) (13 +key-esc+)
    (14 +key-enter+) (15 +key-space+) (t 0)))

(defun kbc-pad (c digital pointer width height)
  "the host's pad (DIGITAL: host-pad-state's 16 button bits) as key presses and releases, and its pointer (POINTER:
   host-pointer's value) as the mouse over a screen of WIDTH x HEIGHT dots"
  (declare (type kbc c) (type u32 digital width height) (type u64 pointer))
  (let ((old (kc-pad c)) (new (logand digital #xFFFF)))
    (declare (type u32 old new))
    (unless (= old new)
      (dotimes (b 16)
        (let ((k (pad-key b)))
          (declare (type u32 k))
          (unless (or (= k 0) (= (ldb (byte 1 b) old) (ldb (byte 1 b) new)))
            (kbc-key c k (if (logbitp b new) 1 0)))))
      (setf (kc-pad c) new)))
  (let ((x (ldb (byte 16 16) pointer)) (y (ldb (byte 16 0) pointer)) (down (ldb (byte 1 32) pointer)))
    (declare (type u32 x y down))
    (when (or (= down 1) (/= (kc-mbuttons c) 0))
      (if (= (kc-px c) #xFFFFFFFF)
          (kbc-mouse c 0 0 down)
          (let ((nx (ash (* x width) -16)) (ox (ash (* (kc-px c) width) -16))
                (ny (ash (* y height) -16)) (oy (ash (* (kc-py c) height) -16)))
            (declare (type s32 nx ox ny oy))
            (kbc-mouse c (- nx ox) (- oy ny) down)))
      (setf (kc-px c) (if (= down 1) x #xFFFFFFFF) (kc-py c) y)))
  nil)
