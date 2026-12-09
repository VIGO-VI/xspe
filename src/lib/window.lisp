;;;; window.lisp - the abstract window state: the window's size, scale, mode, focus and close, its events with their stamps, and what the run wants of it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The window as the audio state is the sound and the HID state the input (docs/window.md). The build's
;;;; window host (XSPE_WINDOW_HOST, one a build: sdl3, x11_xcb, x11_xlib, win_raw, none; the aliases sdl,
;;;; x11, win) writes it in place; the run loop, the machines and the presenter read it with HOST-WIN-GET,
;;;; HOST-WIN-STAMP and the ring's readers, loads inline in the window resolute's header
;;;; (tools/ctil/resolute/window/window.h): no call. The one call is HOST-WIN-PUMP, which drains the window
;;;; system without waiting.
;;;;
;;;; The state: the flags (WIN-OPEN, WIN-FOCUS, WIN-MINIMISED, WIN-CLOSE, WIN-OFFSCREEN, the cursor's), the
;;;; logical size and the size in pixels (w | h << 16), the scale (pixels a logical unit, q16) and its DPI,
;;;; the display's refresh (mHz), the mode (windowed, full screen at the display's mode, borderless over
;;;; the display), the present mode in use (fifo, mailbox, immediate), and the count of resizes; the stamps
;;;; of the last close, resize and focus change in nanoseconds of the host's monotonic clock (the input
;;;; back end's clock too: HIDB-NOW).
;;;;
;;;; The ring: each change is an event (its kind, its argument, its stamp) in a ring of WIN-RING; HOST-WIN-GET
;;;; WIN-HEAD counts every event ever noted, and a reader keeps its own count (WINDOW-EVENTS: the run loop's).
;;;; An event that changes nothing (an X ConfigureNotify of a move, a second close) is not one.
;;;;
;;;; What the run wants: HOST-WIN-WANT stores the mode, the present mode, the cursor (hidden, captured: the
;;;; mouse's relative motion for the HID state) and a size to fit; HOST-WIN-TITLE the title, a character a
;;;; call. Stores, inline: the next pump applies them with the window system's calls, and the window system's
;;;; answer comes back as events (a full screen is a MODE and a RESIZE).
;;;;
;;;; The reference bodies here are the state of a window system that does at once what it is asked, on a
;;;; display of 1920 x 1080: the none back end's (window.c), whose transitions (WIN-NOTE) they are. A test
;;;; injects the window system's events (HOST-WIN-INJECT); tests/window/state.lisp runs the same script
;;;; evaluated and lowered with window.c, against one golden.

(in-package :lib)

(defconstant win-ring 64 "the ring's entries")

;; HOST-WIN-GET's WHAT
(defconstant win-flags 0)
(defconstant win-size 1)
(defconstant win-pixels 2)
(defconstant win-scale 3)
(defconstant win-dpi 4)
(defconstant win-refresh 5)
(defconstant win-mode 6)
(defconstant win-present 7)
(defconstant win-resizes 8)
(defconstant win-head 9)
(defconstant win-host 10)

;; the flags
(defconstant win-open 1)
(defconstant win-focus 2)
(defconstant win-minimised 4)
(defconstant win-close 8)
(defconstant win-offscreen 16)
(defconstant win-cursor-hidden 32)
(defconstant win-cursor-captured 64)

;; the modes, and the present modes
(defconstant win-windowed 0)
(defconstant win-fullscreen 1)
(defconstant win-borderless 2)
(defconstant win-fifo 0)
(defconstant win-mailbox 1)
(defconstant win-immediate 2)

;; the events' kinds; the argument: RESIZE the pixels w | h << 16, FOCUS and MINIMISE 0 or 1, MODE the mode,
;; SCALE q16, REFRESH mHz
(defconstant win-ev-resize 1)
(defconstant win-ev-close 2)
(defconstant win-ev-focus 3)
(defconstant win-ev-minimise 4)
(defconstant win-ev-mode 5)
(defconstant win-ev-scale 6)
(defconstant win-ev-refresh 7)

;; HOST-WIN-WANT's WHAT; HOST-WIN-STAMP's
(defconstant win-want-mode 0)
(defconstant win-want-present 1)
(defconstant win-want-cursor 2)
(defconstant win-want-fit 3)
(defconstant win-stamp-close 0)
(defconstant win-stamp-resize 1)
(defconstant win-stamp-focus 2)

;; the back ends (HOST-WIN-GET WIN-HOST)
(defconstant win-host-none 0)
(defconstant win-host-sdl 1)
(defconstant win-host-x11 2)
(defconstant win-host-win 3)

;;; ---- the reference state: a window system that obeys at once, as window.c's none back end ----------

(defvar *ref-win* (make-array 11 :initial-element 0) "Reference only: HOST-WIN-GET's values")
(setf (aref *ref-win* win-scale) 65536 (aref *ref-win* win-dpi) 96)
(defvar *ref-win-stamps* (make-array 3 :initial-element 0) "Reference only: HOST-WIN-STAMP's")
(defvar *ref-win-kind* (make-array 64 :initial-element 0) "Reference only: the ring")
(defvar *ref-win-arg* (make-array 64 :initial-element 0))
(defvar *ref-win-ns* (make-array 64 :initial-element 0))
(defvar *ref-win-want* (make-array 4 :initial-element 0) "Reference only: the wants")
(defvar *ref-win-want-serial* 0)
(defvar *ref-win-applied* 0)
(defvar *ref-win-injected* nil "Reference only: the events injected, the last first")
(defvar *ref-win-windowed* 0 "Reference only: the pixels of the windowed size, kept while full screen")
(defvar *ref-win-clock* 0 "Reference only: the clock's nanoseconds (a test moves it)")
(defvar *ref-win-title* "" "Reference only: the title the window took last")
(defvar *ref-win-title-chars* nil)

(defun ref-win-reset ()
  "Reference only (tests): a closed window at scale 1, 96 DPI, the ring empty, nothing wanted"
  (dotimes (i 11) (setf (aref *ref-win* i) 0))
  (setf (aref *ref-win* win-scale) 65536 (aref *ref-win* win-dpi) 96)
  (dotimes (i 3) (setf (aref *ref-win-stamps* i) 0))
  (dotimes (i 64) (setf (aref *ref-win-kind* i) 0 (aref *ref-win-arg* i) 0 (aref *ref-win-ns* i) 0))
  (dotimes (i 4) (setf (aref *ref-win-want* i) 0))
  (setq *ref-win-want-serial* 0 *ref-win-applied* 0 *ref-win-injected* nil *ref-win-windowed* 0
        *ref-win-title* "" *ref-win-title-chars* nil)
  nil)

(defun ref-win-logical (pixels q16)
  "the logical size of PIXELS at the scale Q16, each side rounded to the nearest"
  (if (or (= q16 0) (= q16 65536))
      pixels
      (logior (ldb (byte 16 0) (floor (+ (* (ldb (byte 16 0) pixels) 65536) (floor q16 2)) q16))
              (ash (ldb (byte 16 0) (floor (+ (* (ldb (byte 16 16) pixels) 65536) (floor q16 2)) q16)) 16))))

(defun ref-win-flag (flag on)
  (setf (aref *ref-win* win-flags)
        (if on (logior (aref *ref-win* win-flags) flag) (logand (aref *ref-win* win-flags) (lognot flag)))))

(defun ref-win-note (kind arg ns)
  "window.c's WIN-NOTE: the window system's event KIND with ARG at NS into the state -> T when it changed it
   (a ring entry), NIL when it changed nothing"
  (let ((w *ref-win*) (f (aref *ref-win* win-flags)))
    (unless
        (cond
          ((= kind win-ev-resize)
           (unless (or (= arg (aref w win-pixels)) (= (ldb (byte 16 0) arg) 0) (= (ldb (byte 16 16) arg) 0))
             (setf (aref w win-pixels) arg (aref w win-size) (ref-win-logical arg (aref w win-scale))
                   (aref *ref-win-stamps* win-stamp-resize) ns
                   (aref w win-resizes) (ldb (byte 32 0) (+ (aref w win-resizes) 1)))
             t))
          ((= kind win-ev-close)
           (when (= (logand f win-close) 0)
             (setf (aref *ref-win-stamps* win-stamp-close) ns)
             (ref-win-flag win-close t)
             t))
          ((= kind win-ev-focus)
           (unless (eq (= (logand f win-focus) 0) (= arg 0))
             (setf (aref *ref-win-stamps* win-stamp-focus) ns)
             (ref-win-flag win-focus (/= arg 0))
             t))
          ((= kind win-ev-minimise)
           (unless (eq (= (logand f win-minimised) 0) (= arg 0))
             (ref-win-flag win-minimised (/= arg 0))
             t))
          ((= kind win-ev-mode)
           (unless (or (= arg (aref w win-mode)) (> arg win-borderless))
             (setf (aref w win-mode) arg)
             t))
          ((= kind win-ev-scale)
           (unless (or (= arg (aref w win-scale)) (= arg 0))
             (setf (aref w win-scale) arg (aref w win-dpi) (ash (+ (* arg 96) 32768) -16)
                   (aref w win-size) (ref-win-logical (aref w win-pixels) arg))
             t))
          ((= kind win-ev-refresh)
           (unless (= arg (aref w win-refresh))
             (setf (aref w win-refresh) arg)
             t)))
      (return-from ref-win-note nil))
    (let ((i (mod (aref w win-head) 64)))
      (setf (aref *ref-win-kind* i) kind (aref *ref-win-arg* i) arg (aref *ref-win-ns* i) ns
            (aref w win-head) (ldb (byte 32 0) (+ (aref w win-head) 1))))
    t))

(defun ref-win-apply-wants (ns)
  "window.c's none back end: the wants applied as a window system that obeys at once"
  (let ((w *ref-win*) (m (aref *ref-win-want* win-want-mode)) (fit (aref *ref-win-want* win-want-fit)))
    (unless (= *ref-win-want-serial* *ref-win-applied*)
      (setq *ref-win-applied* *ref-win-want-serial*)
      (when (and (<= m win-borderless) (/= m (aref w win-mode)))
        (when (= (aref w win-mode) win-windowed)
          (setq *ref-win-windowed* (aref w win-pixels)))
        (ref-win-note win-ev-mode m ns)
        (ref-win-note win-ev-resize (if (= m win-windowed) *ref-win-windowed* (logior 1920 (ash 1080 16))) ns))
      (when (and (/= fit 0) (= (aref w win-mode) win-windowed))
        ;; a logical size: its pixels at the scale
        (let ((q (aref w win-scale)))
          (ref-win-note win-ev-resize
                        (logior (ldb (byte 16 0) (ash (+ (* (ldb (byte 16 0) fit) q) 32768) -16))
                                (ash (ldb (byte 16 0) (ash (+ (* (ldb (byte 16 16) fit) q) 32768) -16)) 16))
                        ns))
        (setf (aref *ref-win-want* win-want-fit) 0))
      (ref-win-flag win-cursor-hidden (/= (logand (aref *ref-win-want* win-want-cursor) 1) 0))
      (ref-win-flag win-cursor-captured (/= (logand (aref *ref-win-want* win-want-cursor) 2) 0))
      (when (<= (aref *ref-win-want* win-want-present) win-immediate)
        (setf (aref w win-present) (aref *ref-win-want* win-want-present))))
    nil))

;;; ---- the host interface ----------------------------------------------------------------------------

;; the window system's events now, without waiting: each noted (a change, a ring entry), the wants applied, the
;; title given -> the events noted
(defhost host-win-pump () u32
  (let ((head (aref *ref-win* win-head)))
    (dolist (e (reverse *ref-win-injected*))
      (ref-win-note (first e) (second e) (if (= (third e) 0) *ref-win-clock* (third e))))
    (setq *ref-win-injected* nil)
    (ref-win-apply-wants *ref-win-clock*)
    (ldb (byte 32 0) (- (aref *ref-win* win-head) head))))

;; a window system's event of KIND with ARG at NS (0: the pump's now), noted at the next pump: a test's, a
;; script's. Every back end takes them
(defhost host-win-inject ((kind u32) (arg u32) (ns u64)) nil
  (push (list kind arg ns) *ref-win-injected*)
  nil)

;; the state's WHAT (WIN-FLAGS ... WIN-HOST)
(defhost host-win-get ((what u32)) u32
  (if (< what 11) (aref *ref-win* what) 0))

;; the stamp of the last close, resize or focus change (WIN-STAMP-*), nanoseconds; 0 for none
(defhost host-win-stamp ((what u32)) u64
  (if (< what 3) (aref *ref-win-stamps* what) 0))

;; the window host's monotonic clock now, nanoseconds: its stamps' clock
(defhost host-win-now () u64 *ref-win-clock*)

;; the ring's event number I (counted from the first noted): its kind, its argument, its stamp
(defhost host-win-ring-kind ((i u32)) u32 (aref *ref-win-kind* (mod i 64)))
(defhost host-win-ring-arg ((i u32)) u32 (aref *ref-win-arg* (mod i 64)))
(defhost host-win-ring-ns ((i u32)) u64 (aref *ref-win-ns* (mod i 64)))
(storeless-hosts host-win-now host-win-get host-win-stamp host-win-ring-kind host-win-ring-arg host-win-ring-ns)

;; WHAT (WIN-WANT-*) is VALUE from the next pump on
(defhost host-win-want ((what u32) (value u32)) nil
  (when (and (< what 4) (/= (aref *ref-win-want* what) value))
    (setf (aref *ref-win-want* what) value)
    (setq *ref-win-want-serial* (ldb (byte 32 0) (+ *ref-win-want-serial* 1))))
  nil)

;; the title, a character a call: 0 ends it, and the next pump gives it to the window
(defhost host-win-title ((c u32)) nil
  (if (= c 0)
      (setq *ref-win-title* (coerce (reverse *ref-win-title-chars*) 'string) *ref-win-title-chars* nil)
      (push (code-char c) *ref-win-title-chars*))
  nil)

;;; ---- the run loop's reader -------------------------------------------------------------------------

(declaim (type u32 *win-seen* *win-lost*) (type u64 *win-close-ns* *win-resize-ns*))
(defparameter *win-seen* 0 "the ring's events the run loop has read")
(defparameter *win-lost* 0 "events the ring dropped before the run loop read them")
(defparameter *win-close-ns* 0 "the stamp of the close the run loop read, 0 for none")
(defparameter *win-resize-ns* 0 "the stamp of the last resize the run loop read")

(defun window-events ()
  "the window's events since the last call, read in place from the ring, oldest first: a close's and a resize's
   stamps kept, a resize said at --log 2 -> 1 when a close was among them. The ring holds WIN-RING: more than
   that since the last call, and the oldest are counted lost"
  (let ((head (host-win-get win-head)) (closed 0))
    (declare (type u32 head closed))
    (when (> (wrap 32 (- head *win-seen*)) win-ring)
      (setq *win-lost* (wrap 32 (+ *win-lost* (- head *win-seen* win-ring)))
            *win-seen* (wrap 32 (- head win-ring))))
    (loop while (/= *win-seen* head)
          do (let ((kind (host-win-ring-kind *win-seen*)) (arg (host-win-ring-arg *win-seen*))
                   (ns (host-win-ring-ns *win-seen*)))
               (declare (type u32 kind arg) (type u64 ns))
               (cond ((= kind win-ev-close)
                      (setq closed 1 *win-close-ns* ns))
                     ((= kind win-ev-resize)
                      (setq *win-resize-ns* ns)
                      (say 2 "run: the window is " (udec (ldb (byte 16 0) arg)) " x " (udec (ldb (byte 16 16) arg))
                           " pixels"))))
             (setq *win-seen* (wrap 32 (+ *win-seen* 1))))
    closed))
