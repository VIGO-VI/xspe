;;;; sgpu.lisp - Samsung's sgpu (the Xclipse kernel driver) as amdgpu's interface with its few differences.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; sgpu is Samsung's fork of amdgpu for the Exynos 2200 and later
;;;; [SGPU-S22] [SGPU-S24]. To user space it is amdgpu: the DRM driver name is
;;;; "amdgpu" (DRIVER_NAME), the node /dev/dri/renderD128, the ioctl numbers
;;;; 0x40-0x5c amdgpu's, the domains, VA ops, MTYPEs, CS chunks 1-9, CTX ops
;;;; and HW IP numbers amdgpu's. So the steps of kmd.lisp and the amdgpu
;;;; resolute run on it unchanged, and this file holds only what is
;;;; Samsung's:
;;;;
;;;; 1. The identity. PCI does not tell an Xclipse: sgpu is a platform driver
;;;;    (compatible "samsung-sgpu,samsung-sgpu"), and DEV_INFO's device_id is
;;;;    #x73A0 for every chip (sgpu_drv.c's "TODO: assign PCI device ID"),
;;;;    which is also in Navi 21's range. family is AMDGPU_FAMILY_VGH (144)
;;;;    for MGFX0 (the 920) and AMDGPU_FAMILY_MGFX (147) after it; chip_rev
;;;;    is GRBM_CHIP_REVISION, whose bits 31:16 (gen, mod) name the chip
;;;;    (*sgpu-chips*). SGPU-CHECK refuses another device by name, and a
;;;;    device that is not the build's Xclipse model.
;;;; 2. The struct sizes. sgpu's uapi header (sgpu_drm.h of the Linux 6.1
;;;;    tree, amdgpu_drm.h of the 5.10 one) has shorter structs than
;;;;    amdgpu's: drm_amdgpu_info_device ends at tcc_disabled_mask,
;;;;    drm_amdgpu_info_hw_ip has _pad for ip_discovery_version and
;;;;    userq_num_slots, drm_amdgpu_gem_va has no timeline fields (40 bytes).
;;;;    The DRM core (drm_ioctl.c: drm_ioctl matches the ioctl's number
;;;;    alone, copies in the caller's size, zero-fills or truncates to its
;;;;    own) takes amdgpu's larger structs, so kmd.lisp's ioctl numbers work
;;;;    on sgpu; what sgpu does not fill reads 0 (ip_discovery_version).
;;;;    The sgpu_* layouts below are sgpu's, for the layout test.
;;;; 3. The constants that differ (*sgpu-constants*): AMDGPU_GEM_CREATE_UNCACHED
;;;;    is bit 11 (amdgpu's bit 14; amdgpu's bit 11 is PREEMPTIBLE) and there
;;;;    is no COHERENT; Samsung's own ioctls and queries.
;;;; 4. The IP blocks: GFX and COMPUTE only (4 rings each); no DMA (SDMA),
;;;;    VCN, PSP or SMU. HW_IP_INFO's GFX version is 10.0 although the shader
;;;;    core is gfx11 (model xclipse920 ...): the shader ISA comes from the
;;;;    model, never from the HW IP version.
;;;;
;;;; The loading against Adreno's and Mali's (README.md, "Samsung Xclipse"):
;;;; Adreno has two kernels with two interfaces (KGSL's /dev/kgsl-3d0, msm's
;;;; DRM render node), so src/isa/adreno has its own kmd.lisp and resolute;
;;;; Mali has kbase (/dev/mali0) and panthor (DRM), again its own. sgpu is
;;;; amdgpu's interface, so it is a mode of the amdgpu steps (this file and
;;;; the reference kernel's :sgpu), with no resolute of its own.

(in-package :isa.rdna)

;;; ---- sgpu's struct layouts (Linux 6.1 sgpu_drm.h [SGPU-S24]) ---------------------------------------

(defamdgpu-struct sgpu_info_hw_ip
  (hw_ip_version_major :u32) (hw_ip_version_minor :u32) (capabilities_flags :u64)
  (ib_start_alignment :u32) (ib_size_alignment :u32) (available_rings :u32) (_pad :u32))
(defamdgpu-struct sgpu_gem_va
  (handle :u32) (_pad :u32) (operation :u32) (flags :u32)
  (va_address :u64) (offset_in_bo :u64) (map_size :u64))
(defamdgpu-struct sgpu_info_device
  (device_id :u32) (chip_rev :u32) (external_rev :u32) (pci_rev :u32)
  (family :u32) (num_shader_engines :u32) (num_shader_arrays_per_engine :u32) (gpu_counter_freq :u32)
  (max_engine_clock :u64) (max_memory_clock :u64)
  (cu_active_number :u32) (cu_ao_mask :u32) (cu_bitmap :u32 16)
  (enabled_rb_pipes_mask :u32) (num_rb_pipes :u32) (num_hw_gfx_contexts :u32) (_pad :u32)
  (ids_flags :u64) (virtual_address_offset :u64) (virtual_address_max :u64)
  (virtual_address_alignment :u32) (pte_fragment_size :u32) (gart_page_size :u32) (ce_ram_size :u32)
  (vram_type :u32) (vram_bit_width :u32) (vce_harvest_config :u32) (gc_double_offchip_lds_buf :u32)
  (prim_buf_gpu_addr :u64) (pos_buf_gpu_addr :u64) (cntl_sb_buf_gpu_addr :u64) (param_buf_gpu_addr :u64)
  (prim_buf_size :u32) (pos_buf_size :u32) (cntl_sb_buf_size :u32) (param_buf_size :u32)
  (wave_front_size :u32) (num_shader_visible_vgprs :u32) (num_cu_per_sh :u32) (num_tcc_blocks :u32)
  (gs_vgt_table_depth :u32) (gs_prim_buffer_depth :u32) (max_gs_waves_per_vgt :u32) (_pad1 :u32)
  (cu_ao_bitmap :u32 16)
  (high_va_offset :u64) (high_va_max :u64)
  (pa_sc_tile_steering_override :u32)
  (tcc_disabled_mask :u64))

;;; ---- what differs: constants, ioctls, the chips ---------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *sgpu-constants*
    '(("SGPU_DEVICE_ID" #x73A0)                   ; every Xclipse's DEV_INFO device_id
      ("AMDGPU_FAMILY_VGH" 144)                   ; MGFX0: the Xclipse 920
      ("AMDGPU_FAMILY_MGFX" 147)                  ; MGFX1 and later
      ("AMDGPU_GEM_CREATE_UNCACHED" #x800)        ; amdgpu: #x4000
      ("AMDGPU_GEM_OP_CACHESYNC" 7)
      ("AMDGPU_IDS_FLAGS_NON_IOCOHERENT" #x8)
      ("AMDGPU_CHUNK_ID_MEMTRACK_HTILE_WA" #xA)
      ("AMDGPU_CHUNK_ID_TIME" #x10)
      ("SGPU_INFO_KMD_VERSION" #x100)
      ("SGPU_INFO_GPU_PAGE_FAULTS" #x101)
      ;; Samsung's ioctls (DRM_COMMAND_BASE + nr), no amdgpu counterpart
      ("DRM_SGPU_GEM_CREATE" #x16)
      ("DRM_SGPU_INSTANCE_DATA" #x5d)
      ("DRM_AMDGPU_WGP_GATING" #x5e)
      ("DRM_SGPU_MEM_PROFILE_ADD" #x5f))
    "sgpu's constants that amdgpu has not or has with another value [SGPU-S24]")

  (defun sgpu-constant (name)
    (or (second (assoc name *sgpu-constants* :test #'string=))
        (error "sgpu: no constant ~A" name)))

  (defparameter *sgpu-chips*
    ;; (gen-mod xclipse soc-id): chip_rev bits 31:16 [SGPU-S22] [SGPU-S24] [RADVXCLIPSE]
    '((#x0060 920 "s5e9925") (#x0130 530 "s5e8845") (#x0160 0 "s5e9935")
      (#x0260 940 "s5e9945") (#x0230 540 "s5e8855") (#x0360 950 "s5e9955")
      (#x0330 550 "s5e8865") (#x0460 960 "s5e9965"))
    "the Xclipse chips by GRBM_CHIP_REVISION's gen and mod (0: the s5e9935, which was not sold)")

  (defun sgpu-model-chip-rev ()
    "the build's RDNA model's :chip-rev, or 0 when it is not an Xclipse"
    (or (getf (find-model (isa-model 'rdna)) :chip-rev) 0)))

(defmacro sgpu-const (name) (sgpu-constant name))
(defmacro sgpu-model-chip-rev-form () (sgpu-model-chip-rev))

(defmacro sgpu-chip-xclipse (gen-mod)
  "the Xclipse number of GEN-MOD (chip_rev bits 31:16), 0 for none"
  `(case ,gen-mod
     ,@(loop for (gm x) in *sgpu-chips* unless (= x 0) collect `(,gm ,x))
     (otherwise 0)))

;;; ---- the reference kernel's :sgpu answers (kmd.lisp, *amdgpu-ref-mode* :sgpu) ---------------------

(defun sgpu-ref-model (key default)
  "KEY of the build's Xclipse model (0 where the model does not know it), DEFAULT (the 920's) for another model"
  (let ((m (find-model (isa-model 'rdna))))
    (if (getf m :chip-rev) (or (getf m key) 0) default)))

(defun sgpu-ref-info (query ptr put)
  "answer AMDGPU_INFO QUERY at PTR as sgpu does, with the build's Xclipse model's values (the 920's when
   the model is not an Xclipse): PUT is (lambda (struct base field value))"
  (cond ((= query (amdgpu-const "AMDGPU_INFO_DEV_INFO"))
         (let ((s "drm_amdgpu_info_device"))
           (funcall put s ptr "device_id" (sgpu-const "SGPU_DEVICE_ID"))
           (funcall put s ptr "chip_rev" (sgpu-ref-model :chip-rev #x00600201))
           (funcall put s ptr "external_rev" (sgpu-ref-model :external-rev #x80))
           (funcall put s ptr "family" (sgpu-ref-model :kmd-family 144))
           (funcall put s ptr "num_shader_engines" (sgpu-ref-model :se 1))
           (funcall put s ptr "num_shader_arrays_per_engine" (sgpu-ref-model :sh-per-se 1))
           (funcall put s ptr "num_cu_per_sh" (sgpu-ref-model :cu-per-sh 6))
           (funcall put s ptr "cu_active_number" (sgpu-ref-model :cus 6))
           (funcall put s ptr "num_rb_pipes" (sgpu-ref-model :rbs 3))
           (funcall put s ptr "num_tcc_blocks" (sgpu-ref-model :tccs 4))
           (funcall put s ptr "max_engine_clock" (* 1000 (sgpu-ref-model :max-mhz 1306)))
           (funcall put s ptr "virtual_address_offset" #x00200000)
           (funcall put s ptr "virtual_address_max" #x1000000000)
           (funcall put s ptr "virtual_address_alignment" 4096)
           (funcall put s ptr "wave_front_size" 32)))
        ((= query (amdgpu-const "AMDGPU_INFO_HW_IP_INFO"))
         ;; gfx_v10_0's block: 10.0 whatever the shader core; sgpu's struct has no ip_discovery_version (0)
         (let ((s "drm_amdgpu_info_hw_ip"))
           (funcall put s ptr "hw_ip_version_major" 10)
           (funcall put s ptr "hw_ip_version_minor" 0)
           (funcall put s ptr "ib_start_alignment" 32)
           (funcall put s ptr "ib_size_alignment" 32)
           (funcall put s ptr "available_rings" #x0F)))
        ((= query (amdgpu-const "AMDGPU_INFO_TIMESTAMP"))
         (amdgpu-ref-set ptr 8 1000000))))

;;; ---- the identity check ------------------------------------------------------------------------------

(defun sgpu-check (g)
  "after AMDGPU-OPEN and AMDGPU-QUERY-INFO: 1 when G is an Xclipse (and the build's, if the model is one), else 0"
  (declare (type amdgpu g))
  (let* ((rev (amdgpu-chip-rev g))
         (gm (logand (ash rev -16) #xFFFF))
         (x (sgpu-chip-xclipse gm))
         (want (sgpu-model-chip-rev-form)))
    (declare (type u32 rev gm want) (type (signed-byte 32) x))
    (cond ((or (/= (amdgpu-device-id g) (sgpu-const "SGPU_DEVICE_ID"))
               (and (/= (amdgpu-family g) (sgpu-const "AMDGPU_FAMILY_VGH"))
                    (/= (amdgpu-family g) (sgpu-const "AMDGPU_FAMILY_MGFX"))))
           (host-write-string "sgpu: the amdgpu device is not an Xclipse (device id 0x")
           (host-write-hex (amdgpu-device-id g) 4)
           (host-write-string ", family ")
           (host-write-dec (amdgpu-family g))
           (host-write-string "; an Xclipse is 0x73A0, family 144 or 147)")
           (host-newline)
           0)
          ((= x 0)
           (host-write-string "sgpu: an Xclipse of no known chip (chip_rev 0x")
           (host-write-hex rev 8)
           (host-write-string ")")
           (host-newline)
           0)
          ((and (/= want 0) (/= gm (logand (ash want -16) #xFFFF)))
           (host-write-string "sgpu: the device is an Xclipse ")
           (host-write-dec x)
           (host-write-string ", not this build's model (chip_rev 0x")
           (host-write-hex want 8)
           (host-write-string ")")
           (host-newline)
           0)
          (t
           (host-write-string "sgpu: Xclipse ")
           (host-write-dec x)
           (host-write-string " (chip_rev 0x")
           (host-write-hex rev 8)
           (host-write-string ", family ")
           (host-write-dec (amdgpu-family g))
           (host-write-string ", ")
           (host-write-dec (amdgpu-cu-count g))
           (host-write-string " CUs, HW IP ")
           (host-write-dec (amdgpu-gc-major g))
           (host-write-string ".")
           (host-write-dec (amdgpu-gc-minor g))
           (host-write-string ", shader ISA gfx11)")
           (host-newline)
           1))))

(defun sgpu-open (g)
  "open the amdgpu render node sgpu provides, query it and check it is an Xclipse -> 1 or 0"
  (declare (type amdgpu g))
  (if (= (amdgpu-open g) 0)
      (progn (host-write-string "sgpu: no Xclipse (sgpu's DRM name is amdgpu, and no amdgpu node opened)")
             (host-newline)
             0)
      (if (and (= (amdgpu-query-info g) 1) (= (sgpu-check g) 1))
          1
          (progn (amdgpu-close g) 0))))
