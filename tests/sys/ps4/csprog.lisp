;; The GCN programs of cs.lisp: an image stored by a compute shader, LDS and s_barrier with stores to a buffer, and a
;; full-screen triangle that samples the image. After asm.lisp. isel_gcnair_val gives the same programs to Metal's tools
;; (tests/isel/gcnval.lisp).

(in-package :sys.ps4)

(defconstant +img+ #x10400000)          ; 16 x 16 RGBA16F, linear
(defconstant +buf+ #x10500000)          ; 128 dwords
(defconstant +cs1+ #x10300000)
(defconstant +cs2+ #x10301000)
(defconstant +vs+ #x10302000)
(defconstant +ps+ #x10303000)

(defun ds (op vdst addr d0 off)
  "ds_* OP: VDST, ADDR, DATA0, a 16-bit OFFSET"
  (declare (type u32 op vdst addr d0 off))
  (put (logior (ash 54 26) (ash op 18) off))
  (put (logior addr (ash d0 8) (ash vdst 24))))
(defun store-dword (vdata vindex srsrc offset)
  "buffer_store_dword VDATA, VINDEX (idxen), s[SRSRC..], OFFSET (soffset 0)"
  (declare (type u32 vdata vindex srsrc offset))
  (put (logior (ash 56 26) (ash 28 18) (ash 1 13) offset))
  (put (logior vindex (ash vdata 8) (ash (floor srsrc 4) 16) (ash 128 24))))

(defun cs-store ()
  (setq *at* +cs1+)
  (sop2 30 10 8 131) (sop2 30 11 9 131)                 ; s10 = gx << 3, s11 = gy << 3
  (vop3 349 2 256 +zero+ 10)                            ; v_sad_u32 v2, v0, 0, s10: x
  (vop3 349 3 257 +zero+ 11)                            ; y
  (vop1 6 4 258) (vop2 8 4 +lit+ 4) (put #x3D800000)    ; v4 = x * 0.0625
  (vop1 6 5 259) (vop2 8 5 +lit+ 5) (put #x3D800000)    ; v5 = y * 0.0625
  (sop2 30 12 9 129) (sop2 0 12 12 8)                   ; s12 = 2 gy + gx
  (vop1 6 6 12) (vop2 8 6 +lit+ 6) (put #x3E800000)     ; v6 = s12 * 0.25
  (vop1 1 7 +one+)
  (mimg 8 #xF 4 2 0 0)                                  ; image_store v[4:7], v[2:3], s[0:7]
  (endpgm))

(defun cs-lds ()
  (setq *at* +cs2+)
  (vop2 26 1 130 0)                                     ; v1 = v0 << 2
  (vop2 11 2 131 0)                                     ; v2 = 3 v0
  (ds 13 0 1 2 0)                                       ; ds_write_b32 v1, v2
  (sopp 12 0) (sopp 10 0)                               ; s_waitcnt, s_barrier
  (vop2 38 3 191 0)                                     ; v3 = 63 - v0
  (vop2 26 3 130 3)
  (ds 54 5 3 0 0)                                       ; ds_read_b32 v5, v3
  (sopp 12 0)
  (store-dword 5 0 0 0)
  (vopc 196 160 0)                                      ; v_cmp_gt_u32 vcc, 32, v0
  (sop1 36 12 +vcc+)                                    ; s_and_saveexec_b64 s[12:13], vcc
  (let ((skip (label)))
    (gcn-branch-to 8 0)                                     ; s_cbranch_execz (fixed below)
    (vop2 27 6 143 0)                                   ; v6 = v0 & 15
    (vop2 22 7 132 0)                                   ; v7 = v0 >> 4
    (mimg 0 1 8 6 4 0)                                  ; image_load v8, v[6:7], s[4:11] dmask r
    (sopp 12 0)
    (store-dword 8 0 0 256)
    (branch-fix skip (label)))
  (endpgm))

(defun vs-triangle-uv ()
  (setq *at* +vs+)
  (vop1 1 2 +lit+) (put #x40400000)
  (vopc #xC2 129 0) (vop2 0 1 +mone+ 2)
  (vopc #xC2 130 0) (vop2 0 3 +mone+ 2)
  (vop1 1 4 +zero+) (vop1 1 5 +one+)
  (vop2 3 7 +one+ 1) (vop2 8 7 +half+ 7)
  (vop2 3 8 +one+ 3) (vop2 8 8 +half+ 8)
  (exp4 12 1 3 4 5 1) (exp4 32 7 8 4 5 0)
  (endpgm))

(defun ps-texture ()
  (setq *at* +ps+)
  (interp 0 2 0 0 0) (interp 1 2 0 0 1) (interp 0 3 0 1 0) (interp 1 3 0 1 1)
  (mimg 32 #xF 4 2 0 8) (put #xBF8C0F70)
  (exp4 0 4 5 6 7 1)
  (endpgm))

(defun image-tsharp-word (i)
  "dword I of the image's T#"
  (declare (type u32 i))
  (case i
    (0 (ash +img+ -8)) (1 (logior (ash 12 20) (ash 7 26))) (2 (logior 15 (ash 15 14)))
    (3 (logior 4 (ash 5 3) (ash 6 6) (ash 7 9) (ash 8 20) (ash 9 28))) (4 (ash 15 13)) (otherwise 0)))
