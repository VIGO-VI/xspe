;;;; drm.lisp - the raw AGX host: the Asahi kernel driver reached through core's open, ioctl and mmap, with no Mesa and no Vulkan.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The steps a build whose GPU is an Apple GPU (XSPE_GPU=agx) takes to run compute work: open the driver's
;;;; render node, check the GPU against the build's model, make a VM, a queue and a syncobj, allocate buffers
;;;; and bind them in the VM, submit a compute command and wait for it. They use core's device primitives
;;;; (HOST-DEV-*, src/core/kmd.lisp; tools/ctil/resolute/unix) and kmd.lisp's structs and numbers, as
;;;; src/isa/i915/drm.lisp does for Intel's driver.
;;;;
;;;;   (agx-host-open d)        the first render node (renderD128 to renderD191) whose driver is asahi, its
;;;;                            group 0 parameters checked against the model (generation, variant): 1, or 0
;;;;   (agx-host-setup d)       a VM (its kernel range the top :vm-kernel-min-size bytes of the model's VM), a
;;;;                            queue whose usc_exec_base is +AGX-HOST-USC+, a syncobj: 1, or 0
;;;;   (agx-host-alloc d size)  a buffer (GEM_CREATE), mapped (GEM_MMAP_OFFSET, mmap), bound read-write at
;;;;                            +AGX-HOST-USC+ + (i + 1) * 16 MiB (so its code is reachable from the USC base):
;;;;                            its number from 0, or -1
;;;;   (agx-host-gpu d i)       buffer I's GPU address
;;;;   (agx-host-write32 d i off v) (agx-host-read32 d i off)   its bytes through the map
;;;;   (agx-host-dispatch d stream)  one compute command (DRM_ASAHI_CMD_COMPUTE) whose control stream is at GPU
;;;;                            address STREAM, its out sync the syncobj, then SYNCOBJ_WAIT one second: 1, or 0
;;;;   (agx-host-close d)
;;;; The control stream and the USC words are the caller's (cdm.lisp says what the GPU reads), packed with
;;;; defcmd.lisp's AGX-CMD-PACK; the code is AGX-WORD's (defagx.lisp).
;;;; Evaluated, core's reference kernel is the AGX guest (devref.lisp). UNVERIFIED: no run on Apple hardware.

(in-package :isa.agx)

(defconstant +agx-host-usc+ #x100000000 "the queue's usc_exec_base: 4 GiB, inside every model's VM")
(defconstant +agx-host-slot+ #x1000000 "a buffer's slot: 16 MiB")
(defconstant +agx-host-bos+ 8)

(defmacro agx-ioctl-nr-ct (name) (agx-ioctl-number name))

;; a struct at BASE (its byte offset in the argument block)
(defmacro agx-put (base struct field value)
  (destructuring-bind (off bytes) (kmd-field struct field)
    (ecase bytes
      (2 `(let ((at (logand (+ ,base ,off) #xFFFFFFFC)) (sh (* 8 (logand (+ ,base ,off) 2))))
            (host-dev-arg-set32 at (logior (logand (host-dev-arg-get32 at) (logand #xFFFFFFFF (lognot (ash #xFFFF sh))))
                                           (ash (logand ,value #xFFFF) sh)))))
      (4 `(host-dev-arg-set32 (+ ,base ,off) ,value))
      (8 `(host-dev-arg-set64 (+ ,base ,off) ,value)))))

(defmacro agx-get (base struct field)
  (destructuring-bind (off bytes) (kmd-field struct field)
    (ecase bytes
      (4 `(host-dev-arg-get32 (+ ,base ,off)))
      (8 `(host-dev-arg-get64 (+ ,base ,off))))))

(defstruct (agx-drm (:conc-name agx-drm-))
  (fd -1 :type (signed-byte 32))
  (vm 0 :type (unsigned-byte 32))
  (queue 0 :type (unsigned-byte 32))
  (sync 0 :type (unsigned-byte 32))
  (nbos 0 :type (unsigned-byte 8))
  (handle (make-array 8 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (8)))
  (bytes (make-array 8 :element-type '(unsigned-byte 64) :initial-element 0) :type (simple-array (unsigned-byte 64) (8)))
  (map (make-array 8 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (8))))

(defun agx-host-say (what e)
  "\"agx: WHAT: <strerror> (errno E)\""
  (declare (type (signed-byte 32) e))
  (host-write-string "agx: ")
  (host-write-string what)
  (when (/= e 0)
    (host-write-string ": ")
    (host-dev-say-errno e)
    (host-write-string " (errno ")
    (host-write-dec e)
    (host-write-string ")"))
  (host-newline))

(defun agx-host-asahi-p (fd)
  "1 when FD's driver (DRM_IOCTL_VERSION, the name read into the block at 256) is asahi"
  (declare (type (signed-byte 32) fd))
  (host-dev-arg-clear)
  (agx-put 0 "drm_version" "name_len" 64)
  (agx-put 0 "drm_version" "name" (host-dev-arg-addr 256))
  (if (and (= (host-dev-ioctl fd (agx-ioctl-nr-ct "DRM_IOCTL_VERSION")) 0) (= (host-dev-arg-is 256 "asahi") 1)) 1 0))

(defun agx-host-open (d)
  "the first render node of the asahi driver, the model's GPU: 1, or 0 and why"
  (declare (type agx-drm d))
  (let ((found 0))
    (dotimes (i 64)
      (when (= found 0)
        (let ((fd (host-dev-open "/dev/dri/renderD" (+ 128 i))))
          (when (>= fd 0)
            (if (= (agx-host-asahi-p fd) 1) (setf (agx-drm-fd d) fd found 1) (host-dev-close fd))))))
    (if (= found 0)
        (progn (agx-host-say "no render node of the asahi driver among /dev/dri/renderD128 to renderD191" 0) 0)
        (progn
          ;; the parameters at 512 of the block
          (host-dev-arg-clear)
          (agx-put 0 "drm_asahi_get_params" "param_group" 0)
          (agx-put 0 "drm_asahi_get_params" "pointer" (host-dev-arg-addr 512))
          (agx-put 0 "drm_asahi_get_params" "size" (kmd-sizeof "drm_asahi_params_global"))
          (let ((rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_ASAHI_GET_PARAMS"))))
            (cond ((/= rc 0) (agx-host-say "DRM_IOCTL_ASAHI_GET_PARAMS" (- rc)) 0)
                  ((or (/= (agx-get 512 "drm_asahi_params_global" "gpu_generation") (agx-model-param :generation))
                       (/= (agx-get 512 "drm_asahi_params_global" "gpu_variant") (agx-model-param :variant)))
                   (agx-host-say "the GPU is not the build's model (its generation or variant differs)" 0)
                   0)
                  (t 1)))))))

(defun agx-host-setup (d)
  "a VM, a queue, a syncobj: 1, or 0 and why"
  (declare (type agx-drm d))
  (let ((rc 0) (end (agx-model-param :vm-end)))
    (declare (type (signed-byte 32) rc))
    (host-dev-arg-clear)
    (agx-put 0 "drm_asahi_vm_create" "kernel_start" (- end (agx-model-param :vm-kernel-min-size)))
    (agx-put 0 "drm_asahi_vm_create" "kernel_end" end)
    (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_ASAHI_VM_CREATE")))
    (setf (agx-drm-vm d) (agx-get 0 "drm_asahi_vm_create" "vm_id"))
    (when (= rc 0)
      (host-dev-arg-clear)
      (agx-put 0 "drm_asahi_queue_create" "vm_id" (agx-drm-vm d))
      (agx-put 0 "drm_asahi_queue_create" "priority" (agx-kconst "DRM_ASAHI_PRIORITY_MEDIUM"))
      (agx-put 0 "drm_asahi_queue_create" "usc_exec_base" +agx-host-usc+)
      (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_ASAHI_QUEUE_CREATE")))
      (setf (agx-drm-queue d) (agx-get 0 "drm_asahi_queue_create" "queue_id")))
    (when (= rc 0)
      (host-dev-arg-clear)
      (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_SYNCOBJ_CREATE")))
      (setf (agx-drm-sync d) (agx-get 0 "drm_syncobj_create" "handle")))
    (if (= rc 0) 1 (progn (agx-host-say "a VM, a queue or a syncobj" (- rc)) 0))))

(defun agx-host-gpu (d i)
  (declare (type agx-drm d) (type (unsigned-byte 32) i) (ignore d))
  (+ +agx-host-usc+ (* (1+ i) +agx-host-slot+)))

(defun agx-host-alloc (d size)
  "a buffer of SIZE bytes (a multiple of 16 KiB, the GPU's page), mapped and bound: its number, or -1 and why"
  (declare (type agx-drm d) (type (unsigned-byte 64) size))
  (let ((i (agx-drm-nbos d)) (rc 0) (offset 0) (h 0))
    (declare (type (signed-byte 32) rc) (type (unsigned-byte 64) offset) (type (unsigned-byte 32) h))
    (cond ((>= i +agx-host-bos+) (agx-host-say "more than 8 buffers" 0) -1)
          ((or (> size +agx-host-slot+) (/= (logand size #x3FFF) 0)) (agx-host-say "a buffer over 16 MiB or not of 16 KiB pages" 0) -1)
          (t
           (host-dev-arg-clear)
           (agx-put 0 "drm_asahi_gem_create" "size" size)
           (agx-put 0 "drm_asahi_gem_create" "flags" (agx-kconst "DRM_ASAHI_GEM_WRITEBACK"))
           (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_ASAHI_GEM_CREATE")))
           (setq h (agx-get 0 "drm_asahi_gem_create" "handle"))
           (when (= rc 0)
             (host-dev-arg-clear)
             (agx-put 0 "drm_asahi_gem_mmap_offset" "handle" h)
             (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_ASAHI_GEM_MMAP_OFFSET")))
             (setq offset (agx-get 0 "drm_asahi_gem_mmap_offset" "offset")))
           (when (= rc 0)
             ;; one bind op at 256 of the block
             (host-dev-arg-clear)
             (agx-put 256 "drm_asahi_gem_bind_op" "flags" (logior (agx-kconst "DRM_ASAHI_BIND_READ")
                                                                    (agx-kconst "DRM_ASAHI_BIND_WRITE")))
             (agx-put 256 "drm_asahi_gem_bind_op" "handle" h)
             (agx-put 256 "drm_asahi_gem_bind_op" "range" size)
             (agx-put 256 "drm_asahi_gem_bind_op" "addr" (agx-host-gpu d i))
             (agx-put 0 "drm_asahi_vm_bind" "vm_id" (agx-drm-vm d))
             (agx-put 0 "drm_asahi_vm_bind" "num_binds" 1)
             (agx-put 0 "drm_asahi_vm_bind" "stride" (kmd-sizeof "drm_asahi_gem_bind_op"))
             (agx-put 0 "drm_asahi_vm_bind" "userptr" (host-dev-arg-addr 256))
             (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_ASAHI_VM_BIND"))))
           (if (/= rc 0)
               (progn (agx-host-say "a buffer" (- rc)) -1)
               (let ((m (host-dev-map (agx-drm-fd d) offset size)))
                 (if (= m 0)
                     (progn (agx-host-say "its mapping" (host-dev-errno)) -1)
                     (progn (setf (aref (agx-drm-handle d) i) h (aref (agx-drm-bytes d) i) size
                                  (aref (agx-drm-map d) i) m (agx-drm-nbos d) (1+ i))
                            i))))))))

(defun agx-host-write32 (d i off v)
  (declare (type agx-drm d) (type (unsigned-byte 32) i v) (type (unsigned-byte 64) off))
  (host-dev-map-write32 (aref (agx-drm-map d) i) off v))

(defun agx-host-read32 (d i off)
  (declare (type agx-drm d) (type (unsigned-byte 32) i) (type (unsigned-byte 64) off))
  (host-dev-map-read32 (aref (agx-drm-map d) i) off))

(defun agx-host-dispatch (d stream)
  "one compute command of the control stream at STREAM, waited for (one second): 1, or 0 and why"
  (declare (type agx-drm d) (type (unsigned-byte 64) stream))
  (let ((rc 0) (cmd 512) (syncs 1024) (len (kmd-sizeof "drm_asahi_cmd_compute")))
    (declare (type (signed-byte 32) rc))
    (host-dev-arg-clear)
    ;; the command buffer at 512: its header, then the compute command
    (agx-put cmd "drm_asahi_cmd_header" "cmd_type" (agx-kconst "DRM_ASAHI_CMD_COMPUTE"))
    (agx-put cmd "drm_asahi_cmd_header" "size" len)
    (agx-put cmd "drm_asahi_cmd_header" "vdm_barrier" (agx-kconst "DRM_ASAHI_BARRIER_NONE"))
    (agx-put cmd "drm_asahi_cmd_header" "cdm_barrier" 0)
    (agx-put (+ cmd (kmd-sizeof "drm_asahi_cmd_header")) "drm_asahi_cmd_compute" "cdm_ctrl_stream_base" stream)
    ;; the out sync at 1024
    (agx-put syncs "drm_asahi_sync" "sync_type" (agx-kconst "DRM_ASAHI_SYNC_SYNCOBJ"))
    (agx-put syncs "drm_asahi_sync" "handle" (agx-drm-sync d))
    (agx-put 0 "drm_asahi_submit" "syncs" (host-dev-arg-addr syncs))
    (agx-put 0 "drm_asahi_submit" "cmdbuf" (host-dev-arg-addr cmd))
    (agx-put 0 "drm_asahi_submit" "queue_id" (agx-drm-queue d))
    (agx-put 0 "drm_asahi_submit" "out_sync_count" 1)
    (agx-put 0 "drm_asahi_submit" "cmdbuf_size" (+ (kmd-sizeof "drm_asahi_cmd_header") len))
    (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_ASAHI_SUBMIT")))
    (when (= rc 0)
      (host-dev-arg-clear)
      (host-dev-arg-set32 256 (agx-drm-sync d))
      (agx-put 0 "drm_syncobj_wait" "handles" (host-dev-arg-addr 256))
      (agx-put 0 "drm_syncobj_wait" "timeout_nsec" (+ (host-dev-now-ns) 1000000000))
      (agx-put 0 "drm_syncobj_wait" "count_handles" 1)
      (setq rc (host-dev-ioctl (agx-drm-fd d) (agx-ioctl-nr-ct "DRM_IOCTL_SYNCOBJ_WAIT"))))
    (if (= rc 0) 1 (progn (agx-host-say "the compute command" (- rc)) 0))))

(defun agx-host-close (d)
  (declare (type agx-drm d))
  (when (>= (agx-drm-fd d) 0)
    (dotimes (i (agx-drm-nbos d)) (host-dev-unmap (aref (agx-drm-map d) i)))
    (host-dev-close (agx-drm-fd d))
    (setf (agx-drm-fd d) -1 (agx-drm-nbos d) 0)))
