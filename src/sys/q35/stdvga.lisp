;;;; stdvga.lisp - the glue of the std VGA (src/dev/vga) at 00:01.0: its memory, option ROM, ports and picture.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The attach interface of README.md: a PCI function as QEMU's q35 has
;;;; it with -vga std (1234h:1111h at 00:01.0), its BARs (the frame
;;;; buffer, the MMIO registers) and expansion ROM, the legacy window
;;;; A0000h-BFFFFh and the ports 1CEh-1D0h (VBE) and 3B0h-3DFh. Its 16 MiB
;;;; of memory are staging space, taken at the first reset; the option ROM
;;;; is QEMU's vgabios-stdvga.bin read at run time from the path below
;;;; (never in git); without it the BIOS finds no video ROM.
;;;;
;;;; The picture: Q35-SHOW (a DEFINE-PICTURE-SHOW over VGA-SIZE and
;;;; VGA-PIXEL) and Q35-PICTURE-SIZE, for main.lisp's frame and --shot.

(in-package :sys.q35)

(defmacro vgabios-path-put (ea)
  "the VGA BIOS's path (QEMU's FreeBSD package installs it there) as bytes at flat EA -> its length"
  (let ((path "/usr/local/share/qemu/vgabios-stdvga.bin"))
    `(progn ,@(loop for c across path for i from 0 collect `(mem-write 8 (+ ,ea ,i) ,(char-code c)))
            ,(length path))))

(declaim (type dev.vga:vga *vga*) (type u32 *vga-ready*))
(defparameter *vga* (dev.vga:make-vga))
(defparameter *vga-ready* 0)

(define-q35-pci stdvga :dev 1 :fn 0 :mmio t :rom t :vga t)
(define-q35-ports stdvga (#x1CE #x1D0) (#x3B0 #x3DF))

(defun stdvga-load-rom ()
  "vgabios-stdvga.bin into the staging space, as the device's option ROM"
  (let* ((p (stage-alloc 256)) (n (vgabios-path-put p)))
    (declare (type u32 p n))
    (let ((h (host-file-open p n)))
      (declare (type (signed-byte 32) h))
      (if (< h 0)
          (say 0 "q35: the VGA BIOS /usr/local/share/qemu/vgabios-stdvga.bin cannot be opened: no video ROM")
          (let ((size (host-file-size h)))
            (declare (type (signed-byte 64) size))
            (if (or (<= size 0) (> size dev.vga:+vga-rom-bytes+))
                (say 0 "q35: the VGA BIOS is " (dec size) " bytes: at most 64 KiB is taken")
                (let ((ea (stage-alloc (wrap 32 size))))
                  (declare (type u32 ea))
                  (host-file-read h 0 ea (wrap 32 size))
                  (dev.vga:vga-set-rom *vga* ea (wrap 32 size))
                  (say 1 "q35: the VGA BIOS, " (dec size) " bytes")))
            (host-file-close h)))))
  nil)

(defun stdvga-reset ()
  (when (= *vga-ready* 0)
    (setq *vga-ready* 1)
    (dev.vga:vga-set-vram *vga* (stage-alloc dev.vga:+vga-vram-bytes+) dev.vga:+vga-vram-bytes+)
    (stdvga-load-rom))
  (dev.vga:vga-reset *vga*)
  nil)

(defun stdvga-cfg-read (off) (declare (type u32 off)) (dev.vga:vga-cfg-read *vga* off))
(defun stdvga-cfg-write (off v mask) (declare (type u32 off v mask)) (dev.vga:vga-cfg-write *vga* off v mask))
(defun stdvga-line () 0)

(defun stdvga-mmio-p (pa)
  (declare (type u64 pa))
  (or (dev.vga:vga-lfb-p *vga* pa) (dev.vga:vga-mmio-p *vga* pa)))

(defun stdvga-mmio-read (pa size)
  (declare (type u64 pa) (type u32 size))
  (if (dev.vga:vga-lfb-p *vga* pa)
      (dev.vga:vga-lfb-read *vga* (wrap 32 (- pa (dev.vga:vga-bar0 *vga*))) size)
      (dev.vga:vga-mmio-read *vga* (wrap 32 (- pa (dev.vga:vga-bar2 *vga*))) size)))

(defun stdvga-mmio-write (pa size v)
  (declare (type u64 pa) (type u32 size v))
  (if (dev.vga:vga-lfb-p *vga* pa)
      (dev.vga:vga-lfb-write *vga* (wrap 32 (- pa (dev.vga:vga-bar0 *vga*))) size v)
      (dev.vga:vga-mmio-write *vga* (wrap 32 (- pa (dev.vga:vga-bar2 *vga*))) size v))
  nil)

(defun stdvga-rom-read (off) (declare (type u32 off)) (dev.vga:vga-rom-read *vga* off))
(defun stdvga-rom-size () dev.vga:+vga-rom-bytes+)

(defun stdvga-vga-read (off size)
  "SIZE bytes of the window at A0000h + OFF, the lowest first"
  (declare (type u32 off size))
  (let ((v 0))
    (declare (type u32 v))
    (dotimes (i size) (setq v (logior v (ash (dev.vga:vga-mem-read *vga* (+ off i)) (* 8 i)))))
    v))

(defun stdvga-vga-write (off size v)
  (declare (type u32 off size v))
  (dotimes (i size) (dev.vga:vga-mem-write *vga* (+ off i) (ldb (byte 8 (* 8 i)) v)))
  nil)

(defun stdvga-port-read (port size)
  (declare (type u32 port size))
  (dev.vga:vga-port-read *vga* port size))

(defun stdvga-port-write (port size v)
  (declare (type u32 port size v))
  (dev.vga:vga-port-write *vga* port size v))

;;; the picture
(defun q35-picture-size ()
  "the picture's size, width + 65536 x height (0 while the VGA has shown nothing)"
  (dev.vga:vga-size *vga*))
(define-picture-hash q35-picture-hash (dev.vga:vga-size *vga*) (x y) (dev.vga:vga-pixel *vga* x y))

;; the picture through the presenter: show.lisp defines it again where the presenter is loaded
(declaim (notinline q35-show))
(defun q35-show () nil)
