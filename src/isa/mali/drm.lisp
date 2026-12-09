;;;; drm.lisp - the second loading path: panthor (CSF) and panfrost (JM), the upstream DRM drivers PanVK uses, reached through the mali resolute.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Mesa's PanVK does not open kbase: it opens a render node and asks its driver's name (DRM_IOCTL_VERSION),
;;;; "panthor" for a CSF GPU, "panfrost" for a job-manager one ([MESAPAN] lib/kmod/pan_kmod.c,
;;;; panthor_kmod.c, panfrost_kmod.c). Memory is GEM buffers by handle; the GPU address is the user's choice
;;;; (panthor: VM_BIND into a VM of its own) or the kernel's (panfrost: CREATE_BO answers it); the CPU maps
;;;; a buffer at the offset an ioctl gives. Work is an ioctl on both: panthor's GROUP_SUBMIT names a CS
;;;; stream in GPU memory (the kernel puts a call to it on the group's ring, no doorbell from user space);
;;;; panfrost's SUBMIT names a job chain and every buffer it reads. Completion is a DRM syncobj, waited
;;;; for with SYNCOBJ_WAIT (an absolute CLOCK_MONOTONIC timeout).
;;;;
;;;; The steps (1, or 0 with what failed and why written):
;;;;   (pd-open d)            the first render node (renderD128 to renderD191) whose driver is panthor or
;;;;                          panfrost; the one the model's frontend takes (CSF: panthor, JM: panfrost)
;;;;   (pd-check d)           the GPU against the model: panthor DEV_QUERY GPU_INFO's gpu_id (arch major
;;;;                          bits 28..31, product major 16..19), panfrost GET_PARAM GPU_PROD_ID (arch major
;;;;                          12..15, product major 0..3)
;;;;   (pd-context d)         panthor: a VM (4 GiB of user addresses), a group of one queue on all shader
;;;;                          cores, and a syncobj; panfrost: a syncobj
;;;;   (pd-alloc d bytes)     a buffer mapped for the CPU, at a GPU address (panthor: bound at slot i + 1 of
;;;;                          16 MiB each): its number from 0, or -1
;;;;   (pd-submit d bo bytes reqs)  panthor: BYTES of CS instructions at buffer BO's start as the queue's stream;
;;;;                          panfrost: the job chain at BO's start, REQS its requirements (PANFROST_JD_REQ_FS
;;;;                          for a fragment job); both signal the syncobj
;;;;   (pd-wait d ms)         SYNCOBJ_WAIT on it, MS at most
;;;;   (pd-close d)
;;;;
;;;; FreeBSD has neither driver: on this host the open finds no render node of theirs and says so
;;;; (lower_mali_drm). Evaluated, the reference kernel below answers (*KB-KERNEL* :panthor or :panfrost).

(in-package :isa.mali)

(defconstant +pd-panthor+ 1)
(defconstant +pd-panfrost+ 2)
(defconstant +pd-bos+ 8)
(defconstant +pd-slot+ #x1000000 "panthor: buffer i at (i + 1) * 16 MiB of the VM")
(defconstant +pd-aux+ 1024 "the block's second part: a query's data, an array of ops or submits")
(defconstant +pd-aux2+ 2048 "the third: a sync op, a queue")

(defstruct (pd (:conc-name pd-))
  (fd -1 :type (signed-byte 32))
  (driver 0 :type (unsigned-byte 8))                   ; +pd-panthor+, +pd-panfrost+
  (gpu 0 :type (unsigned-byte 32))                     ; panthor's gpu_id, panfrost's product id
  (cores 0 :type (unsigned-byte 64))                   ; panthor: shader_present
  (vm 0 :type (unsigned-byte 32))
  (group 0 :type (unsigned-byte 32))
  (sync 0 :type (unsigned-byte 32))
  (nbos 0 :type (unsigned-byte 8))
  (handle (make-array 8 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (8)))
  (va (make-array 8 :element-type '(unsigned-byte 64) :initial-element 0) :type (simple-array (unsigned-byte 64) (8)))
  (map (make-array 8 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (8))))

(defmacro pd-try (d name)
  `(let ((r (host-mali-ioctl (pd-fd ,d) (mali-drm-ioctl ,name))))
     (if (< r 0) (progn (kb-say ,name (- r)) 0) 1)))

(defun pd-driver-of (fd)
  "DRM_IOCTL_VERSION on FD: +PD-PANTHOR+, +PD-PANFROST+ or 0 (the name read into the block at 256)"
  (declare (type (signed-byte 32) fd))
  (host-dev-arg-clear)
  (kb-put 0 "drm_version" "name_len" 64)
  (kb-put 0 "drm_version" "name" (host-dev-arg-addr 256))
  (cond ((< (host-mali-ioctl fd (mali-drm-ioctl "DRM_IOCTL_VERSION")) 0) 0)
        ((= (host-dev-arg-is 256 "panthor") 1) +pd-panthor+)
        ((= (host-dev-arg-is 256 "panfrost") 1) +pd-panfrost+)
        (t 0)))

(defun pd-open (d)
  (declare (type pd d))
  (let ((found 0) (other 0))
    (dotimes (i 64)
      (when (= found 0)
        (let ((fd (host-mali-open "/dev/dri/renderD" (+ 128 i))))
          (when (>= fd 0)
            (let ((k (pd-driver-of fd)))
              (cond ((= k 0) (host-mali-close fd))
                    ((/= k (if (= +kb-model-frontend+ +kb-csf+) +pd-panthor+ +pd-panfrost+))
                     (setq other k) (host-mali-close fd))
                    (t (setf (pd-fd d) fd (pd-driver d) k found 1))))))))
    (when (= found 0)
      (kb-say-text (cond ((= other +pd-panthor+) "a render node of panthor, but the model's GPU has a job manager (panfrost)")
                         ((= other +pd-panfrost+) "a render node of panfrost, but the model's GPU has the command-stream frontend (panthor)")
                         (t "no render node of panthor or panfrost among /dev/dri/renderD128 to renderD191"))))
    found))

(defun pd-check (d)
  (declare (type pd d))
  (host-dev-arg-clear)
  (let ((arch 0) (major 0))
    (if (= (pd-driver d) +pd-panthor+)
        (progn
          (kb-put 0 "drm_panthor_dev_query" "type" (mali-drm-const "DRM_PANTHOR_DEV_QUERY_GPU_INFO"))
          (kb-put 0 "drm_panthor_dev_query" "size" (kmd-sizeof "drm_panthor_gpu_info"))
          (kb-put 0 "drm_panthor_dev_query" "pointer" (host-dev-arg-addr +pd-aux+))
          (when (= (pd-try d "DRM_IOCTL_PANTHOR_DEV_QUERY") 0) (return-from pd-check 0))
          (setf (pd-gpu d) (kb-get +pd-aux+ "drm_panthor_gpu_info" "gpu_id")
                (pd-cores d) (kb-get +pd-aux+ "drm_panthor_gpu_info" "shader_present"))
          (setq arch (ash (pd-gpu d) -28) major (logand (ash (pd-gpu d) -16) 15)))
        (progn
          (kb-put 0 "drm_panfrost_get_param" "param" (mali-drm-const "DRM_PANFROST_PARAM_GPU_PROD_ID"))
          (when (= (pd-try d "DRM_IOCTL_PANFROST_GET_PARAM") 0) (return-from pd-check 0))
          (setf (pd-gpu d) (logand (kb-get 0 "drm_panfrost_get_param" "value") #xFFFFFFFF))
          (setq arch (logand (ash (pd-gpu d) -12) 15) major (logand (pd-gpu d) 15))))
    (if (and (= arch +kb-model-arch+) (logbitp major +kb-model-product-majors+))
        1
        (progn (host-write-string "mali: the GPU (arch ") (host-write-dec arch) (host-write-string ", product major ")
               (host-write-dec major) (host-write-string ") is not the model's (arch ") (host-write-dec +kb-model-arch+)
               (host-write-string ")") (host-newline)
               0))))

(defun pd-context (d)
  (declare (type pd d))
  (when (= (pd-driver d) +pd-panthor+)
    (host-dev-arg-clear)
    (kb-put 0 "drm_panthor_vm_create" "user_va_range" #x100000000)
    (when (= (pd-try d "DRM_IOCTL_PANTHOR_VM_CREATE") 0) (return-from pd-context 0))
    (setf (pd-vm d) (kb-get 0 "drm_panthor_vm_create" "id"))
    ;; one queue: a 4 KiB ring the kernel fills with calls to the streams submitted
    (host-dev-arg-clear)
    (kb-put +pd-aux2+ "drm_panthor_queue_create" "ringbuf_size" 4096)
    (kb-put 0 "drm_panthor_obj_array" "stride" (kmd-sizeof "drm_panthor_queue_create"))
    (kb-put 0 "drm_panthor_obj_array" "count" 1)
    (kb-put 0 "drm_panthor_obj_array" "array" (host-dev-arg-addr +pd-aux2+))
    (kb-put 0 "drm_panthor_group_create" "max_compute_cores" 64)
    (kb-put 0 "drm_panthor_group_create" "max_fragment_cores" 64)
    (kb-put 0 "drm_panthor_group_create" "max_tiler_cores" 1)
    (kb-put 0 "drm_panthor_group_create" "priority" 1)                     ; PANTHOR_GROUP_PRIORITY_MEDIUM
    (kb-put 0 "drm_panthor_group_create" "compute_core_mask" (pd-cores d))
    (kb-put 0 "drm_panthor_group_create" "fragment_core_mask" (pd-cores d))
    (kb-put 0 "drm_panthor_group_create" "tiler_core_mask" 1)
    (kb-put 0 "drm_panthor_group_create" "vm_id" (pd-vm d))
    (when (= (pd-try d "DRM_IOCTL_PANTHOR_GROUP_CREATE") 0) (return-from pd-context 0))
    (setf (pd-group d) (kb-get 0 "drm_panthor_group_create" "group_handle")))
  (host-dev-arg-clear)
  (when (= (pd-try d "DRM_IOCTL_SYNCOBJ_CREATE") 0) (return-from pd-context 0))
  (setf (pd-sync d) (kb-get 0 "drm_syncobj_create" "handle"))
  1)

(defun pd-alloc (d bytes)
  (declare (type pd d) (type (unsigned-byte 32) bytes))
  (let ((i (pd-nbos d)) (off 0))
    (when (>= i +pd-bos+) (kb-say-text "no buffer left (8 at most)") (return-from pd-alloc -1))
    (host-dev-arg-clear)
    (if (= (pd-driver d) +pd-panthor+)
        (progn
          (kb-put 0 "drm_panthor_bo_create" "size" bytes)
          (kb-put 0 "drm_panthor_bo_create" "exclusive_vm_id" (pd-vm d))
          (when (= (pd-try d "DRM_IOCTL_PANTHOR_BO_CREATE") 0) (return-from pd-alloc -1))
          (setf (aref (pd-handle d) i) (kb-get 0 "drm_panthor_bo_create" "handle"))
          (host-dev-arg-clear)
          (kb-put 0 "drm_panthor_bo_mmap_offset" "handle" (aref (pd-handle d) i))
          (when (= (pd-try d "DRM_IOCTL_PANTHOR_BO_MMAP_OFFSET") 0) (return-from pd-alloc -1))
          (setq off (kb-get 0 "drm_panthor_bo_mmap_offset" "offset"))
          ;; VM_BIND: one op, synchronous (no sync, no ASYNC flag)
          (setf (aref (pd-va d) i) (* (1+ i) +pd-slot+))
          (host-dev-arg-clear)
          (kb-put +pd-aux+ "drm_panthor_vm_bind_op" "flags" (mali-drm-const "DRM_PANTHOR_VM_BIND_OP_TYPE_MAP"))
          (kb-put +pd-aux+ "drm_panthor_vm_bind_op" "bo_handle" (aref (pd-handle d) i))
          (kb-put +pd-aux+ "drm_panthor_vm_bind_op" "va" (aref (pd-va d) i))
          (kb-put +pd-aux+ "drm_panthor_vm_bind_op" "size" bytes)
          (kb-put 0 "drm_panthor_vm_bind" "vm_id" (pd-vm d))
          (kb-put 8 "drm_panthor_obj_array" "stride" (kmd-sizeof "drm_panthor_vm_bind_op"))
          (kb-put 8 "drm_panthor_obj_array" "count" 1)
          (kb-put 8 "drm_panthor_obj_array" "array" (host-dev-arg-addr +pd-aux+))
          (when (= (pd-try d "DRM_IOCTL_PANTHOR_VM_BIND") 0) (return-from pd-alloc -1)))
        (progn
          (kb-put 0 "drm_panfrost_create_bo" "size" bytes)
          (when (= (pd-try d "DRM_IOCTL_PANFROST_CREATE_BO") 0) (return-from pd-alloc -1))
          (setf (aref (pd-handle d) i) (kb-get 0 "drm_panfrost_create_bo" "handle")
                (aref (pd-va d) i) (kb-get 0 "drm_panfrost_create_bo" "offset"))
          (host-dev-arg-clear)
          (kb-put 0 "drm_panfrost_mmap_bo" "handle" (aref (pd-handle d) i))
          (when (= (pd-try d "DRM_IOCTL_PANFROST_MMAP_BO") 0) (return-from pd-alloc -1))
          (setq off (kb-get 0 "drm_panfrost_mmap_bo" "offset"))))
    (let ((m (host-mali-map (pd-fd d) off bytes +kb-prot-rw+)))
      (when (= m 0) (kb-say "the buffer's mmap" (host-mali-errno)) (return-from pd-alloc -1))
      (setf (aref (pd-map d) i) m (pd-nbos d) (1+ i))
      i)))

(defun pd-submit (d bo bytes reqs)
  (declare (type pd d) (type (unsigned-byte 8) bo) (type (unsigned-byte 32) bytes reqs))
  (host-dev-arg-clear)
  (if (= (pd-driver d) +pd-panthor+)
      (progn
        ;; the sync op at aux2, the queue submit at aux, the group submit at 0
        (kb-put +pd-aux2+ "drm_panthor_sync_op" "flags"
                (logior (mali-drm-const "DRM_PANTHOR_SYNC_OP_SIGNAL") (mali-drm-const "DRM_PANTHOR_SYNC_OP_HANDLE_TYPE_SYNCOBJ")))
        (kb-put +pd-aux2+ "drm_panthor_sync_op" "handle" (pd-sync d))
        (kb-put +pd-aux+ "drm_panthor_queue_submit" "stream_size" bytes)
        (kb-put +pd-aux+ "drm_panthor_queue_submit" "stream_addr" (aref (pd-va d) bo))
        (let ((s (+ +pd-aux+ (kmd-off "drm_panthor_queue_submit" "syncs"))))
          (kb-put s "drm_panthor_obj_array" "stride" (kmd-sizeof "drm_panthor_sync_op"))
          (kb-put s "drm_panthor_obj_array" "count" 1)
          (kb-put s "drm_panthor_obj_array" "array" (host-dev-arg-addr +pd-aux2+)))
        (kb-put 0 "drm_panthor_group_submit" "group_handle" (pd-group d))
        (kb-put 8 "drm_panthor_obj_array" "stride" (kmd-sizeof "drm_panthor_queue_submit"))
        (kb-put 8 "drm_panthor_obj_array" "count" 1)
        (kb-put 8 "drm_panthor_obj_array" "array" (host-dev-arg-addr +pd-aux+))
        (pd-try d "DRM_IOCTL_PANTHOR_GROUP_SUBMIT"))
      (progn
        (dotimes (i (pd-nbos d)) (host-dev-arg-set32 (+ +pd-aux+ (* 4 i)) (aref (pd-handle d) i)))
        (kb-put 0 "drm_panfrost_submit" "jc" (aref (pd-va d) bo))
        (kb-put 0 "drm_panfrost_submit" "out_sync" (pd-sync d))
        (kb-put 0 "drm_panfrost_submit" "bo_handles" (host-dev-arg-addr +pd-aux+))
        (kb-put 0 "drm_panfrost_submit" "bo_handle_count" (pd-nbos d))
        (kb-put 0 "drm_panfrost_submit" "requirements" reqs)
        (pd-try d "DRM_IOCTL_PANFROST_SUBMIT"))))

(defun pd-wait (d ms)
  (declare (type pd d) (type (unsigned-byte 32) ms))
  (host-dev-arg-clear)
  (host-dev-arg-set32 +pd-aux+ (pd-sync d))
  (kb-put 0 "drm_syncobj_wait" "handles" (host-dev-arg-addr +pd-aux+))
  (kb-put 0 "drm_syncobj_wait" "timeout_nsec" (+ (host-dev-now-ns) (* ms 1000000)))
  (kb-put 0 "drm_syncobj_wait" "count_handles" 1)
  (kb-put 0 "drm_syncobj_wait" "flags" (mali-drm-const "DRM_SYNCOBJ_WAIT_FLAGS_WAIT_ALL"))
  (pd-try d "DRM_IOCTL_SYNCOBJ_WAIT"))

(defun pd-close (d)
  (declare (type pd d))
  (when (>= (pd-fd d) 0)
    (dotimes (i (pd-nbos d)) (host-mali-unmap (aref (pd-map d) i)))
    (host-mali-close (pd-fd d))
    (setf (pd-fd d) -1 (pd-nbos d) 0)))

;;; ---- the reference kernel: panthor or panfrost with the model's GPU, answering on the block -----------

(defvar *pd-ref-next* 1 "the reference's next handle")

(defun mali-drm-ref-ioctl (name)
  "the reference DRM driver's answer to ioctl NAME on core's block"
  (when *kb-trace* (format t "ioctl ~A~%" name))
  (let ((pid (model-prop (mali-model) :kbase-product)) (h (incf *pd-ref-next*)))
    (cond ((string= name "DRM_IOCTL_VERSION")
           (let ((at (- (kb-get 0 "drm_version" "name") (host-dev-arg-addr 0)))
                 (n (if (eq *kb-kernel* :panthor) "panthor" "panfrost")))
             (dotimes (k (length n)) (dev-ref-set (+ at k) 1 (char-code (char n k))))
             (dev-ref-set (+ at (length n)) 1 0)
             0))
          ((string= name "DRM_IOCTL_PANTHOR_DEV_QUERY")
           (let ((at (- (kb-get 0 "drm_panthor_dev_query" "pointer") (host-dev-arg-addr 0))))
             ;; GPU_ID: the product id in bits 16..31 (arch major, minor, rev, product major)
             (kb-put at "drm_panthor_gpu_info" "gpu_id" (ash pid 16))
             (kb-put at "drm_panthor_gpu_info" "shader_present" #x50005)
             0))
          ((string= name "DRM_IOCTL_PANFROST_GET_PARAM") (kb-put 0 "drm_panfrost_get_param" "value" pid) 0)
          ((string= name "DRM_IOCTL_PANTHOR_VM_CREATE") (kb-put 0 "drm_panthor_vm_create" "id" 1) 0)
          ((string= name "DRM_IOCTL_PANTHOR_GROUP_CREATE") (kb-put 0 "drm_panthor_group_create" "group_handle" 1) 0)
          ((string= name "DRM_IOCTL_SYNCOBJ_CREATE") (kb-put 0 "drm_syncobj_create" "handle" h) 0)
          ((string= name "DRM_IOCTL_PANTHOR_BO_CREATE") (kb-put 0 "drm_panthor_bo_create" "handle" h) 0)
          ((string= name "DRM_IOCTL_PANTHOR_BO_MMAP_OFFSET")
           (kb-put 0 "drm_panthor_bo_mmap_offset" "offset" (ash (kb-get 0 "drm_panthor_bo_mmap_offset" "handle") 20)) 0)
          ((string= name "DRM_IOCTL_PANFROST_CREATE_BO")
           (kb-put 0 "drm_panfrost_create_bo" "handle" h)
           (kb-put 0 "drm_panfrost_create_bo" "offset" (ash h 24))
           0)
          ((string= name "DRM_IOCTL_PANFROST_MMAP_BO")
           (kb-put 0 "drm_panfrost_mmap_bo" "offset" (ash (kb-get 0 "drm_panfrost_mmap_bo" "handle") 20)) 0)
          ((string= name "DRM_IOCTL_PANTHOR_GROUP_SUBMIT")
           (let ((q (- (kb-get 8 "drm_panthor_obj_array" "array") (host-dev-arg-addr 0))))
             (when *kb-trace*
               (format t "  stream at ~X, ~D bytes~%" (kb-get q "drm_panthor_queue_submit" "stream_addr")
                       (kb-get q "drm_panthor_queue_submit" "stream_size"))))
           0)
          ((string= name "DRM_IOCTL_PANFROST_SUBMIT")
           (when *kb-trace*
             (format t "  job chain at ~X, ~D buffers, requirements ~D~%" (kb-get 0 "drm_panfrost_submit" "jc")
                     (kb-get 0 "drm_panfrost_submit" "bo_handle_count") (kb-get 0 "drm_panfrost_submit" "requirements")))
           0)
          (t 0))))
