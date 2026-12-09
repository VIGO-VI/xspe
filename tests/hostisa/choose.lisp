;;;; choose.lisp - a back end's choices (src/isel/hostisa.lisp, HOSTISA-CHOOSE) on wayland_raw's table, for four builds' facts, and on wayland_lease's.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The facts are what tools/wlprobe prints. A compositor with every protocol and a kernel with udmabuf: each
;;;; choice's first way. No fact (a compositor with the core protocol only): each floor (wl_shm, a GPU dma-buf
;;;; with a fence refused, mailbox). A compositor with linux-dmabuf and fifo but no udmabuf in the kernel: wl_shm
;;;; pictures, the latch by the dma-buf's implicit sync, FIFO by the barriers. Dynamic: every way, cheapest first.
;;;; Then wayland_lease (:extends wayland-raw): its own choice only, the lease where a connector is offered, else the
;;;; toplevel; its other props are the parent's, its :row its own. Then a way that polls (:polls 1) declared before one that wakes: the waking one where its fact holds. Last, a
;;;; choice with no floor is refused: the error ends the run.

(in-package :isel)

(dolist (facts '((:udmabuf :dmabuf-import-sync-file :wl-dmabuf :wl-dmabuf-xr24-linear :wl-dmabuf-display-linear
                  :wl-syncobj :wl-fifo :wl-tearing :wl-commit-timing :drm-syncobj-eventfd)
                 nil
                 (:dmabuf-import-sync-file :wl-dmabuf :wl-dmabuf-xr24-linear :wl-fifo)
                 ;; udmabuf and XR24, not the machine's display format: pictures by dma-buf, display memory copied
                 (:udmabuf :wl-dmabuf :wl-dmabuf-xr24-linear)
                 :dynamic))
  (hostisa-emit-choices 'wayland-raw facts))

(dolist (facts '((:wl-drm-lease) nil :dynamic))
  (hostisa-emit-choices 'wayland-lease facts))
(host-write-string (format nil "/* wayland-lease: shows-picture ~A, sources ~(~A~), row ~A, extends ~(~A~) */"
                           (hostisa-prop 'wayland-lease :shows-picture)
                           (mapcar #'car (hostisa-prop 'wayland-lease :sources))
                           (hostisa-prop 'wayland-lease :row) (hostisa-prop 'wayland-lease :extends)))
(host-newline)

;; :polls is a price: a way that polls, declared first, loses to one that wakes when its fact holds, and is the floor
;; when it does not
(defhostisa polls-order :choices ((wake (poll :polls 1) (event :needs (:ev)))))
(hostisa-emit-choices 'polls-order '(:ev))
(hostisa-emit-choices 'polls-order nil)

;; the last: a choice with no floor is refused (the run ends with the error)
(defhostisa no-floor :choices ((picture (dmabuf :needs (:udmabuf)))))
(hostisa-choose 'no-floor nil)
