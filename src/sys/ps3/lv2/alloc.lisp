;;;; alloc.lisp - guest memory arenas for LV2 and the HLE libraries.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The arenas (src/lib/arena.lisp: a range of guest addresses cut into
;;;; granules, allocated first fit at a requested alignment) of the PS3. The
;;;; platform maps all of guest memory, so nothing is mapped here.
;;;;
;;;;   *user-arena*   sys_memory_allocate: 0x30000000, 213 MiB in 64 KiB
;;;;                  granules (the user memory a game sees)
;;;;   *sys-arena*    HLE-internal objects (TLS, GCM context, ...):
;;;;                  0x2E000000, 16 MiB in 4 KiB granules
;;;;   *stack-arena*  PPU thread stacks: 0xD0000000, 16 MiB in 4 KiB granules
;;;;   *prx-arena*    the segments of PRX modules (prx.lisp): the main region
;;;;                  above the executable, up to 0x10000000, in 64 KiB
;;;;                  granules; empty until the loader places it
;;;; The addresses inside the user and stack regions follow LV2's layout; the
;;;; HLE system region and the PRX arena are this implementation's choice.

(in-package :sys.ps3.lv2)

(declaim (type arena *user-arena* *sys-arena* *stack-arena* *prx-arena*))
(defparameter *user-arena* (make-arena :base #x30000000 :shift 16 :count (ash #x0D500000 -16)))
(defparameter *sys-arena* (make-arena :base #x2E000000 :shift 12 :count 4096))
(defparameter *stack-arena* (make-arena :base #xD0000000 :shift 12 :count 4096))
(defparameter *prx-arena* (make-arena :base 0 :shift 16 :count 0))

;; HLE-internal allocation, zero-filled; 0 when out of room
(defun hle-alloc (size align)
  (declare (type (unsigned-byte 32) size align))
  (let ((a (arena-alloc *sys-arena* size align)))
    (when (/= a 0) (guest-fill a size 0))
    a))
