;;;; wayland_raw.lisp - the wayland_raw window back end (XSPE_WINDOW_HOST=wayland_raw) as a command ISA: wl_shm pictures, commits, presentation feedback.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. window/winwlraw.c on the wire protocol of wlraw.c. Every request is an issue (sent with the
;;;; next wl_flush, no reply waited for): a picture is wl_surface.attach, damage_buffer, a
;;;; wp_presentation.feedback and wl_surface.commit [WAYLAND] [PRESTIME]. The compositor shows the commit at a
;;;; vblank of its choice: Wayland has no target MSC here (no commit-timing protocol bound), and a commit replaces
;;;; the one not yet shown (mailbox). The feedback's presented event is the vblank's stamp (CLOCK_MONOTONIC, from
;;;; wp_presentation.clock_id) and its sequence; wl_buffer.release gives the picture back. Events come on the
;;;; connection's fd. Declared, not measured: the compositor's latch (the time before the vblank at which a commit
;;;; must be in for that vblank) is its own repaint scheduling; 1 ms here, unverified, as android's.

(in-package :isel)

(defhostisa wayland-raw
  :row ("XSPE_WINDOW_HOST" "wayland_raw")
  :clock :monotonic
  :resources ((conn :queue) (surface :surface) (pic :slots 3))
  :sources ((presented :kind :periodic :fd t :latch-real 1000000 :latch-real-verified nil))
  :shows-picture t
  :scanout (:source presented :complete wait-presented :poll read-events :issue (attach-damage commit)))

(defhostcmd wayland-raw attach-damage
  :kind :issue :operands ((pic :slot)) :reads (pic) :writes (conn surface))
(defhostcmd wayland-raw commit
  :kind :issue :writes (conn surface) :gives presented :holds (pic :until released))
(defhostcmd wayland-raw wait-presented :kind :wait :takes presented :on :vblank :fd t)
(defhostcmd wayland-raw read-events :kind :poll :takes presented :fd t)
