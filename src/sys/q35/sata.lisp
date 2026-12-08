;;;; sata.lisp - the glue of ICH9's AHCI controller (src/dev/ahci) at 00:1F.2: its ports' media from the options.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The attach interface of README.md: a PCI function with one memory BAR
;;;; (ABAR, 4 KiB), INTA# and MSI. Its DMA is RAM's flat space at the
;;;; physical address (flat 0, every address bit, below the RAM's top). As
;;;; QEMU's q35 places them ([QEMU-PC] -cdrom is drive index 2, -hda index
;;;; 0): the CD-ROM (--cdrom, or IMAGE as main.lisp passes it) an ATAPI
;;;; drive on port 2. A hard disk
;;;; (--hda) is not attached yet: its writes need an overlay in the wide space.
;;;; The media are opened once, at the first reset; a reset keeps them.

(in-package :sys.q35)

(declaim (type dev.ahci:ahci *sata*) (type u32 *sata-opened*))
(defparameter *sata* (dev.ahci:make-ahci))
(defparameter *sata-opened* 0)

(define-q35-pci sata :dev 31 :fn 2 :mmio t)

(defconstant +no-arg+ #xFFFFFFFF)          ; src/run's ARG-NONE: the option not given

(defun sata-open ()
  "the CD-ROM's image on port 2, as --cdrom names it (main.lisp sets *OPT-CDROM* from IMAGE too)"
  (let ((arg *opt-cdrom*))
    (declare (type u32 arg))
    (unless (= arg +no-arg+)
      (let* ((p (stage-alloc 4096)) (n (host-arg arg p 4096)))
        (declare (type u32 p) (type (signed-byte 32) n))
        (if (or (<= n 0) (= (dev.ahci:ahci-set-drive *sata* 2 p (wrap 32 n)) 0))
            (say 0 "q35: the CD-ROM's image cannot be opened: the drive has no disc")
            (say 1 "q35: the CD-ROM on AHCI port 2")))))
  (unless (= *opt-hda* +no-arg+)
    (say 0 "q35: --hda is not attached yet (a disk's writes need an overlay): ignored"))
  nil)

(defun sata-reset ()
  (when (= *sata-opened* 0)
    (setq *sata-opened* 1)
    (sata-open))
  (dev.ahci:ahci-set-memory *sata* 0 #xFFFFFFFF (q35-ram-top))
  (dev.ahci:ahci-set-source *sata* #xFA)
  (dev.ahci:ahci-reset *sata*)
  nil)

(defun sata-cfg-read (off) (declare (type u32 off)) (dev.ahci:ahci-cfg-read *sata* off))
(defun sata-cfg-write (off v mask) (declare (type u32 off v mask)) (dev.ahci:ahci-cfg-write *sata* off v mask))
(defun sata-line () (dev.ahci:ahci-line *sata*))

(defun sata-mmio-p (pa)
  (declare (type u64 pa))
  (let ((b (dev.ahci:ahci-abar *sata*)))
    (declare (type u64 b))
    (and (/= b 0) (>= pa b) (< pa (+ b #x1000)))))

(defun sata-mmio-read (pa size)
  (declare (type u64 pa) (type u32 size))
  (let ((off (wrap 32 (- pa (dev.ahci:ahci-abar *sata*)))))
    (declare (type u32 off))
    (dev-lane-value (dev.ahci:ahci-read *sata* (logand off #xFFC)) off size)))

(defun sata-mmio-write (pa size v)
  (declare (type u64 pa) (type u32 size v))
  (let ((off (wrap 32 (- pa (dev.ahci:ahci-abar *sata*)))))
    (declare (type u32 off))
    (dev.ahci:ahci-write *sata* (logand off #xFFC) (wrap 32 (ash v (dev-lane-shift off))) (dev-lane-mask off size)))
  nil)
