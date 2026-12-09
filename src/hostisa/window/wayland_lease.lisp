;;;; wayland_lease.lisp - the wayland_lease window back end (XSPE_WINDOW_HOST=wayland_lease): wayland_raw, and a connector leased from the compositor.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/window.md. window/winlease.c: wayland_raw's connection and ways (wayland_raw.lisp, which this table
;;;; extends: its commands, sources and choices), and one choice of its own, where the picture is shown:
;;;;   lease     a connector that the compositor offers for lease (wp_drm_lease_device_v1 [DRMLEASE]), full screen
;;;;             by atomic KMS on the lease's fd (winkms.c, kmsat.c)
;;;;   toplevel  wayland_raw's window: the floor, for a compositor that leases nothing (it degrades the request)
;;;; The fact :wl-drm-lease is a lease device that offers a connector (tools/wlprobe). A build that baked `lease'
;;;; refuses a run whose lease fails; a dynamic build takes the toplevel then, said once.

(in-package :isel)

(defhostisa wayland-lease
  :extends wayland-raw
  :row ("XSPE_WINDOW_HOST" "wayland_lease")
  :choices ((display (lease :needs (:wl-drm-lease))
                     (toplevel :degrades 1))))
