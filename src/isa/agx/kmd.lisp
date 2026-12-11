;;;; kmd.lisp - the Asahi DRM driver's interface: its argument structs, request numbers and constants, over core's defkmd-struct.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; From the uAPI header of the Asahi kernel driver as the Mesa fork carries it ([MESAAGX]
;;;; include/drm-uapi/asahi_drm.h, MIT): each struct in the header's field order, each request number
;;;; DRM_IOCTL_ASAHI(dir, id, struct), that is DRM_IO<dir>(DRM_COMMAND_BASE + id, struct) of type 'd'
;;;; (#x64, DRM_COMMAND_BASE #x40). The fork's header has more than upstream Linux's: drm_asahi_compute_rt
;;;; at the end of drm_asahi_cmd_compute and the features bits 25 to 30; the struct sizes here are the fork's,
;;;; and the test agx_kmd_layout checks every size and offset against the header itself with the C compiler.
;;;; The generic DRM calls a program makes on the node (drm.h, MIT: syncobjs, a buffer's close, the version)
;;;; are core's mechanism too; the syncobj structs are declared again here as src/isa/i915/kmd.lisp declares them
;;;; (defkmd-struct replaces an equal declaration).
;;;;
;;;;   (agx-ioctl-number NAME)   the Linux request number of NAME ("DRM_IOCTL_ASAHI_SUBMIT" ...)
;;;;   (agx-kmd-constant NAME)   a constant of the header ("DRM_ASAHI_CMD_COMPUTE" ...)
;;;;   *agx-ioctls*              ((name dir nr struct id) ...): ID the driver's own number (DRM_ASAHI_*), or nil

(in-package :isa.agx)

(defkmd-struct drm_asahi_params_global
  (features :u64) (gpu_generation :u32) (gpu_variant :u32) (gpu_revision :u32) (chip_id :u32) (num_dies :u32)
  (num_clusters_total :u32) (num_cores_per_cluster :u32) (max_frequency_khz :u32) (core_masks :u64 64)
  (vm_start :u64) (vm_end :u64) (vm_kernel_min_size :u64) (max_commands_per_submission :u32)
  (max_attachments :u32) (command_timestamp_frequency_hz :u64))
(defkmd-struct drm_asahi_get_params (param_group :u32) (pad :u32) (pointer :u64) (size :u64))
(defkmd-struct drm_asahi_vm_create (kernel_start :u64) (kernel_end :u64) (vm_id :u32) (pad :u32))
(defkmd-struct drm_asahi_vm_destroy (vm_id :u32) (pad :u32))
(defkmd-struct drm_asahi_gem_create (size :u64) (flags :u32) (vm_id :u32) (handle :u32) (pad :u32))
(defkmd-struct drm_asahi_gem_mmap_offset (handle :u32) (flags :u32) (offset :u64))
(defkmd-struct drm_asahi_gem_bind_op (flags :u32) (handle :u32) (offset :u64) (range :u64) (addr :u64))
(defkmd-struct drm_asahi_vm_bind (vm_id :u32) (num_binds :u32) (stride :u32) (pad :u32) (userptr :u64))
(defkmd-struct drm_asahi_gem_bind_object (op :u32) (flags :u32) (handle :u32) (vm_id :u32) (offset :u64)
  (range :u64) (object_handle :u32) (pad :u32))
(defkmd-struct drm_asahi_queue_create (flags :u32) (vm_id :u32) (priority :u32) (queue_id :u32)
  (usc_exec_base :u64))
(defkmd-struct drm_asahi_queue_destroy (queue_id :u32) (pad :u32))
(defkmd-struct drm_asahi_sync (sync_type :u32) (handle :u32) (timeline_value :u64))
(defkmd-struct drm_asahi_cmd_header (cmd_type :u16) (size :u16) (vdm_barrier :u16) (cdm_barrier :u16))
(defkmd-struct drm_asahi_submit (syncs :u64) (cmdbuf :u64) (flags :u32) (queue_id :u32) (in_sync_count :u32)
  (out_sync_count :u32) (cmdbuf_size :u32) (pad :u32))
(defkmd-struct drm_asahi_timestamp (handle :u32) (offset :u32))
(defkmd-struct drm_asahi_timestamps (start drm_asahi_timestamp) (end drm_asahi_timestamp))
(defkmd-struct drm_asahi_helper_program (binary :u32) (cfg :u32) (data :u64))
(defkmd-struct drm_asahi_compute_rt (table_base :u64) (table_lib_base :u64) (default_stub :u64)
  (table_prefix_ctrl :u32) (table_lib_ctrl :u32) (default_attr :u32) (ray_record_param :u32) (rt_mem_bytes :u32)
  (rt_mem_pages_ctrl :u32) (rt_slots_param :u32) (rt_mem_ctrl :u32))
(defkmd-struct drm_asahi_cmd_compute (flags :u32) (sampler_count :u32) (cdm_ctrl_stream_base :u64)
  (cdm_ctrl_stream_end :u64) (sampler_heap :u64) (helper drm_asahi_helper_program) (ts drm_asahi_timestamps)
  (rt drm_asahi_compute_rt))
(defkmd-struct drm_asahi_attachment (pointer :u64) (size :u64) (pad :u32) (flags :u32))
(defkmd-struct drm_asahi_get_time (flags :u64) (gpu_timestamp :u64))
;; drm.h's, as i915's kmd.lisp has them
(defkmd-struct drm_syncobj_create (handle :u32) (flags :u32))
(defkmd-struct drm_syncobj_destroy (handle :u32) (pad :u32))
(defkmd-struct drm_syncobj_wait (handles :u64) (timeout_nsec :s64) (count_handles :u32) (flags :u32)
  (first_signaled :u32) (pad :u32) (deadline_nsec :u64))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *agx-ioctls*
    ;; (name dir nr struct id): nr the request's number, DRM_COMMAND_BASE + ID for the driver's own
    '(("DRM_IOCTL_VERSION" :rw #x00 "drm_version" nil)
      ("DRM_IOCTL_GEM_CLOSE" :w #x09 "drm_gem_close" nil)
      ("DRM_IOCTL_SYNCOBJ_CREATE" :rw #xBF "drm_syncobj_create" nil)
      ("DRM_IOCTL_SYNCOBJ_DESTROY" :rw #xC0 "drm_syncobj_destroy" nil)
      ("DRM_IOCTL_SYNCOBJ_WAIT" :rw #xC3 "drm_syncobj_wait" nil)
      ("DRM_IOCTL_ASAHI_GET_PARAMS" :w #x40 "drm_asahi_get_params" 0)
      ("DRM_IOCTL_ASAHI_GET_TIME" :rw #x41 "drm_asahi_get_time" 1)
      ("DRM_IOCTL_ASAHI_VM_CREATE" :rw #x42 "drm_asahi_vm_create" 2)
      ("DRM_IOCTL_ASAHI_VM_DESTROY" :w #x43 "drm_asahi_vm_destroy" 3)
      ("DRM_IOCTL_ASAHI_VM_BIND" :w #x44 "drm_asahi_vm_bind" 4)
      ("DRM_IOCTL_ASAHI_GEM_CREATE" :rw #x45 "drm_asahi_gem_create" 5)
      ("DRM_IOCTL_ASAHI_GEM_MMAP_OFFSET" :rw #x46 "drm_asahi_gem_mmap_offset" 6)
      ("DRM_IOCTL_ASAHI_GEM_BIND_OBJECT" :rw #x47 "drm_asahi_gem_bind_object" 7)
      ("DRM_IOCTL_ASAHI_QUEUE_CREATE" :rw #x48 "drm_asahi_queue_create" 8)
      ("DRM_IOCTL_ASAHI_QUEUE_DESTROY" :w #x49 "drm_asahi_queue_destroy" 9)
      ("DRM_IOCTL_ASAHI_SUBMIT" :w #x4A "drm_asahi_submit" 10))
    "the DRM and Asahi requests a program makes on the node")

  (defun agx-ioctl (name)
    (or (assoc name *agx-ioctls* :test #'string=) (error "the Asahi interface has no request ~A" name)))

  (defun agx-ioctl-number (name)
    (destructuring-bind (n dir nr struct id) (agx-ioctl name)
      (declare (ignore n id))
      (kmd-ioc dir #x64 nr struct :linux)))

  (defparameter *agx-kmd-constants*
    '(("DRM_ASAHI_GET_PARAMS" 0) ("DRM_ASAHI_GET_TIME" 1) ("DRM_ASAHI_VM_CREATE" 2) ("DRM_ASAHI_VM_DESTROY" 3)
      ("DRM_ASAHI_VM_BIND" 4) ("DRM_ASAHI_GEM_CREATE" 5) ("DRM_ASAHI_GEM_MMAP_OFFSET" 6)
      ("DRM_ASAHI_GEM_BIND_OBJECT" 7) ("DRM_ASAHI_QUEUE_CREATE" 8) ("DRM_ASAHI_QUEUE_DESTROY" 9)
      ("DRM_ASAHI_SUBMIT" 10)
      ("DRM_ASAHI_MAX_CLUSTERS" 64)
      ("DRM_ASAHI_GEM_WRITEBACK" 1) ("DRM_ASAHI_GEM_VM_PRIVATE" 2)
      ("DRM_ASAHI_BIND_UNBIND" 1) ("DRM_ASAHI_BIND_READ" 2) ("DRM_ASAHI_BIND_WRITE" 4)
      ("DRM_ASAHI_BIND_SINGLE_PAGE" 8)
      ("DRM_ASAHI_BIND_OBJECT_OP_BIND" 0) ("DRM_ASAHI_BIND_OBJECT_OP_UNBIND" 1)
      ("DRM_ASAHI_BIND_OBJECT_USAGE_TIMESTAMPS" 1)
      ("DRM_ASAHI_CMD_RENDER" 0) ("DRM_ASAHI_CMD_COMPUTE" 1) ("DRM_ASAHI_SET_VERTEX_ATTACHMENTS" 2)
      ("DRM_ASAHI_SET_FRAGMENT_ATTACHMENTS" 3) ("DRM_ASAHI_SET_COMPUTE_ATTACHMENTS" 4)
      ("DRM_ASAHI_PRIORITY_LOW" 0) ("DRM_ASAHI_PRIORITY_MEDIUM" 1) ("DRM_ASAHI_PRIORITY_HIGH" 2)
      ("DRM_ASAHI_PRIORITY_REALTIME" 3)
      ("DRM_ASAHI_SYNC_SYNCOBJ" 0) ("DRM_ASAHI_SYNC_TIMELINE_SYNCOBJ" 1)
      ("DRM_ASAHI_BARRIER_NONE" #xFFFF)
      ("DRM_ASAHI_COMPUTE_NEURAL" 1) ("DRM_ASAHI_COMPUTE_RT" 2))
    "the header's constants")

  (defun agx-kmd-constant (name)
    (second (or (assoc name *agx-kmd-constants* :test #'string=)
                (error "the Asahi interface has no constant ~A" name)))))

(defmacro agx-ioctl-nr (name) (agx-ioctl-number name))
(defmacro agx-kconst (name) (agx-kmd-constant name))
