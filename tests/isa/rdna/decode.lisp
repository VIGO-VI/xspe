;;;; decode.lisp - the RDNA decoder on llvm-mc's gfx1030 words (after dectable.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Instructions assembled by LLVM 19.1.7 `llvm-mc --triple=amdgcn
;;;; -mcpu=gfx1030 -show-encoding` [LLVMMC-AMDGPU] (the bytes in the
;;;; comments): each one's name and length in dwords, with a literal,
;;;; DPP16, DPP8, SDWA, a VOP3 literal, NSA.

(in-package :isa.rdna)

(llvm "s_add_u32 s0, s1, 0x12345678" #x01 #xff #x00 #x80 #x78 #x56 #x34 #x12)
(llvm "s_mov_b32 s0, 0x12345678" #xff #x03 #x80 #xbe #x78 #x56 #x34 #x12)
(llvm "s_cmp_eq_u32 s0, 0x12345678" #x00 #xff #x06 #xbf #x78 #x56 #x34 #x12)
(llvm "s_setreg_imm32_b32 hwreg(HW_REG_MODE), 5" #x01 #xf8 #x80 #xba #x05 #x00 #x00 #x00)
(llvm "s_endpgm" #x00 #x00 #x81 #xbf)
(llvm "v_add_f32_e32 v0, 0x40490fdb, v1" #xff #x02 #x00 #x06 #xdb #x0f #x49 #x40)
(llvm "v_fmamk_f32 v0, v1, 0x40490fdb, v2" #x01 #x05 #x00 #x58 #xdb #x0f #x49 #x40)
(llvm "v_mov_b32_dpp v0, v1 quad_perm:[1,0,3,2]" #xfa #x02 #x00 #x7e #x01 #xb1 #x00 #xff)
(llvm "v_mov_b32_dpp v0, v1 dpp8:[7,6,5,4,3,2,1,0]" #xe9 #x02 #x00 #x7e #x01 #x77 #x39 #x05)
(llvm "v_add_f32_sdwa v0, v1, v2 dst_sel:WORD_1" #xf9 #x04 #x00 #x06 #x01 #x05 #x00 #x06)
(llvm "v_fma_f32 v0, v1, 0x40490fdb, v2" #x00 #x00 #x4b #xd5 #x01 #xff #x09 #x04 #xdb #x0f #x49 #x40)
(llvm "v_pk_add_f16 v0, v1, 0x1234" #x00 #x40 #x0f #xcc #x01 #xff #x01 #x18 #x34 #x12 #x00 #x00)
(llvm "v_add_f32_e64 v0, -v1, |v2|" #x00 #x02 #x03 #xd5 #x01 #x05 #x02 #x20)
(llvm "v_mov_b32_e64 v0, v1" #x00 #x00 #x81 #xd5 #x01 #x01 #x00 #x00)
(llvm "v_cmp_lt_f32_e64 s0, v1, v2" #x00 #x00 #x01 #xd4 #x01 #x05 #x02 #x00)
(llvm "v_interp_p1_f32_e64 v0, v1, attr0.x" #x00 #x00 #x00 #xd6 #x00 #x02 #x02 #x00)
(llvm "image_sample v[0:3], [v4, v6, v8], s[0:7], s[8:11] dim:3D" #x12 #x0f #x80 #xf0 #x04 #x00 #x40 #x00
      #x06 #x08 #x00 #x00)
(llvm "image_bvh_intersect_ray v[4:7], v[9:19], s[4:7]" #x01 #x9f #x98 #xf1 #x09 #x04 #x01 #x00)
(llvm "exp mrt0 v0, v1, v2, v3 done vm" #x0f #x18 #x00 #xf8 #x00 #x01 #x02 #x03)
(llvm "global_load_dword v0, v[2:3], off" #x00 #x80 #x30 #xdc #x02 #x00 #x7d #x00)
