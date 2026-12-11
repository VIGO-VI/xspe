;;;; devref.lisp - evaluated only: core's reference kernel (src/core/kmd.lisp) is the AGX guest, so the raw host's steps (drm.lisp) run on it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Loaded by tests after the guest (dev.lisp) and the host (drm.lisp), never in a build: it defines core's
;;;; DEV-REF-OPEN, DEV-REF-IOCTL and DEV-REF-MAP again. The node /dev/dri/renderD128 is the guest's (fd 3, its
;;;; driver asahi); every other open is ENOENT. The driver's requests (#x40 to #x9F, drm.h's DRM_COMMAND_BASE to
;;;; DRM_COMMAND_END) go to
;;;; AGX-DEV-IOCTL on the argument block; the node's own (the version, a buffer's close, syncobjs) are answered
;;;; here as drm-shim answers them: a submit is done when it returns, so every syncobj is signalled. A map of a
;;;; buffer's offset is that buffer's own bytes. What the host asks that is neither is an error, by name.

(in-package :isa.agx)

(defvar *agx-ref-syncobjs* 0)

(defun agx-ref-put-bytes (addr text)
  "TEXT and a 0 at the program's ADDR, by words"
  (let ((n (1+ (length text))))
    (dotimes (w (ceiling n 4))
      (let ((v 0))
        (dotimes (k 4)
          (let ((i (+ (* 4 w) k)))
            (when (< i (length text)) (setq v (logior v (ash (char-code (char text i)) (* 8 k)))))))
        (host-agx-user-write32 (+ addr (* 4 w)) v)))))

(defun dev-ref-open (path n)
  (if (and (string= path "/dev/dri/renderD") (= n 128))
      3
      (progn (setq *dev-errno* 2) -2)))

(defun dev-ref-ioctl (fd request)
  (unless (= fd 3) (error "the AGX reference kernel: ioctl on fd ~D" fd))
  (let ((nr (ldb (byte 8 0) request)) (arg +dev-arg-base+))
    (cond ((and (>= nr #x40) (< nr #xA0)) (agx-dev-ioctl nr arg))  ; DRM_COMMAND_BASE to DRM_COMMAND_END
          ((= request (agx-ioctl-number "DRM_IOCTL_VERSION"))
           (agx-ref-put-bytes (dev-ref-get (kmd-off "drm_version" "name") 8) "asahi")
           (dev-ref-set (kmd-off "drm_version" "name_len") 8 5)
           0)
          ((= request (agx-ioctl-number "DRM_IOCTL_GEM_CLOSE")) 0)
          ((= request (agx-ioctl-number "DRM_IOCTL_SYNCOBJ_CREATE"))
           (dev-ref-set (kmd-off "drm_syncobj_create" "handle") 4 (incf *agx-ref-syncobjs*))
           0)
          ((= request (agx-ioctl-number "DRM_IOCTL_SYNCOBJ_DESTROY")) 0)
          ((= request (agx-ioctl-number "DRM_IOCTL_SYNCOBJ_WAIT")) 0)
          (t (error "the AGX reference kernel has no request ~8,'0X" request)))))

(defun dev-ref-map (fd offset size)
  (declare (ignore fd))
  (let ((b (cdr (assoc (ash offset -32) *agx-bos*))))
    (unless (and b (= (ldb (byte 32 0) offset) 0) (<= size (length b)))
      (error "the AGX reference kernel: no buffer at mmap offset #x~X of ~D bytes" offset size))
    b))
