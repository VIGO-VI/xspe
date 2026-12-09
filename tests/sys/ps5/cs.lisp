;;;; cs.lisp - the PS5's GPU running compute programs in submission order (src/isel/rdnavk.lisp's dispatches).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; One command buffer, run by the PS5's command processor (src/sys/ps5/gpu.lisp):
;;;;   1. DISPATCH_DIRECT of 2 workgroups of 64 invocations in wave32 (the initiator's CS_W32_EN [15]): each
;;;;      stores 3 i + 7 to buffer A's dword i (buffer_store_dword, idxen, the V# in s[0:3]), i = v0 + 64 gx
;;;;      (the workgroup id x in s4, after the 4 user SGPRs: TGID_X_EN)
;;;;   2. DISPATCH_DIRECT of the same 2 x 64 in wave64: each loads A's dword i (buffer_load_dword, its V# in
;;;;      s[0:3]) and stores it + 1 to buffer B's dword i (the V# in s[4:7]): it sees what the first stored,
;;;;      so it runs after it, the first's stores in guest memory before it
;;;;   3. DISPATCH_DIRECT of 1 workgroup of 64 in wave32: v_cmpx_gt_u32 (48 > v0), then v_cmpx_lt_u32 (16 < v0)
;;;;      write EXEC alone ([RDNA1ISA] 6.2.2), the second where the first left the lane on: lanes 17..47
;;;;      store v0 + 64 to buffer C's dword v0, the others leave it
;;;;   4. DISPATCH_DIRECT of 1 workgroup of 64: buffer_store_format_xy of (v0, v0 + 64) to buffer D, its V#
;;;;      8_8 UINT (FORMAT 18, [MESARSRC]'s GFX10_FORMAT) of stride 2: two lanes' halves in each dword
;;;;   5. DISPATCH_DIRECT of 1 workgroup of 64: buffer_load_format_xy of D as the same 8_8 UINT, the two
;;;;      components stored to buffer E's dwords v0 and 64 + v0: a byte of another lane's dword each
;;;;   6. WRITE_DATA of a label (#x600DF00D) to memory: the CPU sees it with B, C, D and E written
;;;; The programs are RDNA's encodings (src/isa/rdna/encode.lisp, from the opcode tables); the registers
;;;; COMPUTE_* by Mesa's gfx103.json [MESAREGS]; the V#'s words by gfx10-rsrc.json [MESARSRC] (BASE_ADDRESS
;;;; word 0, STRIDE word 1 [29:16], NUM_RECORDS word 2, DST_SEL word 3). Each buffer starts #xDEAD0000 + i.

(in-package :sys.ps5)

(defconstant +a+ #x10500000)            ; 128 dwords
(defconstant +b+ #x10500400)            ; 128 dwords
(defconstant +label+ #x10500800)
(defconstant +c+ #x10500C00)            ; 64 dwords
(defconstant +cs3+ #x10302000)
(defconstant +d+ #x10500D00)            ; 32 dwords
(defconstant +cs4+ #x10303000)
(defconstant +e+ #x10501000)            ; 128 dwords
(defconstant +cs5+ #x10304000)
(defconstant +cs1+ #x10300000)
(defconstant +cs2+ #x10301000)
(defconstant +cb+ #x10200000)

(declaim (type u32 *at*))
(defparameter *at* 0)
(defun put (w) (declare (type u32 w)) (mem-write 32 *at* w :le) (setq *at* (+ *at* 4)) nil)

(defmacro rd (name &rest fields)
  "the RDNA instruction NAME with FIELDS (numbers, or constants of ISA.RDNA) at *AT*"
  (multiple-value-bind (w n)
      (apply #'isa.rdna::rdna-encode name
             (mapcar (lambda (f) (if (and (symbolp f) (not (keywordp f))) (symbol-value f) f)) fields))
    `(progn ,@(loop for i below n collect `(put ,(ldb (byte 32 (* 32 i)) w))))))

(defun sh (r v)
  "SET_SH_REG of one register R (its dword index, from #x2C00)"
  (declare (type u32 r v))
  (put (pm4-header #x76 2)) (put (- r #x2C00)) (put v))

(defun vsharp (reg base)
  "the V# of 128 dwords at BASE (stride 4) into the 4 registers from REG"
  (declare (type u32 reg base))
  (sh reg base) (sh (+ reg 1) (ash 4 16)) (sh (+ reg 2) 128)
  (sh (+ reg 3) (logior 4 (ash 5 3) (ash 6 6) (ash 7 9))))

(defun cs-store ()
  (setq *at* +cs1+)
  (rd s_lshl_b32 :sdst 5 :ssrc0 4 :ssrc1 134)                 ; s5 = gx << 6
  (rd v_add_nc_u32 :vdst 1 :src0 5 :vsrc1 0)                  ; v1 = i
  (rd v_mul_u32_u24 :vdst 2 :src0 131 :vsrc1 1)               ; v2 = 3 i
  (rd v_add_nc_u32 :vdst 2 :src0 135 :vsrc1 2)                ; v2 = 3 i + 7
  (rd buffer_store_dword :vdata 2 :vaddr 1 :srsrc 0 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd s_endpgm))

(defun cs-copy ()
  (setq *at* +cs2+)
  (rd s_lshl_b32 :sdst 9 :ssrc0 8 :ssrc1 134)                 ; s9 = gx << 6 (8 user SGPRs)
  (rd v_add_nc_u32 :vdst 1 :src0 9 :vsrc1 0)
  (rd buffer_load_dword :vdata 2 :vaddr 1 :srsrc 0 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd s_waitcnt :simm16 0)
  (rd v_add_nc_u32 :vdst 2 :src0 129 :vsrc1 2)                ; + 1
  (rd buffer_store_dword :vdata 2 :vaddr 1 :srsrc 1 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd s_endpgm))

(defun cs-cmpx ()
  (setq *at* +cs3+)
  (rd v_cmpx_gt_u32 :src0 176 :vsrc1 0)                       ; EXEC = 48 > v0
  (rd v_cmpx_lt_u32 :src0 144 :vsrc1 0)                       ; EXEC = 16 < v0, where it was on
  (rd v_add_nc_u32 :vdst 2 :src0 192 :vsrc1 0)                ; v2 = v0 + 64
  (rd buffer_store_dword :vdata 2 :vaddr 0 :srsrc 0 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd s_endpgm))

(defun cs-format ()
  (setq *at* +cs4+)
  (rd v_add_nc_u32 :vdst 2 :src0 128 :vsrc1 0)                ; v2 = v0
  (rd v_add_nc_u32 :vdst 3 :src0 192 :vsrc1 0)                ; v3 = v0 + 64
  (rd buffer_store_format_xy :vdata 2 :vaddr 0 :srsrc 0 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd s_endpgm))

(defun cs-format-load ()
  (setq *at* +cs5+)
  (rd buffer_load_format_xy :vdata 2 :vaddr 0 :srsrc 0 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd v_add_nc_u32 :vdst 1 :src0 192 :vsrc1 0)                ; v1 = v0 + 64
  (rd buffer_store_dword :vdata 2 :vaddr 0 :srsrc 1 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd buffer_store_dword :vdata 3 :vaddr 1 :srsrc 1 :idxen 1 :soffset isa.rdna::+src-null+)
  (rd s_endpgm))

(defun packets ()
  (setq *at* +cb+)
  ;; 1: wave32, 4 user SGPRs, TGID_X_EN
  (sh #x2E0C (ash +cs1+ -8)) (sh #x2E0D 0)
  (sh #x2E07 64) (sh #x2E08 1) (sh #x2E09 1)
  (sh #x2E13 (logior (ash 4 1) (ash 1 7)))
  (vsharp #x2E40 +a+)
  (put (pm4-header #x15 4)) (put 2) (put 1) (put 1) (put (logior #x8000 #x41))
  ;; 2: wave64, 8 user SGPRs, TGID_X_EN
  (sh #x2E0C (ash +cs2+ -8))
  (sh #x2E13 (logior (ash 8 1) (ash 1 7)))
  (vsharp #x2E40 +a+) (vsharp #x2E44 +b+)
  (put (pm4-header #x15 4)) (put 2) (put 1) (put 1) (put #x41)
  ;; 3: wave32, 4 user SGPRs, one workgroup
  (sh #x2E0C (ash +cs3+ -8))
  (sh #x2E13 (ash 4 1))
  (vsharp #x2E40 +c+)
  (put (pm4-header #x15 4)) (put 1) (put 1) (put 1) (put (logior #x8000 #x41))
  ;; 4: 8_8 UINT, stride 2, 64 records
  (sh #x2E0C (ash +cs4+ -8))
  (sh #x2E40 +d+) (sh #x2E41 (ash 2 16)) (sh #x2E42 64)
  (sh #x2E43 (logior 4 (ash 5 3) (ash 6 6) (ash 7 9) (ash 18 12)))
  (put (pm4-header #x15 4)) (put 1) (put 1) (put 1) (put #x41)
  ;; 5: D's V# as 4's, E's after it
  (sh #x2E0C (ash +cs5+ -8))
  (sh #x2E13 (ash 8 1))
  (vsharp #x2E44 +e+)
  (put (pm4-header #x15 4)) (put 1) (put 1) (put 1) (put #x41)
  ;; 6: the label, WRITE_DATA to memory (DST_SEL 5)
  (put (pm4-header #x37 4)) (put (ash 5 8)) (put +label+) (put 0) (put #x600DF00D)
  (floor (- *at* +cb+) 4))

(defun count-line (label x)
  (declare (type u64 x))
  (host-write-string label) (host-write-string " ") (host-write-udec x) (host-newline))

(defun show-dword (what base i)
  (declare (type u32 base i))
  (host-write-string what) (host-write-string " ") (host-write-udec i) (host-write-string " ")
  (host-write-hex (mem-read 32 (+ base (* 4 i)) :le) 8) (host-newline))

(define-entry main "main" ()
  (cs-store) (cs-copy) (cs-cmpx) (cs-format) (cs-format-load)
  (dotimes (i 128)
    (mem-write 32 (+ +a+ (* 4 i)) (logior #xDEAD0000 i) :le)
    (mem-write 32 (+ +b+ (* 4 i)) (logior #xDEAD0000 i) :le))
  (dotimes (i 64) (mem-write 32 (+ +c+ (* 4 i)) (logior #xDEAD0000 i) :le))
  (dotimes (i 32) (mem-write 32 (+ +d+ (* 4 i)) #xDEADDEAD :le))
  (dotimes (i 128) (mem-write 32 (+ +e+ (* 4 i)) (logior #xDEAD0000 i) :le))
  (mem-write 32 +label+ 0 :le)
  (if (/= (present:present-open 64 64 2) 0)
      (progn (host-write-string "SKIP: no Vulkan device") (host-newline))
      (progn
        (count-line "submit" (gpu-submit +cb+ (packets)))
        (count-line "dispatches" rdnavk:*ps5-dispatches*)
        (count-line "wave32" rdnavk:*ps5-dispatch-w32*)
        (count-line "dispatch skips" rdnavk:*ps5-dispatch-skips*)
        (count-line "why" rdnavk:*ps5-dispatch-why*)
        (count-line "failed op" rdnavk:*ps5-failed-op*)
        (show-dword "a" +a+ 0) (show-dword "a" +a+ 1) (show-dword "a" +a+ 63) (show-dword "a" +a+ 64)
        (show-dword "a" +a+ 127)
        (show-dword "b" +b+ 0) (show-dword "b" +b+ 1) (show-dword "b" +b+ 63) (show-dword "b" +b+ 64)
        (show-dword "b" +b+ 127)
        (show-dword "c" +c+ 0) (show-dword "c" +c+ 16) (show-dword "c" +c+ 17) (show-dword "c" +c+ 47)
        (show-dword "c" +c+ 48) (show-dword "c" +c+ 63)
        (show-dword "d" +d+ 0) (show-dword "d" +d+ 1) (show-dword "d" +d+ 31)
        (show-dword "e" +e+ 0) (show-dword "e" +e+ 1) (show-dword "e" +e+ 63) (show-dword "e" +e+ 64)
        (show-dword "e" +e+ 127)
        (show-dword "label" +label+ 0)
        (present:present-close))))
