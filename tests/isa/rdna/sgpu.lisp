;;;; sgpu.lisp - Samsung's sgpu against amdgpu (src/isa/rdna/sgpu.lisp) on a model that is not an Xclipse (gfx1033).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. The struct sizes: amdgpu's (kmd.lisp, what the steps pass) against
;;;;    sgpu's (sgpu_drm.h); the DRM core takes the larger (sgpu.lisp, item 2).
;;;;    The constants that differ.
;;;; 2. The identity check on the reference kernel: :amdgpu (the Steam Deck's
;;;;    answers) is refused as not an Xclipse; :sgpu (the 920's answers, the
;;;;    model being none) is taken; the chips of *sgpu-chips* by chip_rev.

(in-package :isa.rdna)

(dolist (p '(("drm_amdgpu_info_device" "sgpu_info_device") ("drm_amdgpu_info_hw_ip" "sgpu_info_hw_ip")
             ("drm_amdgpu_gem_va" "sgpu_gem_va")))
  (format t "~A: amdgpu ~D bytes, sgpu ~D~%" (first p) (second (amdgpu-struct (first p)))
          (second (amdgpu-struct (second p)))))
(format t "AMDGPU_GEM_CREATE_UNCACHED: amdgpu #x~X, sgpu #x~X~%"
        (amdgpu-constant "AMDGPU_GEM_CREATE_UNCACHED") (sgpu-constant "AMDGPU_GEM_CREATE_UNCACHED"))
(dolist (c *sgpu-constants*)
  (format t "  ~A ~X~%" (first c) (second c)))

(setq *amdgpu-ref-trace* nil)
(dolist (mode '(:amdgpu :sgpu))
  (setq *amdgpu-ref-mode* mode)
  (let ((g (make-amdgpu)))
    (format t "~(~A~): sgpu-open ~D~%" mode (sgpu-open g))
    (amdgpu-close g)))

(dolist (c *sgpu-chips*)
  (format t "chip_rev ~4,'0X....: Xclipse ~D (~A)~%" (first c) (second c) (third c)))
