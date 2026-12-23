;; The PS4's GPU sampling textures (src/isel/pm4vktx.lisp, amdspvt.lisp's image_sample): a 64 x 64
;; 8_8_8_8 texture laid out in tile mode 14 (2D thin: isa.pm4:tile-offset), its texel (x, y) =
;; (4x, 4y, 255 on odd 8 x 8 checks, 255), drawn full-screen on a 256 x 128 target through a
;; hand-assembled vertex shader (the triangle's UV as param 0) and pixel shader (v_interp of the UV,
;; image_sample with the T# in s[0:7] and the S# in s[8:11], point sampling, clamped); then a linear
;; 8 x 8 BC1 texture (blue blocks) over the top-right quarter; then in the bottom-left corner a quad whose UV its
;; vertex shader samples from a texture of its own (image_sample_lz, its T# in s[4:11], its S# in s[12:15]). Pixels printed (tex.out), the frame
;; in tex.ppm. T#/S# as [AMDCI] 8.2.5; encodings asm.lisp.

(in-package :sys.ps4)

(defconstant +rt+ #x10000000)
(defconstant +tex+ #x10400000)          ; the tiled texture
(defconstant +bc1+ #x10500000)          ; the BC1 texture
(defconstant +uvs+ #x10600000)          ; the vertex shader's texture: every texel the UV of texel (20, 40)
(defconstant +vs+ #x10300000)
(defconstant +vsq+ #x10301000)
(defconstant +ps+ #x10302000)
(defconstant +vsl+ #x10303000)
(defconstant +vbq+ #x10304000)
(defconstant +cb+ #x10200000)
(defconstant +mode+ 14)

(defun vs-triangle-uv ()
  "the full-screen triangle; param 0 = ((x + 1) / 2, (y + 1) / 2)"
  (setq *at* +vs+)
  (vop1 1 2 +lit+) (put #x40400000)                     ; v_mov_b32 v2, 3.0
  (vopc #xC2 129 0)                                     ; v_cmp_eq_u32 vcc, 1, v0
  (vop2 0 1 +mone+ 2)                                   ; v_cndmask_b32 v1, -1.0, v2
  (vopc #xC2 130 0)
  (vop2 0 3 +mone+ 2)                                   ; v3 = y
  (vop1 1 4 +zero+) (vop1 1 5 +one+)
  (vop2 3 7 +one+ 1) (vop2 8 7 +half+ 7)                ; v7 = (x + 1) * 0.5
  (vop2 3 8 +one+ 3) (vop2 8 8 +half+ 8)                ; v8 = (y + 1) * 0.5
  (exp4 12 1 3 4 5 1)
  (exp4 32 7 8 4 5 0)
  (endpgm))

(defun vs-fetch-uv ()
  "positions from the V# in s[0:3]; param 0 = ((x + 1) / 2, (y + 1) / 2) as well"
  (setq *at* +vsq+)
  (put (logior (ash #x38 26) (ash 3 18) (ash 1 13)))    ; buffer_load_format_xyzw v[1:4], v0, s[0:3] idxen
  (put (logior 0 (ash 1 8) (ash 0 16) (ash 128 24)))
  (put #xBF8C0F70)
  (vop2 3 7 +one+ 1) (vop2 8 7 +half+ 7)
  (vop2 3 8 +one+ 2) (vop2 8 8 +half+ 8)
  (exp4 12 1 2 3 4 1)
  (exp4 32 7 8 3 4 0)
  (endpgm))

(defun vs-sample-uv ()
  "positions from the V# in s[0:3]; param 0 = the texture of s[4:11] and s[12:15] at (0.5, 0.5)"
  (setq *at* +vsl+)
  (put (logior (ash #x38 26) (ash 3 18) (ash 1 13)))    ; buffer_load_format_xyzw v[1:4], v0, s[0:3] idxen
  (put (logior 0 (ash 1 8) (ash 0 16) (ash 128 24)))
  (vop1 1 9 +half+) (vop1 1 10 +half+)
  (mimg 39 #xF 5 9 4 12)                                ; image_sample_lz v[5:8], v[9:10], s[4:11], s[12:15]
  (put #xBF8C0F70)
  (exp4 12 1 2 3 4 1)
  (exp4 32 5 6 7 8 0)
  (endpgm))

(defun ps-texture ()
  (setq *at* +ps+)
  (interp 0 2 0 0 0) (interp 1 2 0 0 1)                 ; v2 = u
  (interp 0 3 0 1 0) (interp 1 3 0 1 1)                 ; v3 = v
  (mimg 32 #xF 4 2 0 8)                                 ; image_sample v[4:7], v[2:3], s[0:7], s[8:11] dmask xyzw
  (put #xBF8C0F70)                                      ; s_waitcnt vmcnt(0)
  (exp4 0 4 5 6 7 1)
  (endpgm))

(defun texel (x y)
  (declare (type u32 x y))
  (logior (* 4 x) (ash (* 4 y) 8) (ash (if (logbitp 0 (+ (floor x 8) (floor y 8))) 255 0) 16) (ash 255 24)))

(defun aligned (n a) (declare (type u32 n a)) (* a (floor (+ n a -1) a)))

(defun tsharp (reg address dfmt w h pitch mode)
  "the T# of a 2D texture into the 8 user data registers from REG"
  (declare (type u32 reg address dfmt w h pitch mode))
  (sh reg (ash address -8)) (sh (+ reg 1) (ash dfmt 20))
  (sh (+ reg 2) (logior (- w 1) (ash (- h 1) 14)))
  (sh (+ reg 3) (logior 4 (ash 5 3) (ash 6 6) (ash 7 9) (ash mode 20) (ash 9 28)))
  (sh (+ reg 4) (ash (- pitch 1) 13)) (sh (+ reg 5) 0) (sh (+ reg 6) 0) (sh (+ reg 7) 0))

(defun ssharp (reg)
  "the S# into the 4 user data registers from REG"
  (declare (type u32 reg))
  ;; the S#: clamp to the last texel, point filters, no mips
  (sh reg (logior 2 (ash 2 3) (ash 2 6))) (sh (+ reg 1) 0) (sh (+ reg 2) 0) (sh (+ reg 3) 0))

(defun draw-packets (vs vb n prim tex dfmt w h pitch mode)
  (declare (type u32 vs vb n prim tex dfmt w h pitch mode))
  (setq *at* +cb+)
  (sh #x2C48 (ash vs -8)) (sh #x2C49 0)
  (sh #x2C08 (ash +ps+ -8)) (sh #x2C09 0)
  (sh #x2C4C vb) (sh #x2C4D (ash 16 16)) (sh #x2C4E 4) (sh #x2C4F (logior (ash 14 15) (ash 7 12)))
  (tsharp #x2C0C tex dfmt w h pitch mode) (ssharp #x2C14)
  (tsharp #x2C50 +uvs+ 10 8 8 64 8) (ssharp #x2C58)     ; the vertex shader's
  (ctx #xA318 (ash +rt+ -8)) (ctx #xA319 31) (ctx #xA31A (- (floor (* 256 128) 64) 1))
  (ctx #xA31C (ash #xA 2)) (ctx #xA08E #xF)
  (ctx #xA10F (f32-bits 128.0)) (ctx #xA110 (f32-bits 128.0))
  (ctx #xA206 #x43F)                                    ; PA_CL_VTE_CNTL: viewport scales, offsets on
  (ctx #xA111 (f32-bits 64.0)) (ctx #xA112 (f32-bits 64.0))
  (ctx #xA113 (f32-bits 1.0)) (ctx #xA114 0)
  (ctx #xA00C 0) (ctx #xA00D (logior 256 (ash 128 16)))
  (ctx #xA1B3 2)
  (ucfg #xC242 prim)
  (put (pm4-header #x2D 2)) (put n) (put 2)
  (floor (- *at* +cb+) 4))

(defun report ()
  (count-line "draws" (present:rp-draws (present:rh-ctx)))
  (count-line "skips" (present:rp-skips (present:rh-ctx)))
  (count-line "why" (present:rp-why (present:rh-ctx)))
  (count-line "ps walk" (isel:gw-why sys.ps4::*ps-walk*))
  (count-line "images" (isel:gw-nimg sys.ps4::*ps-walk*))
  (count-line "failed op" (present:rp-failed-op (present:rh-ctx)))
  (count-line "uploads" (present:pc-tex-uploads (present:rp-pc (present:rh-ctx))))
  (count-line "units failed" (present:pc-tex-failed (present:rp-pc (present:rh-ctx)))))

(define-entry main "main" ()
  (vs-triangle-uv) (vs-fetch-uv) (vs-sample-uv) (ps-texture)
  (setq *at* +vbq+)
  (vtx 0.0 -1.0) (vtx 1.0 -1.0) (vtx 0.0 0.0) (vtx 1.0 0.0)
  (vtx -1.0 0.5) (vtx -0.5 0.5) (vtx -1.0 1.0) (vtx -0.5 1.0)
  (dotimes (i 512) (mem-write 32 (+ +uvs+ (* 4 i)) (logior 82 (ash 161 8) (ash 255 24)) :le))
  (let ((pitch (aligned 64 (tile-pitch-align +mode+ 32))) (rows (aligned 64 (tile-height-align +mode+ 32))))
    (declare (type u32 pitch rows))
    (count-line "pitch" pitch)
    (count-line "rows" rows)
    (dotimes (y 64)
      (dotimes (x 64)
        (mem-write 32 (+ +tex+ (tile-offset +mode+ 32 x y pitch rows)) (texel x y) :le)))
    ;; BC1: four blocks of colour 0 = blue (5_6_5 #x001F), every index 0
    (dotimes (b 4)
      (mem-write 32 (+ +bc1+ (* 8 b)) #x001F :le) (mem-write 32 (+ +bc1+ (* 8 b) 4) 0 :le))
    (if (/= (present:present-open 256 128 2) 0)
        (progn (host-write-string "SKIP: no GPU device") (host-newline))
        (progn
          (display-register 0 +rt+ #x80002200 1 256 128 256)
          (count-line "submit" (gpu-submit +cb+ (draw-packets +vs+ +vbq+ 3 4 +tex+ 10 64 64 pitch +mode+)))
          (report)
          (count-line "submit" (gpu-submit +cb+ (draw-packets +vsq+ +vbq+ 4 6 +bc1+ 35 8 8 8 8)))
          (report)
          (count-line "submit" (gpu-submit +cb+ (draw-packets +vsl+ (+ +vbq+ 64) 4 6 +tex+ 10 64 64 pitch +mode+)))
          (report)
          (display-flip 0 1)
          (count-line "shown" *dsp-shown*)
          ;; pixel (px, py) samples texel (px / 4, py / 2)
          (show "texel (1,1) at (6,3)" (present:rh-pixel 6 3))
          (show "texel (10,2) at (42,5)" (present:rh-pixel 42 5))
          (show "texel (20,40) at (82,81)" (present:rh-pixel 82 81))
          (show "texel (63,63) at (254,127)" (present:rh-pixel 254 127))
          (show "bc1 (200,30)" (present:rh-pixel 200 30))
          (show "the sampled UV's texel (20,40) at (4,100)" (present:rh-pixel 4 100))
          (show "the sampled UV's texel (20,40) at (60,124)" (present:rh-pixel 60 124))
          (present:rh-dump "tex.ppm")
          (present:present-close)))))
