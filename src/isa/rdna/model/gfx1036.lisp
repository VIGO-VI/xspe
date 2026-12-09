;;;; gfx1036.lisp - the RDNA model gfx1036: Raphael and Granite Ridge's integrated GPU (RDNA 2, GC 10.3.6).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The GPU of AMD's Ryzen 7000 and 9000 desktop processors (Raphael, Granite
;;;; Ridge: "Radeon 610M"), an RDNA 2 (gfx10.3) part with the instruction set of
;;;; gfx1030: RDNA 2's opcode table and the ATC probes. Linux's amdgpu calls it
;;;; AMDGPU_FAMILY_GC_10_3_6, 149 [LNXAMDGPU-UAPI]; LLVM's processor is gfx1036
;;;; [LLVMAMDGPU]. Raphael's PCI id is 1002:164E [PCIIDS]; Granite Ridge's,
;;;; 1002:13C0, and its 2 CUs were read on a Ryzen 9000 (lspci; AMDGPU_INFO's
;;;; DEV_INFO: family 149, cu_active_number 2). The family, not the id, says that a
;;;; render node is this model's (kmd.lisp, AMDGPU-OPEN): both chips are GC 10.3.6.
;;;;
;;;; It is the raw AMD host's default (XSPE_GPU=amdgpu): on a desktop, the
;;;; integrated GPU usually drives no screen, so the kit's work on it does not
;;;; share a GPU with the desktop's compositor.

(in-package :isa.rdna)

(defmodel gfx1036 :family rdna :isa rdna
  :doc "RDNA 2 (gfx10.3.6, Raphael / Granite Ridge: Radeon 610M)"
  :features (:bvh :dot :image-msaa-load :global-addtid :atomic-csub :fma-legacy)
  :opcodes :rdna2
  :opcodes-add (:atc)
  :vgpr-granule-wave64 8
  :amdgpu-family 149
  :processor "gfx1036")
