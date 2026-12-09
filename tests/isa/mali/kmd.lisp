;;;; kmd.lisp - kbase's structs and numbers against the reference's checks, and the steps against the reference kbase.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Every ioctl number and struct size [MALISX2] asserts (uapi.h, uapi_jm.h: KB_CHECK_SIZE and the
;;;; _Static_asserts of the numbers the blob was seen issuing) against src/isa/mali/kmd.lisp's. Then the
;;;; steps on the reference kernels: none (no /dev/mali0), the model's own frontend (each ioctl printed,
;;;; a queue made and a word published, or an atom submitted, an event waited for), the other frontend
;;;; (refused, naming both).

(in-package :isa.mali)

(defparameter *asserted*
  '(("SET_FLAGS" #x40048001) ("GET_GPUPROPS" #x40108003) ("MEM_ALLOC" #xc0208005) ("MEM_FREE" #x40088007)
    ("MEM_EXEC_INIT" #x40088026) ("MEM_JIT_INIT" #x4018800e) ("CS_GET_GLB_IFACE" #xc0188033)
    ("VERSION_CHECK" #xc0048034) ("MEM_ALLOC_EX" #xc040803b) ("CS_QUEUE_GROUP_CREATE" #xc070803a)
    ("CS_QUEUE_GROUP_CREATE_1_18" #xc028803a) ("CS_QUEUE_GROUP_TERMINATE" #x4008802b)
    ("CS_TILER_HEAP_INIT" #xc0188030) ("CS_EVENT_SIGNAL" #x802c) ("FENCE_VALIDATE" #x40048019)
    ("KCPU_QUEUE_ENQUEUE" #x4010802f) ("JM_VERSION_CHECK" #xc0048000) ("JOB_SUBMIT" #x40108002)
    ("POST_TERM" #x8004) ("MEM_JIT_INIT_11_5" #x4010800e)))
(defparameter *sizes*
  '(("kb_version_check" 4) ("kb_set_flags" 4) ("kb_get_gpuprops" 16) ("kb_mem_alloc" 32) ("kb_mem_alloc_ex" 64)
    ("kb_mem_free" 8) ("kb_mem_exec_init" 8) ("kb_mem_jit_init" 24) ("kb_mem_jit_init_11_5" 16)
    ("kb_cs_get_glb_iface" 24) ("kb_cs_queue_register" 16) ("kb_cs_queue_kick" 8) ("kb_cs_queue_bind" 16)
    ("kb_cs_queue_terminate" 8) ("kb_cs_queue_group_create" 112) ("kb_cs_queue_group_create_1_18" 40)
    ("kb_cs_queue_group_term" 8) ("kb_cs_tiler_heap_init" 24) ("kb_cs_tiler_heap_term" 8)
    ("kb_kcpu_queue_new" 8) ("kb_kcpu_queue_enqueue" 16) ("kb_fence_validate" 4) ("kb_csf_notification" 64)
    ("kb_jm_job_submit" 16) ("kb_jm_atom" 64) ("kb_jm_event" 24)))

(let ((bad 0))
  (dolist (a *asserted*)
    (unless (= (kb-ioctl-number (first a)) (second a))
      (incf bad) (format t "BAD ~A: ~8,'0X, the reference asserts ~8,'0X~%" (first a) (kb-ioctl-number (first a)) (second a))))
  (dolist (s *sizes*)
    (unless (= (second (kmd-struct (first s))) (second s))
      (incf bad) (format t "BAD ~A: ~D bytes, the reference's ~D~%" (first s) (second (kmd-struct (first s))) (second s))))
  (format t "~D ioctl numbers, ~D struct sizes against [MALISX2]'s asserts: ~D wrong~%" (length *asserted*)
          (length *sizes*) bad)
  (format t "kb_jm_atom: core_req at ~D, renderpass_id at ~D; kb_csf_notification's error at ~D~%"
          (kmd-off "kb_jm_atom" "core_req") (kmd-off "kb_jm_atom" "renderpass_id")
          (kmd-off "kb_csf_notification" "error")))

(defun run (kernel)
  (setq *kb-kernel* kernel *kb-maps* nil *kb-ref-pending* nil *kb-ref-events* 0)
  (format t "~%model ~(~A~), the reference kernel ~(~A~):~%" (mali-model) kernel)
  (let ((k (make-kb)))
    (and (= (kb-open k "/dev/mali0") 1)
         (= (kb-handshake k) 1)
         (progn (format t "UK minor ~D~%" (kb-minor k)) (= (kb-setup k) 1))
         (progn (format t "PRODUCT_ID ~4,'0X~%" (kb-product k)) t)
         (if (= (kb-frontend k) +kb-csf+)
             (and (= (kb-queue k) 1)
                  (progn (kb-put-word k (mali-cs "CS MOVE32" ("Destination" 6) ("Immediate" 3)))
                         (= (kb-publish k) 1))
                  (format t "published ~D bytes; event ~D~%" (kb-insert k) (kb-wait k 1000)))
             (let ((m (kb-alloc k 1)))
               (and (/= m 0) (= (kb-submit-jm k (host-mali-map-addr m 0) 2) 1)
                    (format t "submitted; event ~D~%" (kb-wait k 1000))))))
    (kb-close k)))

(run :none)
(run (mali-frontend))
(run (if (eq (mali-frontend) :csf) :jm :csf))

;; the second path: panthor or panfrost on a render node, as PanVK opens them
(defun run-drm (kernel)
  (setq *kb-kernel* kernel *kb-maps* nil)
  (format t "~%model ~(~A~), a render node of the reference ~(~A~):~%" (mali-model) kernel)
  (let ((d (make-pd)))
    (and (= (pd-open d) 1)
         (= (pd-check d) 1)
         (progn (format t "GPU ~8,'0X~%" (pd-gpu d)) (= (pd-context d) 1))
         (let ((bo (pd-alloc d 4096)))
           (and (>= bo 0)
                (progn (when (= (pd-driver d) +pd-panthor+)
                         (host-mali-map-write64 (aref (pd-map d) bo) 0 (mali-cs "CS MOVE32" ("Destination" 6) ("Immediate" 3))))
                       (= (pd-submit d bo 8 0) 1))
                (= (pd-wait d 1000) 1)
                (format t "buffer ~D at ~X, submitted and waited for~%" bo (aref (pd-va d) bo)))))
    (pd-close d)))

(run-drm :none)
(run-drm (if (eq (mali-frontend) :csf) :panthor :panfrost))
(run-drm (if (eq (mali-frontend) :csf) :panfrost :panthor))
