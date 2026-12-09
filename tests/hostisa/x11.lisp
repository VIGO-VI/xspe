;;;; x11.lisp - the command-ISA solver (src/isel/hostisa.lisp) on the x11_xcb + software rasterizer frame: every choice priced, the table emitted.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The frame: the guest's frame (its input sampled at its start), the mixer's period (movable), the raster
;;;; of a 640 x 480 picture, the PresentPixmap. Two guests: one of 6 ms a frame, one of 11 ms (where a FIFO's
;;;; blocking order shows a frame on every other vblank). Then the fiber switches' code forms on five host
;;;; CPUs. tests/hostisa/run.sh takes the C table from between the "--- C" lines.

(in-package :isel)

(defun x11-frame (name guest-ns)
  (eval `(defhostframe ,name :isa x11-xcb :threads unix :cpu x86-64 :refresh 16666667
           :steps ((guest :work ,guest-ns :jitter 0)
                   (mix :work 500000 :movable t)
                   (raster :cmd (screen raster) :counts (:pixels 307200))
                   (present :cmd (x11-xcb present-pixmap) :scanout t))
           :fibers ((machine :gpr 6 :mxcsr t :errno t :canary t :thread 0)
                    (present-tail :gpr 2 :errno t :thread 0)))))

(dolist (g '((x11-6ms 6000000) (x11-11ms 11000000)))
  (x11-frame (first g) (second g))
  (let ((all (hostisa-solve (first g))))
    (host-write-string (format nil "== ~A: ~D choices, the best first" (string-downcase (symbol-name (first g))) (length all)))
    (host-newline)
    (hostisa-print all)
    (host-write-string "--- C") (host-newline)
    (hostisa-emit-c (first g) (first all))
    (host-write-string "--- C") (host-newline)))

;; fiber switches: the machine's fiber, the present's tail (errno and two registers), the mixer's (the
;; FPU's state and vectors): machine -> tail -> mixer -> machine, and the mixer's own period once more; the TLS variable PAD-STATE the
;; machine's own (pinned: the TLS pointer never switches)
(let ((fibers '((machine :gpr 6 :vec 8 :mxcsr t :errno t :canary t :tls-own (pad-state))
                (present-tail :gpr 2 :errno t)
                (mixer :gpr 4 :vec 8 :mxcsr t)))
      (switches '((machine present-tail 1) (present-tail mixer 1) (mixer machine 1) (machine mixer 1) (mixer machine 1))))
  (host-write-string "== fiber switches: form, ns a frame, bytes (the best first)") (host-newline)
  (dolist (cpu '(x86-64 arm64 s390x arm32 ppc32))
    (host-write-string (format nil "~A:" (string-downcase (symbol-name cpu))))
    (dolist (p (hostisa-pads cpu fibers switches))
      (host-write-string (format nil " ~A ~D ns ~D B;" (string-downcase (symbol-name (first p)))
                                 (hostisa-switch-ns cpu (second p)) (third p))))
    (host-newline))
  (host-write-string (format nil "a present-tail switch on x86-64: ~D ns, a helper's hand-off ~D ns"
                             (hostisa-switch-ns 'x86-64 (first (hostisa-switch 'x86-64 (hostisa-union (cdr (first fibers)) (cdr (second fibers))))))
                             (hostcmd-cpu 'unix 'helper-handoff)))
  (host-newline))
