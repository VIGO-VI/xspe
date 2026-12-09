;;;; kmd.lisp - kbase, Arm's Mali kernel driver: its ioctl structs and numbers, and the steps that open a context, map memory, make a queue and submit.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; kbase is the driver Arm ships for Android and most ARM boards (/dev/mali0). Its interface is a char
;;;; device of type 0x80 with one ioctl per call, in two families: the command-stream frontend (CSF, UK
;;;; 1.x, the G615) and the job manager (JM, UK 11.x, the G57 and G52). The structs, numbers and the order
;;;; of the steps are [MALISX2]'s (src/kbase/uapi.h, uapi_jm.h, context.c, csf.c, jm.c, mem.c): each
;;;; number below is checked against its _Static_asserts (tests/isa/mali/kmd.lisp). kbase runs on Linux
;;;; only, so the numbers are Linux's (asm-generic/ioctl.h, [LINUXIOC]).
;;;;
;;;; The steps (each 1, or 0 with what failed and why written):
;;;;   (kb-open k path)    open PATH (O_NONBLOCK, close-on-exec; a char device or refused)
;;;;   (kb-handshake k)    VERSION_CHECK: the CSF one (ioctl 52, UK 1.18 to 1.20); on EPERM or EINVAL the
;;;;                       JM one (ioctl 0, UK 11.7 on). The frontend must be the model's.
;;;;   (kb-setup k)        SET_FLAGS (the context is made here); JM: the tracking page mapped PROT_NONE;
;;;;                       GET_GPUPROPS twice (the size, the stream), PRODUCT_ID against the model's; CSF:
;;;;                       CS_GET_GLB_IFACE twice and the user register page mapped read-only; MEM_EXEC_INIT;
;;;;                       MEM_JIT_INIT (it makes the CUSTOM_VA zone the tiler heap needs; JM: ENOMEM taken)
;;;;   (kb-alloc k pages)  SAME_VA memory read-write for CPU and GPU (CSF MEM_ALLOC_EX, JM MEM_ALLOC): a
;;;;                       cookie, mapped at the cookie, at the same address for both: its map, or 0
;;;;   (kb-queue k)        CSF: a queue group, a ring (4 KiB), CS_QUEUE_REGISTER, CS_QUEUE_BIND and its three
;;;;                       user I/O pages mapped (doorbell, input, output)
;;;;   (kb-publish k n)    CSF: N ring words given to the firmware: padded with NOPs to 64 bytes, a barrier,
;;;;                       INSERT written, a barrier, the doorbell rung when the queue is active, else
;;;;                       CS_QUEUE_KICK
;;;;   (kb-submit-jm k jc core-req)  JM: one atom (JOB_SUBMIT) of the job chain at JC
;;;;   (kb-wait k ms)      the next event (read() of the fd: CSF 64 bytes, JM 24): its code, or -1
;;;;   (kb-close k)
;;;;
;;;; The argument block is core's (HOST-DEV-ARG-*, src/core/kmd.lisp); the open, the ioctl (its value is
;;;; kept: GET_GPUPROPS answers a size), maps with a protection, 64-bit map access, the barrier and the
;;;; event read are the mali resolute's (tools/ctil/resolute/mali). Evaluated, the reference kbase at the
;;;; end of this file answers (*KB-KERNEL*: :none, :csf or :jm).

(in-package :isa.mali)

;;; ---- the structs ([MALISX2] uapi.h, uapi_jm.h; a union as its larger half) --------------------------

(defkmd-struct kb_version_check (major :u16) (minor :u16))
(defkmd-struct kb_set_flags (create_flags :u32))
(defkmd-struct kb_get_gpuprops (buffer :u64) (size :u32) (flags :u32))
(defkmd-struct kb_mem_alloc (va_pages :u64) (commit_pages :u64) (extension :u64) (flags :u64))
(defkmd-struct kb_mem_alloc_ex (va_pages :u64) (commit_pages :u64) (extension :u64) (flags :u64)
  (fixed_address :u64) (extra :u64 3))
(defkmd-struct kb_mem_alloc_out (flags :u64) (gpu_va :u64))
(defkmd-struct kb_mem_free (gpu_addr :u64))
(defkmd-struct kb_mem_exec_init (va_pages :u64))
(defkmd-struct kb_mem_jit_init (va_pages :u64) (max_allocations :u8) (trim_level :u8) (group_id :u8)
  (padding :u8 5) (phys_pages :u64))
(defkmd-struct kb_mem_jit_init_11_5 (va_pages :u64) (max_allocations :u8) (trim_level :u8) (group_id :u8)
  (padding :u8 5))
(defkmd-struct kb_cs_get_glb_iface (max_group_num :u32) (max_total_stream_num :u32) (groups_ptr :u64)
  (streams_ptr :u64))
(defkmd-struct kb_cs_glb_iface_out (glb_version :u32) (features :u32) (group_num :u32) (prfcnt_size :u32)
  (total_stream_num :u32) (instr_features :u32))
(defkmd-struct kb_cs_queue_register (buffer_gpu_addr :u64) (buffer_size :u32) (priority :u8) (padding :u8 3))
(defkmd-struct kb_cs_queue_kick (buffer_gpu_addr :u64))
(defkmd-struct kb_cs_queue_bind (buffer_gpu_addr :u64) (group_handle :u8) (csi_index :u8) (padding :u8 6))
(defkmd-struct kb_cs_queue_terminate (buffer_gpu_addr :u64))
(defkmd-struct kb_cs_queue_group_create (tiler_mask :u64) (fragment_mask :u64) (compute_mask :u64) (cs_min :u8)
  (priority :u8) (tiler_max :u8) (fragment_max :u8) (compute_max :u8) (csi_handlers :u8) (reserved :u16)
  (dvs_buf :u64) (padding :u64 9))
(defkmd-struct kb_cs_queue_group_create_1_18 (tiler_mask :u64) (fragment_mask :u64) (compute_mask :u64)
  (cs_min :u8) (priority :u8) (tiler_max :u8) (fragment_max :u8) (compute_max :u8) (csi_handlers :u8)
  (padding :u8 2) (dvs_buf :u64))
(defkmd-struct kb_cs_group_out (group_handle :u8) (padding :u8 3) (group_uid :u32))
(defkmd-struct kb_cs_queue_group_term (group_handle :u8) (padding :u8 7))
(defkmd-struct kb_cs_tiler_heap_init (chunk_size :u32) (initial_chunks :u32) (max_chunks :u32)
  (target_in_flight :u16) (group_id :u8) (padding :u8) (buf_desc_va :u64))
(defkmd-struct kb_cs_tiler_heap_term (gpu_heap_va :u64))
(defkmd-struct kb_kcpu_queue_new (id :u8) (padding :u8 7))
(defkmd-struct kb_kcpu_queue_enqueue (addr :u64) (nr_commands :u32) (id :u8) (padding :u8 3))
(defkmd-struct kb_fence_validate (fd :s32))
(defkmd-struct kb_csf_notification (type :u8) (padding :u8 7) (handle :u8) (padding2 :u8 7) (error :u64 3)
  (rest :u64 3))
(defkmd-struct kb_jm_job_submit (addr :u64) (nr_atoms :u32) (stride :u32))
(defkmd-struct kb_jm_atom (seq_nr :u64) (jc :u64) (udata :u64 2) (extres_list :u64) (nr_extres :u16)
  (jit_id :u8 2) (pre_dep :u16 2) (atom_number :u8) (prio :u8) (device_nr :u8) (jobslot :u8) (core_req :u32)
  (renderpass_id :u8) (padding :u8 7))
(defkmd-struct kb_jm_event (event_code :u32) (atom_number :u8) (padding :u8 3) (udata :u64 2))

;;; ---- the numbers ------------------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *kb-ioctls*
    '(;; both frontends
      ("SET_FLAGS" :w 1 "kb_set_flags") ("GET_GPUPROPS" :w 3 "kb_get_gpuprops")
      ("MEM_ALLOC" :rw 5 "kb_mem_alloc") ("MEM_FREE" :w 7 "kb_mem_free")
      ("MEM_JIT_INIT" :w 14 "kb_mem_jit_init") ("MEM_JIT_INIT_11_5" :w 14 "kb_mem_jit_init_11_5")
      ("FENCE_VALIDATE" :w 25 "kb_fence_validate") ("MEM_EXEC_INIT" :w 38 "kb_mem_exec_init")
      ;; CSF (UK 1.x)
      ("CS_QUEUE_REGISTER" :w 36 "kb_cs_queue_register") ("CS_QUEUE_KICK" :w 37 "kb_cs_queue_kick")
      ("CS_QUEUE_BIND" :rw 39 "kb_cs_queue_bind") ("CS_QUEUE_TERMINATE" :w 41 "kb_cs_queue_terminate")
      ("CS_QUEUE_GROUP_TERMINATE" :w 43 "kb_cs_queue_group_term") ("CS_EVENT_SIGNAL" :none 44 nil)
      ("KCPU_QUEUE_CREATE" :r 45 "kb_kcpu_queue_new") ("KCPU_QUEUE_DELETE" :w 46 "kb_kcpu_queue_new")
      ("KCPU_QUEUE_ENQUEUE" :w 47 "kb_kcpu_queue_enqueue")
      ("CS_TILER_HEAP_INIT" :rw 48 "kb_cs_tiler_heap_init") ("CS_TILER_HEAP_TERM" :w 49 "kb_cs_tiler_heap_term")
      ("CS_GET_GLB_IFACE" :rw 51 "kb_cs_get_glb_iface") ("VERSION_CHECK" :rw 52 "kb_version_check")
      ("CS_QUEUE_GROUP_CREATE" :rw 58 "kb_cs_queue_group_create")
      ("CS_QUEUE_GROUP_CREATE_1_18" :rw 58 "kb_cs_queue_group_create_1_18")
      ("MEM_ALLOC_EX" :rw 59 "kb_mem_alloc_ex")
      ;; JM (UK 11.x)
      ("JM_VERSION_CHECK" :rw 0 "kb_version_check") ("JOB_SUBMIT" :w 2 "kb_jm_job_submit")
      ("POST_TERM" :none 4 nil))
    "(name direction number struct): kbase's ioctls, type 0x80 ([MALISX2] uapi.h, uapi_jm.h)")

  (defun kb-ioctl-number (name)
    (let ((e (find name *kb-ioctls* :key #'first :test #'string=)))
      (unless e (error "no kbase ioctl ~A (*KB-IOCTLS*: ~{~A~^ ~})" name (mapcar #'first *kb-ioctls*)))
      (kmd-ioc (second e) #x80 (third e) (fourth e) :linux))))

(defmacro kb-ioctl-of (name) (kb-ioctl-number name))

(defconstant +kb-uk-major+ 1) (defconstant +kb-uk-minor+ 20) (defconstant +kb-uk-min-minor+ 18)
(defconstant +kb-uk-group-112-minor+ 19 "GROUP_CREATE's 112-byte form from UK 1.19, the 40-byte before")
(defconstant +kb-jm-major+ 11) (defconstant +kb-jm-minor+ 36) (defconstant +kb-jm-min-minor+ 7)
(defconstant +kb-jm-jit-phys-minor+ 20) (defconstant +kb-jm-exec-init-minor+ 13)
(defconstant +kb-jm-atom-v3-minor+ 22 "the 64-byte atom (seq_nr first) from 11.22")
(defconstant +kb-page+ 4096)
(defconstant +kb-mem-rw+ #xF "PROT_CPU_RD, _CPU_WR, _GPU_RD, _GPU_WR (bits 0-3)")
(defconstant +kb-mem-same-va+ (ash 1 13))
(defconstant +kb-tracking-handle+ (ash 3 12) "the JM tracking page's mmap offset")
(defconstant +kb-user-reg-handle+ (ash 47 12) "the CSF user register page's (LATEST_FLUSH at 0)")
(defconstant +kb-exec-va-pages+ (ash 1 20))
(defconstant +kb-jit-va-pages+ #x2000000)
(defconstant +kb-prop-product-id+ 1 "GET_GPUPROPS's key of PRODUCT_ID: GPU_ID bits 31:16")
(defconstant +kb-ring-bytes+ 4096)
(defconstant +kb-io-insert+ 0 "the input page's INSERT (u64)") (defconstant +kb-io-active+ 8 "the output page's ACTIVE (u32, bit 0)")
(defconstant +kb-epern+ 1) (defconstant +kb-einval+ 22) (defconstant +kb-enomem+ 12)
(defconstant +kb-prot-none+ 0) (defconstant +kb-prot-read+ 1) (defconstant +kb-prot-rw+ 3)
(defconstant +kb-csf+ 1) (defconstant +kb-jm+ 2)
(defconstant +kb-model-frontend+ (if (eq (mali-frontend) :csf) 1 2))
(defconstant +kb-model-arch+ (mali-arch))
(defconstant +kb-model-product-majors+
  (let ((m 0)) (dolist (p (model-prop (mali-model) :product-majors) m) (setq m (logior m (ash 1 p)))))
  "a bit per product major the model takes")
;; the argument block's parts
(defconstant +kb-props+ 1024 "GET_GPUPROPS's stream (2048 bytes)")
(defconstant +kb-props-max+ 2048)
(defconstant +kb-ev+ 3584 "an event read")

;; a field of a struct at BASE in the block (a byte or a half: its dword read, the part replaced)
(defmacro kb-put (base struct field value)
  (destructuring-bind (off bytes) (kmd-field struct field)
    (ecase bytes
      ((1 2) `(let* ((at (logand (+ ,base ,off) #xFFFFFFFC)) (sh (* 8 (logand (+ ,base ,off) 3)))
                     (m (ash ,(if (= bytes 1) #xFF #xFFFF) sh)))
                (host-dev-arg-set32 at (logior (logand (host-dev-arg-get32 at) (logxor m #xFFFFFFFF))
                                               (logand (ash ,value sh) m)))))
      (4 `(host-dev-arg-set32 (+ ,base ,off) ,value))
      ((8 16 24) `(host-dev-arg-set64 (+ ,base ,off) ,value)))))

(defmacro kb-get (base struct field)
  (destructuring-bind (off bytes) (kmd-field struct field)
    (ecase bytes
      ((1 2) `(logand (ash (host-dev-arg-get32 (logand (+ ,base ,off) #xFFFFFFFC)) (- (* 8 (logand (+ ,base ,off) 3))))
                      ,(if (= bytes 1) #xFF #xFFFF)))
      (4 `(host-dev-arg-get32 (+ ,base ,off)))
      ((8 16) `(host-dev-arg-get64 (+ ,base ,off))))))

;;; ---- the DRM drivers: panthor (CSF) and panfrost (JM), as PanVK reaches them ----------------------------
;;;
;;; Mesa's include/drm-uapi/panthor_drm.h and panfrost_drm.h ([MESAPAN], MIT); the steps are drm.lisp's. Each
;;; struct is named as the header names it, so tests/isa/mali/kmdlayout.lisp checks it with the compiler. The
;;; ioctls are DRM's (type 'd', the driver's from DRM_COMMAND_BASE 0x40). A union is its widest member.

(defkmd-struct drm_panthor_obj_array (stride :u32) (count :u32) (array :u64))
(defkmd-struct drm_panthor_sync_op (flags :u32) (handle :u32) (timeline_value :u64))
(defkmd-struct drm_panthor_gpu_info (gpu_id :u32) (gpu_rev :u32) (csf_id :u32) (l2_features :u32)
  (tiler_features :u32) (mem_features :u32) (mmu_features :u32) (thread_features :u32) (max_threads :u32)
  (thread_max_workgroup_size :u32) (thread_max_barrier_size :u32) (coherency_features :u32)
  (texture_features :u32 4) (as_present :u32) (selected_coherency :u32) (shader_present :u64) (l2_present :u64)
  (tiler_present :u64) (core_features :u32) (pad :u32) (gpu_features :u64))
(defkmd-struct drm_panthor_dev_query (type :u32) (size :u32) (pointer :u64))
(defkmd-struct drm_panthor_vm_create (flags :u32) (id :u32) (user_va_range :u64))
(defkmd-struct drm_panthor_vm_destroy (id :u32) (pad :u32))
(defkmd-struct drm_panthor_vm_bind_op (flags :u32) (bo_handle :u32) (bo_offset :u64) (va :u64) (size :u64)
  (syncs drm_panthor_obj_array))
(defkmd-struct drm_panthor_vm_bind (vm_id :u32) (flags :u32) (ops drm_panthor_obj_array))
(defkmd-struct drm_panthor_bo_create (size :u64) (flags :u32) (exclusive_vm_id :u32) (handle :u32) (pad :u32))
(defkmd-struct drm_panthor_bo_mmap_offset (handle :u32) (pad :u32) (offset :u64))
(defkmd-struct drm_panthor_queue_create (priority :u8) (pad :u8 3) (ringbuf_size :u32))
(defkmd-struct drm_panthor_group_create (queues drm_panthor_obj_array) (max_compute_cores :u8)
  (max_fragment_cores :u8) (max_tiler_cores :u8) (priority :u8) (pad :u32) (compute_core_mask :u64)
  (fragment_core_mask :u64) (tiler_core_mask :u64) (vm_id :u32) (group_handle :u32))
(defkmd-struct drm_panthor_group_destroy (group_handle :u32) (pad :u32))
(defkmd-struct drm_panthor_queue_submit (queue_index :u32) (stream_size :u32) (stream_addr :u64)
  (latest_flush :u32) (pad :u32) (syncs drm_panthor_obj_array))
(defkmd-struct drm_panthor_group_submit (group_handle :u32) (pad :u32) (queue_submits drm_panthor_obj_array))
(defkmd-struct drm_panthor_tiler_heap_create (vm_id :u32) (initial_chunk_count :u32) (chunk_size :u32)
  (max_chunks :u32) (target_in_flight :u32) (handle :u32) (tiler_heap_ctx_gpu_va :u64)
  (first_heap_chunk_gpu_va :u64))
(defkmd-struct drm_panthor_tiler_heap_destroy (handle :u32) (pad :u32))
(defkmd-struct drm_panfrost_submit (jc :u64) (in_syncs :u64) (in_sync_count :u32) (out_sync :u32)
  (bo_handles :u64) (bo_handle_count :u32) (requirements :u32) (jm_ctx_handle :u32) (pad :u32))
(defkmd-struct drm_panfrost_wait_bo (handle :u32) (pad :u32) (timeout_ns :s64))
(defkmd-struct drm_panfrost_create_bo (size :u32) (flags :u32) (handle :u32) (pad :u32) (offset :u64))
(defkmd-struct drm_panfrost_mmap_bo (handle :u32) (flags :u32) (offset :u64))
(defkmd-struct drm_panfrost_get_param (param :u32) (pad :u32) (value :u64))
;; drm.h's syncobjs (the same layout src/isa/i915/kmd.lisp declares: a declaration replaces an equal one)
(defkmd-struct drm_syncobj_create (handle :u32) (flags :u32))
(defkmd-struct drm_syncobj_wait (handles :u64) (timeout_nsec :s64) (count_handles :u32) (flags :u32)
  (first_signaled :u32) (pad :u32) (deadline_nsec :u64))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *mali-drm-ioctls*
    '(("DRM_IOCTL_VERSION" :rw #x00 "drm_version")
      ("DRM_IOCTL_SYNCOBJ_CREATE" :rw #xBF "drm_syncobj_create")
      ("DRM_IOCTL_SYNCOBJ_WAIT" :rw #xC3 "drm_syncobj_wait")
      ("DRM_IOCTL_PANTHOR_DEV_QUERY" :rw #x40 "drm_panthor_dev_query")
      ("DRM_IOCTL_PANTHOR_VM_CREATE" :rw #x41 "drm_panthor_vm_create")
      ("DRM_IOCTL_PANTHOR_VM_DESTROY" :rw #x42 "drm_panthor_vm_destroy")
      ("DRM_IOCTL_PANTHOR_VM_BIND" :rw #x43 "drm_panthor_vm_bind")
      ("DRM_IOCTL_PANTHOR_BO_CREATE" :rw #x45 "drm_panthor_bo_create")
      ("DRM_IOCTL_PANTHOR_BO_MMAP_OFFSET" :rw #x46 "drm_panthor_bo_mmap_offset")
      ("DRM_IOCTL_PANTHOR_GROUP_CREATE" :rw #x47 "drm_panthor_group_create")
      ("DRM_IOCTL_PANTHOR_GROUP_DESTROY" :rw #x48 "drm_panthor_group_destroy")
      ("DRM_IOCTL_PANTHOR_GROUP_SUBMIT" :rw #x49 "drm_panthor_group_submit")
      ("DRM_IOCTL_PANTHOR_TILER_HEAP_CREATE" :rw #x4B "drm_panthor_tiler_heap_create")
      ("DRM_IOCTL_PANTHOR_TILER_HEAP_DESTROY" :rw #x4C "drm_panthor_tiler_heap_destroy")
      ("DRM_IOCTL_PANFROST_SUBMIT" :w #x40 "drm_panfrost_submit")
      ("DRM_IOCTL_PANFROST_WAIT_BO" :w #x41 "drm_panfrost_wait_bo")
      ("DRM_IOCTL_PANFROST_CREATE_BO" :rw #x42 "drm_panfrost_create_bo")
      ("DRM_IOCTL_PANFROST_MMAP_BO" :rw #x43 "drm_panfrost_mmap_bo")
      ("DRM_IOCTL_PANFROST_GET_PARAM" :rw #x44 "drm_panfrost_get_param"))
    "(name direction number struct): DRM's (type #x64) as panthor_drm.h, panfrost_drm.h and drm.h make them")

  (defparameter *mali-drm-constants*
    '(("DRM_PANTHOR_DEV_QUERY_GPU_INFO" 0) ("DRM_PANTHOR_VM_BIND_OP_TYPE_MAP" 0)
      ("DRM_PANTHOR_SYNC_OP_SIGNAL" #x80000000 :u32) ("DRM_PANTHOR_SYNC_OP_HANDLE_TYPE_SYNCOBJ" 0)
      ("DRM_PANFROST_PARAM_GPU_PROD_ID" 0) ("PANFROST_JD_REQ_FS" 1) ("DRM_SYNCOBJ_WAIT_FLAGS_WAIT_ALL" 1))
    "the headers' values drm.lisp uses (checked by kmdlayout.lisp; :u32: a flags word's 32 bits, the header's enum an int)")

  (defun mali-drm-ioctl-number (name &optional (os :linux))
    (let ((e (find name *mali-drm-ioctls* :key #'first :test #'string=)))
      (unless e (error "no DRM ioctl ~A (*MALI-DRM-IOCTLS*)" name))
      (kmd-ioc (second e) #x64 (third e) (fourth e) os)))

  (defun mali-drm-constant (name)
    (or (second (find name *mali-drm-constants* :key #'first :test #'string=))
        (error "no constant ~A (*MALI-DRM-CONSTANTS*)" name))))

(defmacro mali-drm-ioctl (name) (mali-drm-ioctl-number name))
(defmacro mali-drm-const (name) (mali-drm-constant name))

;;; ---- the mali resolute's primitives, and the reference kbase that answers them evaluated ------------

(defvar *kb-kernel* :none
  "the reference kernel: :none (no /dev/mali0, no render node), kbase's :csf (UK 1.20) or :jm (11.36), or a render
   node of panthor (:panthor) or panfrost (:panfrost); its GPU is the model's")
(defvar *kb-trace* t "the reference prints each ioctl")
(defvar *kb-maps* nil "((number offset prot . bytes) ...)")
(defvar *kb-errno* 0)
(defvar *kb-ref-va* #x10000000 "the reference's next SAME_VA address")
(defvar *kb-ref-pending* nil "the reference's cookies: ((cookie . pages) ...)")
(defvar *kb-ref-events* 0 "events the reference has to give")

(defun kb-ref-map (map) (or (assoc map *kb-maps*) (error "the reference has no map ~D" map)))

(defun kb-ref-props ()
  "the reference's GET_GPUPROPS stream: PRODUCT_ID (u32) and RAW_GPU_ID (u64)"
  (let ((pid (model-prop (mali-model) :kbase-product)))
    (list (logior (ash 1 2) 2) pid (logior (ash 55 2) 3) (ash pid 16))))

(defun kb-ref-ioctl (request)
  (let ((d (find-if (lambda (e) (= (mali-drm-ioctl-number (first e)) request)) *mali-drm-ioctls*)))
    (if d (mali-drm-ref-ioctl (first d)) (kb-ref-kbase-ioctl request))))

(defun kb-ref-kbase-ioctl (request)
  (let* ((e (find-if (lambda (e) (= (kb-ioctl-number (first e)) request)) *kb-ioctls*))
         (name (if e (first e) (format nil "~8,'0X" request)))
         (csf (eq *kb-kernel* :csf)))
    (when *kb-trace* (format t "ioctl ~A~%" name))
    (flet ((fail (e) (setq *kb-errno* e) (- e)))
      (cond ((string= name "VERSION_CHECK")
             (if csf (progn (kb-put 0 "kb_version_check" "minor" 20) 0) (fail +kb-epern+)))
            ((string= name "JM_VERSION_CHECK")
             (if csf (fail +kb-einval+) (progn (kb-put 0 "kb_version_check" "minor" 36) 0)))
            ((string= name "GET_GPUPROPS")
             (let ((s (kb-ref-props)))
               (if (= (kb-get 0 "kb_get_gpuprops" "buffer") 0)
                   16
                   (let ((at (- (kb-get 0 "kb_get_gpuprops" "buffer") (host-dev-arg-addr 0))))
                     (host-dev-arg-set32 at (first s)) (host-dev-arg-set32 (+ at 4) (second s))
                     (host-dev-arg-set32 (+ at 8) (third s)) (host-dev-arg-set64 (+ at 12) (fourth s))
                     16))))
            ((string= name "CS_GET_GLB_IFACE")
             (host-dev-arg-set32 0 #x10000) (host-dev-arg-set32 8 1) (host-dev-arg-set32 16 1) 0)
            ((member name '("MEM_ALLOC" "MEM_ALLOC_EX") :test #'string=)
             (let ((pages (kb-get 0 "kb_mem_alloc" "va_pages")) (cookie (+ (ash 64 12) (ash (length *kb-ref-pending*) 12))))
               (push (cons cookie pages) *kb-ref-pending*)
               (host-dev-arg-set64 0 (kb-get 0 "kb_mem_alloc" "flags"))
               (host-dev-arg-set64 8 cookie)
               0))
            ((string= name "CS_QUEUE_GROUP_CREATE") (host-dev-arg-set32 0 0) 0)
            ((string= name "CS_QUEUE_BIND") (host-dev-arg-set64 0 (ash 48 12)) 0)
            ((string= name "CS_QUEUE_KICK") (setq *kb-ref-events* 1) 0)
            ((string= name "JOB_SUBMIT") (setq *kb-ref-events* 1) 0)
            (t 0)))))

(defhost host-mali-open ((path string) (n s32)) s32
  (cond ((and (member *kb-kernel* '(:csf :jm)) (string= path "/dev/mali0") (< n 0)) 5)
        ((and (member *kb-kernel* '(:panthor :panfrost)) (string= path "/dev/dri/renderD") (= n 128))
         (when *kb-trace* (format t "open ~A~D: fd 3~%" path n))
         3)
        (t (setq *kb-errno* 2) -2)))
(defhost host-mali-close ((fd s32)) nil (declare (ignore fd)) nil)
(defhost host-mali-ioctl ((fd s32) (request u64)) s32 (declare (ignore fd)) (kb-ref-ioctl request))
(defhost host-mali-map ((fd s32) (offset u64) (size u64) (prot u32)) u32
  (declare (ignore fd))
  (when *kb-trace* (format t "mmap at ~X, ~D bytes, ~A~%" offset size (case prot (0 "none") (1 "read") (t "read-write"))))
  (let ((n (1+ (length *kb-maps*))))
    (push (list* n offset prot (make-array size :element-type '(unsigned-byte 8) :initial-element 0)) *kb-maps*)
    n))
(defhost host-mali-unmap ((map u32)) nil (declare (ignore map)) nil)
(defhost host-mali-map-addr ((map u32) (off u64)) u64
  (let ((m (kb-ref-map map)))
    ;; a cookie's map is at its SAME_VA address, the same for the CPU and the GPU
    (if (assoc (second m) *kb-ref-pending*) (+ *kb-ref-va* (ash (second m) 4) off) (+ (ash map 32) off))))
(defhost host-mali-map-write32 ((map u32) (off u64) (v u32)) nil
  (let ((b (cdddr (kb-ref-map map)))) (dotimes (i 4) (setf (aref b (+ off i)) (ldb (byte 8 (* 8 i)) v)))) nil)
(defhost host-mali-map-read32 ((map u32) (off u64)) u32
  (let ((b (cdddr (kb-ref-map map))) (v 0)) (dotimes (i 4 v) (setq v (logior v (ash (aref b (+ off i)) (* 8 i)))))))
(defhost host-mali-map-write64 ((map u32) (off u64) (v u64)) nil
  (let ((b (cdddr (kb-ref-map map)))) (dotimes (i 8) (setf (aref b (+ off i)) (ldb (byte 8 (* 8 i)) v)))) nil)
(defhost host-mali-map-read64 ((map u32) (off u64)) u64
  (let ((b (cdddr (kb-ref-map map))) (v 0)) (dotimes (i 8 v) (setq v (logior v (ash (aref b (+ off i)) (* 8 i)))))))
(defhost host-mali-barrier () nil nil)
(defhost host-mali-read ((fd s32) (off u32) (n u32) (ms s32)) s32
  (declare (ignore fd ms))
  (if (> *kb-ref-events* 0)
      (progn (decf *kb-ref-events*)
             (dotimes (i n) (host-dev-arg-set32 (+ off (* 4 (floor i 4))) 0))
             ;; JM: EVENT_DONE (1) of atom 1; CSF: a NOTIFICATION_EVENT (0)
             (when (eq *kb-kernel* :jm) (host-dev-arg-set32 off 1) (host-dev-arg-set32 (+ off 4) 1))
             (when *kb-trace* (format t "read: an event of ~D bytes~%" n))
             n)
      0))
(defhost host-mali-errno () s32 *kb-errno*)

;;; ---- the steps -------------------------------------------------------------------------------------

(defstruct (kb (:conc-name kb-))
  (fd -1 :type (signed-byte 32))
  (frontend 0 :type (unsigned-byte 8))                 ; +kb-csf+, +kb-jm+, 0 before the handshake
  (minor 0 :type (unsigned-byte 16))                   ; the UK minor the kernel answered
  (product 0 :type (unsigned-byte 32))                 ; PRODUCT_ID
  (aux 0 :type (unsigned-byte 32))                     ; JM: the tracking page's map; CSF: the user register page's
  (ring 0 :type (unsigned-byte 32))                    ; CSF: the ring's map
  (ring-va 0 :type (unsigned-byte 64))
  (io 0 :type (unsigned-byte 32))                      ; CSF: the user I/O pages' map
  (group 0 :type (unsigned-byte 8))
  (insert 0 :type (unsigned-byte 64))                  ; CSF: the ring's write offset in bytes, ever growing
  (kicked 0 :type (unsigned-byte 8)))

(defun kb-say (what e)
  "\"mali: WHAT: errno E\""
  (declare (type (signed-byte 32) e))
  (host-write-string "mali: ") (host-write-string what) (host-write-string ": ")
  (host-dev-say-errno e) (host-write-string " (errno ") (host-write-dec e) (host-write-string ")") (host-newline))

(defun kb-say-text (text)
  (host-write-string "mali: ") (host-write-string text) (host-newline))

(defmacro kb-call (k name)
  `(host-mali-ioctl (kb-fd ,k) (kb-ioctl-of ,name)))

(defmacro kb-try (k name)
  "the ioctl NAME: 1, or 0 with its error said"
  `(let ((r (kb-call ,k ,name)))
     (if (< r 0) (progn (kb-say ,name (- r)) 0) 1)))

(defun kb-open (k path)
  (declare (type kb k))
  (let ((fd (host-mali-open path -1)))
    (if (< fd 0)
        (progn (kb-say path (- fd)) 0)
        (progn (setf (kb-fd k) fd) 1))))

(defun kb-handshake (k)
  (declare (type kb k))
  (host-dev-arg-clear)
  (kb-put 0 "kb_version_check" "major" +kb-uk-major+)
  (kb-put 0 "kb_version_check" "minor" +kb-uk-minor+)
  (let ((r (kb-call k "VERSION_CHECK")))
    (cond ((and (>= r 0) (= (kb-get 0 "kb_version_check" "major") +kb-uk-major+)
                (>= (kb-get 0 "kb_version_check" "minor") +kb-uk-min-minor+))
           (setf (kb-frontend k) +kb-csf+ (kb-minor k) (kb-get 0 "kb_version_check" "minor")))
          ((and (< r 0) (or (= r (- +kb-epern+)) (= r (- +kb-einval+))))
           (host-dev-arg-clear)
           (kb-put 0 "kb_version_check" "major" +kb-jm-major+)
           (kb-put 0 "kb_version_check" "minor" +kb-jm-minor+)
           (let ((j (kb-call k "JM_VERSION_CHECK")))
             (if (and (>= j 0) (= (kb-get 0 "kb_version_check" "major") +kb-jm-major+)
                      (>= (kb-get 0 "kb_version_check" "minor") +kb-jm-min-minor+))
                 (setf (kb-frontend k) +kb-jm+ (kb-minor k) (kb-get 0 "kb_version_check" "minor"))
                 (kb-say-text "neither VERSION_CHECK (CSF UK 1.18-1.20, JM UK 11.7 on) was taken"))))
          (t (kb-say-text "the CSF VERSION_CHECK answered a UK version outside 1.18-1.20"))))
  (cond ((= (kb-frontend k) 0) 0)
        ((/= (kb-frontend k) +kb-model-frontend+)
         (kb-say-text (if (= +kb-model-frontend+ +kb-csf+)
                          "the kernel is a job-manager kbase; the model's GPU has the command-stream frontend"
                          "the kernel is a CSF kbase; the model's GPU has a job manager"))
         0)
        (t 1)))

(defun kb-props (k)
  "GET_GPUPROPS: the stream's size, then the stream into the block; PRODUCT_ID kept: 1, or 0"
  (declare (type kb k))
  (host-dev-arg-clear)
  (let ((size (kb-call k "GET_GPUPROPS")))
    (cond ((<= size 0) (kb-say "GET_GPUPROPS" (- size)) 0)
          ((> size +kb-props-max+) (kb-say-text "GET_GPUPROPS's stream is larger than the block's 2048 bytes") 0)
          (t (kb-put 0 "kb_get_gpuprops" "buffer" (host-dev-arg-addr +kb-props+))
             (kb-put 0 "kb_get_gpuprops" "size" size)
             (let ((got (kb-call k "GET_GPUPROPS")) (at 0))
               (if (< got 0)
                   (progn (kb-say "GET_GPUPROPS" (- got)) 0)
                   ;; tokens: key << 2 | size code, then 1, 2, 4 or 8 bytes of value
                   (progn
                     (loop while (< (+ at 4) got)
                           do (let* ((tok (host-dev-arg-get32 (+ +kb-props+ at))) (bytes (ash 1 (logand tok 3))))
                                (when (and (= (ash tok -2) +kb-prop-product-id+) (= bytes 4))
                                  (setf (kb-product k) (host-dev-arg-get32 (+ +kb-props+ at 4))))
                                (setq at (+ at 4 bytes))))
                     1)))))))

(defun kb-setup (k)
  (declare (type kb k))
  (let ((csf (= (kb-frontend k) +kb-csf+)))
    (host-dev-arg-clear)
    (kb-put 0 "kb_set_flags" "create_flags" 0)
    (when (= (kb-try k "SET_FLAGS") 0) (return-from kb-setup 0))
    (unless csf
      (setf (kb-aux k) (host-mali-map (kb-fd k) +kb-tracking-handle+ +kb-page+ +kb-prot-none+))
      (when (= (kb-aux k) 0) (kb-say "the tracking page's mmap" (host-mali-errno)) (return-from kb-setup 0)))
    (when (= (kb-props k) 0) (return-from kb-setup 0))
    (let ((pid (kb-product k)))
      (unless (and (= (logand (ash pid -12) 15) +kb-model-arch+)
                   (logbitp (logand pid 15) +kb-model-product-majors+))
        (host-write-string "mali: the GPU's PRODUCT_ID ") (host-write-hex pid 4)
        (host-write-string " is not the model's (arch ") (host-write-dec +kb-model-arch+) (host-write-string ")")
        (host-newline)
        (return-from kb-setup 0)))
    (when csf
      (dotimes (i 2)
        (host-dev-arg-clear)
        (when (= i 1)
          (kb-put 0 "kb_cs_get_glb_iface" "max_group_num" 1)
          (kb-put 0 "kb_cs_get_glb_iface" "max_total_stream_num" 1)
          (kb-put 0 "kb_cs_get_glb_iface" "groups_ptr" (host-dev-arg-addr 1024))
          (kb-put 0 "kb_cs_get_glb_iface" "streams_ptr" (host-dev-arg-addr 1088)))
        (when (= (kb-try k "CS_GET_GLB_IFACE") 0) (return-from kb-setup 0)))
      (setf (kb-aux k) (host-mali-map (kb-fd k) +kb-user-reg-handle+ +kb-page+ +kb-prot-read+))
      (when (= (kb-aux k) 0) (kb-say "the user register page's mmap" (host-mali-errno)) (return-from kb-setup 0)))
    (when (or csf (>= (kb-minor k) +kb-jm-exec-init-minor+))
      (host-dev-arg-clear)
      (kb-put 0 "kb_mem_exec_init" "va_pages" +kb-exec-va-pages+)
      (when (= (kb-try k "MEM_EXEC_INIT") 0) (return-from kb-setup 0)))
    (host-dev-arg-clear)
    (kb-put 0 "kb_mem_jit_init" "va_pages" +kb-jit-va-pages+)
    (kb-put 0 "kb_mem_jit_init" "max_allocations" 255)
    (kb-put 0 "kb_mem_jit_init" "trim_level" (if csf 5 0))
    (let ((r (if (or csf (>= (kb-minor k) +kb-jm-jit-phys-minor+))
                 (progn (kb-put 0 "kb_mem_jit_init" "phys_pages" +kb-jit-va-pages+) (kb-call k "MEM_JIT_INIT"))
                 (kb-call k "MEM_JIT_INIT_11_5"))))
      (cond ((>= r 0) 1)
            ((and (not csf) (= r (- +kb-enomem+))) 1)
            (t (kb-say "MEM_JIT_INIT" (- r)) 0)))))

(defun kb-alloc (k pages)
  "SAME_VA memory of PAGES pages, read-write for both: its map (at the GPU address), or 0"
  (declare (type kb k) (type (unsigned-byte 32) pages))
  (host-dev-arg-clear)
  (kb-put 0 "kb_mem_alloc" "va_pages" pages)
  (kb-put 0 "kb_mem_alloc" "commit_pages" pages)
  (kb-put 0 "kb_mem_alloc" "flags" (logior +kb-mem-rw+ +kb-mem-same-va+))
  (if (= (if (= (kb-frontend k) +kb-csf+) (kb-try k "MEM_ALLOC_EX") (kb-try k "MEM_ALLOC")) 0)
      0
      (let ((m (host-mali-map (kb-fd k) (kb-get 0 "kb_mem_alloc_out" "gpu_va") (* pages +kb-page+) +kb-prot-rw+)))
        (when (= m 0) (kb-say "the cookie's mmap" (host-mali-errno)))
        m)))

(defun kb-queue (k)
  (declare (type kb k))
  (host-dev-arg-clear)
  (kb-put 0 "kb_cs_queue_group_create" "tiler_mask" 1)
  (kb-put 0 "kb_cs_queue_group_create" "fragment_mask" #xFFFFFFFFFFFFFFFF)
  (kb-put 0 "kb_cs_queue_group_create" "compute_mask" #xFFFFFFFFFFFFFFFF)
  (kb-put 0 "kb_cs_queue_group_create" "cs_min" 1)
  (kb-put 0 "kb_cs_queue_group_create" "priority" 1)                      ; KB_QUEUE_GROUP_PRIORITY_MEDIUM
  (kb-put 0 "kb_cs_queue_group_create" "tiler_max" 1)
  (kb-put 0 "kb_cs_queue_group_create" "fragment_max" 64)
  (kb-put 0 "kb_cs_queue_group_create" "compute_max" 64)
  (when (= (if (>= (kb-minor k) +kb-uk-group-112-minor+)
               (kb-try k "CS_QUEUE_GROUP_CREATE")
               (kb-try k "CS_QUEUE_GROUP_CREATE_1_18"))
           0)
    (return-from kb-queue 0))
  (setf (kb-group k) (kb-get 0 "kb_cs_group_out" "group_handle"))
  (setf (kb-ring k) (kb-alloc k 1))
  (when (= (kb-ring k) 0) (return-from kb-queue 0))
  (setf (kb-ring-va k) (host-mali-map-addr (kb-ring k) 0))
  (host-dev-arg-clear)
  (kb-put 0 "kb_cs_queue_register" "buffer_gpu_addr" (kb-ring-va k))
  (kb-put 0 "kb_cs_queue_register" "buffer_size" +kb-ring-bytes+)
  (when (= (kb-try k "CS_QUEUE_REGISTER") 0) (return-from kb-queue 0))
  (host-dev-arg-clear)
  (kb-put 0 "kb_cs_queue_bind" "buffer_gpu_addr" (kb-ring-va k))
  (kb-put 0 "kb_cs_queue_bind" "group_handle" (kb-group k))
  (when (= (kb-try k "CS_QUEUE_BIND") 0) (return-from kb-queue 0))
  (setf (kb-io k) (host-mali-map (kb-fd k) (host-dev-arg-get64 0) (* 3 +kb-page+) +kb-prot-rw+))
  (if (= (kb-io k) 0) (progn (kb-say "the user I/O pages' mmap" (host-mali-errno)) 0) 1))

(defun kb-put-word (k w)
  "one 64-bit instruction at the ring's insert offset"
  (declare (type kb k) (type (unsigned-byte 64) w))
  (host-mali-map-write64 (kb-ring k) (logand (kb-insert k) (1- +kb-ring-bytes+)) w)
  (setf (kb-insert k) (+ (kb-insert k) 8)))

(defun kb-publish (k)
  "the words put so far given to the firmware: 1, or 0"
  (declare (type kb k))
  (loop while (/= (logand (kb-insert k) 63) 0) do (kb-put-word k 0))   ; NOPs to 64 bytes
  (host-mali-barrier)
  (host-mali-map-write64 (kb-io k) (+ +kb-page+ +kb-io-insert+) (kb-insert k))
  (host-mali-barrier)
  (if (and (= (kb-kicked k) 1) (= (logand (host-mali-map-read32 (kb-io k) (+ (* 2 +kb-page+) +kb-io-active+)) 1) 1))
      (progn (host-mali-map-write32 (kb-io k) 0 1) 1)
      (progn (host-dev-arg-clear)
             (kb-put 0 "kb_cs_queue_kick" "buffer_gpu_addr" (kb-ring-va k))
             (setf (kb-kicked k) 1)
             (kb-try k "CS_QUEUE_KICK"))))

(defun kb-submit-jm (k jc core-req)
  "one atom, number 1, of the job chain at JC: 1, or 0"
  (declare (type kb k) (type (unsigned-byte 64) jc) (type (unsigned-byte 32) core-req))
  (host-dev-arg-clear)
  (let ((a 512))
    (kb-put a "kb_jm_atom" "jc" jc)
    (kb-put a "kb_jm_atom" "atom_number" 1)
    (kb-put a "kb_jm_atom" "core_req" core-req)
    (kb-put 0 "kb_jm_job_submit" "addr" (host-dev-arg-addr a))
    (kb-put 0 "kb_jm_job_submit" "nr_atoms" 1)
    (kb-put 0 "kb_jm_job_submit" "stride" (kmd-sizeof "kb_jm_atom"))
    (kb-try k "JOB_SUBMIT")))

(defun kb-wait (k ms)
  "the next event within MS: JM its event_code, CSF its notification type; -1 when none came"
  (declare (type kb k) (type (signed-byte 32) ms))
  (let ((n (host-mali-read (kb-fd k) +kb-ev+ (if (= (kb-frontend k) +kb-csf+) 64 24) ms)))
    (cond ((> n 0) (if (= (kb-frontend k) +kb-csf+)
                       (kb-get +kb-ev+ "kb_csf_notification" "type")
                       (kb-get +kb-ev+ "kb_jm_event" "event_code")))
          (t (when (< n 0) (kb-say "read of an event" (- n))) -1))))

(defun kb-close (k)
  (declare (type kb k))
  (when (>= (kb-fd k) 0)
    (host-mali-close (kb-fd k))
    (setf (kb-fd k) -1)))
