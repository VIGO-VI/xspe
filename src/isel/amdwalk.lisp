;;;; amdwalk.lisp - the AMD program walk: a program's words, and the registers a translator reads.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; GCN's and RDNA's share this reading (src/isa/gcn, src/isa/rdna): the trace of instructions run, the
;;;; SGPRs and VGPRs each writes, the scalar ALU's effect on them, the table of user SGPRs and the
;;;; buffers a vector memory instruction reads. The SPIR-V emitter (amdspvt.lisp) and an AIR pair read
;;;; the same walk, and so does the machine's own glue, so no host owns it: src/isel/files.cmake loads
;;;; it with every pair of the family, before the guest's own reading.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(gcn-walk make-gcn-walk gw-n gw-hash gw-failed gw-table gw-tn gw-nbuf gw-buf-addr gw-buf-bytes gw-buf-slot
            gw-nimg gw-img gw-img-shadow gw-stage gw-why gcn-walk-program gw-buf-wr gw-nsto gw-sto gw-sto-wr gw-sgpr
            gw-isa gw-salu gw-salu-rdna amd-user-sgprs
            +gcn-table-dwords+ +gcn-data-buffers+ +gcn-rect-indices+)))

;; the ISA is in the build: its semantics are the walk's, and no pair has to be loaded
(defconstant +gcn-table-dwords+ 2048)      ; one stage's table
(defconstant +gcn-data-buffers+ 4096)      ; the first dword of the buffers in a draw's data
(defconstant +gcn-rect-indices+ 2047)

;;; ---- the ISAs' readings ------------------------------------------------------------------------------

(defun amd-user-sgprs (isa)
  "the user SGPRs at the start of a stage's table"
  (declare (type u8 isa) (ignorable isa))
  (amd-isa-case isa 16 32))

(defun amd-afmt (isa lo hi)
  "the shared family (GFMT) of the instruction LO HI"
  (declare (type u8 isa) (type u32 lo hi) (ignorable isa hi))
  (amd-isa-case isa (gcn-afmt lo) (rdna-afmt lo hi)))

(defun amd-decode (isa lo hi)
  "the opcode index (the ISA's table's) of LO HI, -1 for none"
  (declare (type u8 isa) (type u32 lo hi) (ignorable isa))
  (amd-isa-case isa (gcn-decode* lo hi) (rdna-decode* lo hi)))

(defun amd-dwords (isa lo hi)
  "the dwords of the instruction LO HI with its literal (or extension word)"
  (declare (type u8 isa) (type u32 lo hi) (ignorable isa hi))
  (amd-isa-case isa (gcn-insn-dwords lo) (rdna-dwords* lo hi)))

(defun amd-tail (isa at lo hi)
  "the instruction at AT's literal (RDNA: or its SDWA or DPP word), 0 for none"
  (declare (type u8 isa) (type u32 at lo hi) (ignorable isa hi))
  (amd-isa-case isa (gcn-literal at lo) (rdna-tail-word at lo hi)))

;;; ---- the walk ---------------------------------------------------------------------------------------

(defmacro gw-max () 1024)

(defstruct (gcn-walk (:conc-name gw-))
  (stage 0 :type u8)                    ; 0 vertex, 1 fragment, 2 compute
  (isa 0 :type u8)                      ; +amd-gfx7+, +amd-gfx10+
  ;; RDNA: the SGPRs whose values the walk does not know (a lane mask EXEC or a compare left, what a
  ;; vector instruction wrote), SCC likewise
  (vary (make-array 128 :element-type '(unsigned-byte 8) :initial-element 0) :type (simple-array (unsigned-byte 8) (128)))
  (scc-vary 0 :type u32)
  ;; RDNA: the first SGPR (below VCC) the walk does not know at the start: a compute stage's after its user
  ;; SGPRs (the workgroup ids, which differ between workgroups: gx-compute-start), 106 for none
  (vary-from 106 :type u32)
  (sgpr (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (128)))
  (scc 0 :type u32)
  (n 0 :type u32)                       ; the trace: instructions run, in order
  (addr (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (1024)))
  (slot (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (1024)))
  ;; each entry's role in the control flow (+gw-plain+ ...; the branches' targets in SLOT)
  (kind (make-array 1024 :element-type '(unsigned-byte 8) :initial-element 0) :type (simple-array (unsigned-byte 8) (1024)))
  ;; the per-lane forward branches not reached yet: their targets, innermost last
  (open (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (16)))
  (nopen 0 :type u32)
  (table (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (2048)))
  (tn 16 :type u32)                     ; the next free table dword
  ;; buffers the vector memory instructions read: address, bytes, the table slot of its offset, format
  (nbuf 0 :type u32)
  (buf-addr (make-array 32 :element-type '(unsigned-byte 64) :initial-element 0) :type (simple-array (unsigned-byte 64) (32)))
  (buf-bytes (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (32)))
  (buf-slot (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (32)))
  (buf-wr (make-array 32 :element-type '(unsigned-byte 8) :initial-element 0) :type (simple-array (unsigned-byte 8) (32)))     ; stored to
  ;; each trace entry's buffer format (vector memory instructions): dfmt nfmt<<4 stride<<8
  (vfmt (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (1024)))
  ;; storage images (image_load*, image_store*: compute): their T#s, 8 dwords each; stored to
  (nsto 0 :type u32)
  (sto (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (32)))
  (sto-wr (make-array 4 :element-type '(unsigned-byte 8) :initial-element 0) :type (simple-array (unsigned-byte 8) (4)))
  ;; images: T# (8 dwords) and S# (4) per sample, 12 dwords each
  (nimg 0 :type u32)
  (img (make-array 192 :element-type '(unsigned-byte 32) :initial-element 0) :type (simple-array (unsigned-byte 32) (192)))
  (img-shadow (make-array 16 :element-type '(unsigned-byte 8) :initial-element 0) :type (simple-array (unsigned-byte 8) (16)))
  (hash 0 :type u64)
  (failed 0 :type u32)
  (why 0 :type u32))                    ; 1 too long, 2 a load outside, 3 too many buffers, 4 branches nested
                                        ; too deep, 5 no endpgm, 6 an unknown opcode

;; the trace entries' roles (GW-KIND): a branch per lane (on VCC or EXEC) forward is a selection
;; around what it skips (or a break out of the loop it is in); an s_branch over the code such a
;; branch's target starts is the else of that selection; a branch back (per lane, or an s_branch back
;; out of whose body a per-lane branch breaks) is a loop's latch. A uniform branch (SCC, s_branch) is
;; followed by the walk: a uniform loop is unrolled.
(defconstant +gw-plain+ 0)
(defconstant +gw-select+ 1)             ; s_cbranch_vcc*/exec* forward; SLOT its target
(defconstant +gw-else+ 2)               ; s_branch over the else; SLOT where the selection joins
(defconstant +gw-latch+ 3)              ; a loop's branch back; SLOT the loop's header
(defconstant +gw-followed+ 4)           ; a uniform branch the walk followed (or not): nothing to translate

(defun gw-mix (w v)
  (declare (type gcn-walk w) (type u64 v))
  (setf (gw-hash w) (wrap 64 (* (logxor (gw-hash w) v) #x100000001B3)))
  nil)

(defun gw-src (w src at lo hi)
  "a scalar source operand's value (8 bits; 255 the literal after the instruction at AT of DWORDS)"
  (declare (type gcn-walk w) (type u32 src at lo hi) (ignorable hi))
  (cond ((= src 125) (amd-isa-case (gw-isa w) (aref (gw-sgpr w) 125) 0))   ; RDNA: SGPR_NULL
        ((< src 128) (aref (gw-sgpr w) src))
        ((= src 128) 0)
        ((<= src 192) (- src 128))
        ((<= src 208) (wrap 32 (- 192 src)))
        ((= src 240) #x3F000000) ((= src 241) #xBF000000) ((= src 242) #x3F800000) ((= src 243) #xBF800000)
        ((= src 244) #x40000000) ((= src 245) #xC0000000) ((= src 246) #x40800000) ((= src 247) #xC0800000)
        ((= src 248) (amd-isa-case (gw-isa w) 0 #x3E22F983))                    ; RDNA: 1/(2 pi)
        ((= src 253) (gw-scc w))
        ((= src 255) (amd-tail (gw-isa w) at lo hi))
        (t 0)))

(defun gw-src-hi (w src)
  "the high dword of a 64-bit scalar source"
  (declare (type gcn-walk w) (type u32 src))
  (cond ((< src 127) (aref (gw-sgpr w) (+ src 1)))
        ((and (>= src 193) (<= src 208)) #xFFFFFFFF)
        (t 0)))

(defun gw-set (w d v)
  (declare (type gcn-walk w) (type u32 d v))
  (when (and (< d 128) (amd-isa-case (gw-isa w) t (/= d 125)))
    (setf (aref (gw-sgpr w) d) v))
  nil)

;; the SALU opcodes' semantics evaluated on the walk's values: each 64-bit opcode dword by dword, as
;; the translator does. A shift by a variable count is GW-ASH (bounded: the count from a field of up
;; to 7 bits would make the evaluator's integers 128 bits and more)
(defun gw-ash (a n)
  (declare (type u64 a) (type s32 n))
  (cond ((>= n 64) 0) ((<= n -64) 0) ((>= n 0) (wrap 64 (ash a n))) (t (ash a n))))

;;; The SALU opcodes' semantics evaluated on the walk's values (amdspvt.lisp: GW-SALU, GW-SALU-RDNA, from
;;; each ISA's DEFINE-<ISA>-WALK-SALU). A shift by a variable count is GW-ASH (bounded: the count from a
;;; field of up to 7 bits would make the evaluator's integers 128 bits and more)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun gw-bound-shifts (f)
    (cond ((atom f) f)
          ((and (eq (car f) 'ash) (not (integerp (third f))))
           `(gw-ash (wrap 64 ,(gw-bound-shifts (second f))) ,(gw-bound-shifts (third f))))
          (t (mapcar #'gw-bound-shifts f)))))

(defmacro define-amd-walk-salu ()
  "the scalar ALU semantics of each AMD ISA the build describes, read from the ISA itself: a machine
   with GCN gets GW-SALU, one with RDNA gets GW-SALU-RDNA, and neither needs the SPIR-V pair loaded"
  `(progn ,@(when (find-package :isa.gcn) '((define-gcn-walk-salu)))
          ,@(when (find-package :isa.rdna) '((define-rdna-walk-salu)))))
(define-amd-walk-salu)

(defun gcn-dst-field (fmt lo hi)
  "the destination register number of an instruction of family FMT, or 255 for one that writes none"
  (declare (type u32 fmt lo hi))
  (cond ((or (= fmt (gfmt vop1)) (= fmt (gfmt vop2))) (ldb (byte 8 17) lo))
        ((or (= fmt (gfmt vop3a)) (= fmt (gfmt vop3b))) (ldb (byte 8 0) lo))
        ((or (= fmt (gfmt sop1)) (= fmt (gfmt sop2))) (ldb (byte 7 16) lo))
        (t 255)))

(defun gcn-operand-kind (src half isa literal)
  "SRC's kind and value, packed: the kind in the high 32 bits (0 VGPR, 1 SGPR, 2 constant, 3 VCCZ,
   4 EXECZ, 5 SCC), the value in the low 32 (a register number, or a constant's bits). HALF 1 is the
   high dword of a 64-bit operand. No cons: this runs in the static subset"
  (declare (type u32 src half isa literal) (type u64 k))
  (cond ((>= src 256) (logior (ash 0 32) (- src 256)))
        ((and (= src 125) (= half 0))                       ; RDNA: SGPR_NULL
         (amd-isa-case isa (logior (ash 2 32) 0) (logior (ash 1 32) 125)))
        ((< src 128) (logior (ash 1 32) (+ src half)))
        ((= half 1) (logior (ash 2 32) (if (and (>= src 193) (<= src 208)) #xFFFFFFFF 0)))
        ((= src 128) (logior (ash 2 32) 0))
        ((<= src 192) (logior (ash 2 32) (- src 128)))
        ((<= src 208) (logior (ash 2 32) (wrap 32 (- 192 src))))
        ((and (>= src 240) (<= src 247))
         (logior (ash 2 32)
                 (case src (240 #x3F000000) (241 #xBF000000) (242 #x3F800000) (243 #xBF800000)
                          (244 #x40000000) (245 #xC0000000) (246 #x40800000) (otherwise #xC0800000))))
        ((= src 251) (ash 3 32))
        ((= src 252) (ash 4 32))
        ((= src 248) (logior (ash 2 32) (amd-isa-case isa 0 #x3E22F983)))   ; RDNA: 1/(2 pi)
        ((= src 253) (ash 5 32))
        ((= src 255) (logior (ash 2 32) literal))
        (t (logior (ash 2 32) 0))))

(defun gcn-src-field (isa fmt lo hi literal i)
  "the operand number of source I of an instruction of family FMT, its words LO and HI and its
   LITERAL: the reading a back end does before it decides what the operand means"
  (declare (type u32 isa fmt lo hi literal i))
  (let ((sdwa (amd-isa-case isa #xFFFF (rdna-sdwa-src fmt lo literal i))))
    (declare (type u32 sdwa))
    (cond ((/= sdwa #xFFFF) sdwa)                     ; RDNA: SDWA's sources
          ((or (= fmt (gfmt vop2)) (= fmt (gfmt vopc)))
           (if (= i 0) (ldb (byte 9 0) lo) (+ 256 (ldb (byte 8 9) lo))))
          ((= fmt (gfmt vop1)) (ldb (byte 9 0) lo))
          ((or (= fmt (gfmt vop3a)) (= fmt (gfmt vop3b)))
           (case i (0 (ldb (byte 9 0) hi)) (1 (ldb (byte 9 9) hi)) (otherwise (ldb (byte 9 18) hi))))
          ((or (= fmt (gfmt sop2)) (= fmt (gfmt sopc))) (if (= i 0) (ldb (byte 8 0) lo) (ldb (byte 8 8) lo)))
          ((= fmt (gfmt sop1)) (ldb (byte 8 0) lo))
          (t 128))))

(defun gw-salu-any (w op lo s0 s1 s0h s1h dst d dh)
  "the ISA's scalar opcode OP run (GW-SALU, GW-SALU-RDNA) -> 1, or 0 when it has no semantics"
  (declare (type gcn-walk w) (type s32 op) (type u32 lo s0 s1 s0h s1h dst d dh))
  (amd-isa-case (gw-isa w) (gw-salu w op lo s0 s1 s0h s1h dst d dh) (gw-salu-rdna w op lo s0 s1 s0h s1h dst d dh)))

(defun gw-push (w at slot)
  (declare (type gcn-walk w) (type u32 at slot))
  (when (>= (gw-n w) (gw-max))
    (setf (gw-failed w) 1 (gw-why w) 1)
    (return-from gw-push nil))
  (setf (aref (gw-addr w) (gw-n w)) at (aref (gw-slot w) (gw-n w)) slot (aref (gw-kind w) (gw-n w)) +gw-plain+
        (gw-n w) (+ (gw-n w) 1))
  nil)

(defun gw-mark (w kind)
  "the last entry pushed is a branch of KIND"
  (declare (type gcn-walk w) (type u8 kind))
  (when (> (gw-n w) 0)
    (setf (aref (gw-kind w) (- (gw-n w) 1)) kind)
    (gw-mix w (+ kind 16)))
  nil)

(defun gw-breaks-past (w pc)
  "1 when a per-lane branch not reached yet goes past PC (out of a loop whose latch is at PC)"
  (declare (type gcn-walk w) (type u32 pc))
  (dotimes (i (gw-nopen w) 0)
    (when (> (aref (gw-open w) i) pc) (return-from gw-breaks-past 1))))

(defun gw-buffer (w v0 v1 v2 v3 fmt store)
  "a buffer of the V# V0..V3 read (STORE 1: written) with format FMT -> its table slot. The buffers at
   one address are one (the largest size): what one instruction stores, another reads"
  (declare (type gcn-walk w) (type u32 v0 v1 v2 v3 fmt store) (ignorable v3))
  (let* ((stride (ldb (byte 14 16) v1)) (n (gw-nbuf w)) (slot (gw-tn w))
         (address (logior v0 (ash (ldb (byte 16 0) v1) 32)))
         (bytes (min (* 4 1024 1024) (if (= stride 0) v2 (* stride v2)))))
    (declare (type u64 address) (type u32 stride n slot bytes))
    (setf (aref (gw-vfmt w) (min (gw-n w) 1023)) (logior fmt (ash stride 8)))
    (gw-mix w (logior fmt (ash stride 16) (ash store 31)))
    (dotimes (i n)
      (when (= (aref (gw-buf-addr w) i) address)
        (setf (aref (gw-buf-bytes w) i) (max bytes (aref (gw-buf-bytes w) i))
              (aref (gw-buf-wr w) i) (logior store (aref (gw-buf-wr w) i)))
        (return-from gw-buffer (aref (gw-buf-slot w) i))))
    (when (or (>= n 32) (>= slot +gcn-table-dwords+))
      (setf (gw-failed w) 1 (gw-why w) 3)
      (return-from gw-buffer 0))
    (setf (aref (gw-buf-addr w) n) address (aref (gw-buf-bytes w) n) bytes (aref (gw-buf-slot w) n) slot
          (aref (gw-buf-wr w) n) store (gw-nbuf w) (+ n 1) (gw-tn w) (+ slot 1))
    slot))

(defun gw-storage (w r store)
  "the storage image of the T# in s[R..R+7] (STORE 1: written) -> its number"
  (declare (type gcn-walk w) (type u32 r store))
  (let ((n (gw-nsto w)) (k 0))
    (declare (type u32 n k))
    (setq k n)
    (dotimes (j n)
      (when (and (= k n) (dotimes (i 8 t) (unless (= (aref (gw-sto w) (+ (* 8 j) i)) (aref (gw-sgpr w) (+ r i))) (return nil))))
        (setq k j)))
    (when (= k n)
      (when (>= n 4) (setf (gw-failed w) 1 (gw-why w) 3) (return-from gw-storage 0))
      (dotimes (i 8) (setf (aref (gw-sto w) (+ (* 8 n) i)) (aref (gw-sgpr w) (+ r i))))
      (setf (aref (gw-sto-wr w) n) 0 (gw-nsto w) (+ n 1)))
    (setf (aref (gw-sto-wr w) k) (logior store (aref (gw-sto-wr w) k)))
    ;; the module depends on the image's number and type, its format (DATA_FORMAT, NUM_FORMAT)
    (gw-mix w (logior k (ash store 4) (ash (ldb (byte 4 28) (aref (gw-sgpr w) (+ r 3))) 8)
                      (ash (ldb (byte 10 20) (aref (gw-sgpr w) (+ r 1))) 12)))
    k))

(defun gw-vary-of (w src wide)
  "1 when the scalar operand SRC (and its high dword when WIDE) is not known to the walk (RDNA)"
  (declare (type gcn-walk w) (type u32 src wide))
  (cond ((= src 125) 0)
        ((< src 127) (logior (aref (gw-vary w) src) (if (= wide 1) (aref (gw-vary w) (+ src 1)) 0)))
        ((= src 127) (aref (gw-vary w) 127))
        ((or (= src 251) (= src 252)) 1)              ; VCCZ, EXECZ
        ((= src 253) (gw-scc-vary w))
        (t 0)))

(defun gw-rdna-salu (w op lo s0 s1 dst pc)
  "RDNA's scalar ALU instruction (opcode index OP, operands S0 S1, destination DST; 128 none) after the
   walk ran it: what it wrote is known or not (GW-VARY); a known result into a table slot of 5 dwords (D,
   D's high dword, SCC, EXEC, EXEC's high dword) that the last trace entry takes -> 1, or 0 when the
   table is full"
  (declare (type gcn-walk w) (type s32 op) (type u32 lo s0 s1 dst pc) (ignorable lo pc))
  (let* ((info (amd-isa-case (gw-isa w) 0 (rdna-salu-info op))) (wide (if (logbitp 1 info) 1 0))
         (v (logior (if (logbitp 0 info) 0 1) (gw-vary-of w s0 wide) (gw-vary-of w s1 wide)
                    (if (and (logbitp 3 info) (= (gw-scc-vary w) 1)) 1 0)
                    (if (logbitp 4 info) (logior (aref (gw-vary w) 126) (aref (gw-vary w) 127)) 0)
                    (if (logbitp 6 info) (aref (gw-vary w) 106) 0))))
    (declare (type u32 info wide v))
    (when (< dst 128)
      (setf (aref (gw-vary w) dst) v)
      (when (and (= wide 1) (< dst 127)) (setf (aref (gw-vary w) (+ dst 1)) v)))
    (when (logbitp 2 info) (setf (gw-scc-vary w) v))
    (when (logbitp 5 info) (setf (aref (gw-vary w) 126) v (aref (gw-vary w) 127) v))
    (gw-mix w (+ v 32))
    (when (= v 0)
      (let ((slot (gw-tn w)))
        (declare (type u32 slot))
        (when (> (+ slot 5) +gcn-table-dwords+) (setf (gw-failed w) 1 (gw-why w) 1) (return-from gw-rdna-salu 0))
        (setf (aref (gw-table w) slot) (if (< dst 128) (aref (gw-sgpr w) dst) 0)
              (aref (gw-table w) (+ slot 1)) (if (< dst 127) (aref (gw-sgpr w) (+ dst 1)) 0)
              (aref (gw-table w) (+ slot 2)) (gw-scc w)
              (aref (gw-table w) (+ slot 3)) (aref (gw-sgpr w) 126)
              (aref (gw-table w) (+ slot 4)) (aref (gw-sgpr w) 127)
              (gw-tn w) (+ slot 5)
              (aref (gw-slot w) (- (gw-n w) 1)) slot))))
  1)

(defmacro amd-mimg-op (isa lo)
  "the MIMG opcode of LO: GCN's [24:18], RDNA's [24:18] with OP_HI [0] in bit 7"
  `(amd-isa-case ,isa (ldb (byte 7 18) ,lo) (logior (ldb (byte 7 18) ,lo) (ash (ldb (byte 1 0) ,lo) 7))))

(defun gcn-walk-program (w address)
  "walk the program at ADDRESS with the user SGPRs already in W's registers and table -> 1, or 0 (gw-why)"
  (declare (type gcn-walk w) (type u32 address))
  (setf (gw-n w) 0 (gw-tn w) (amd-user-sgprs (gw-isa w)) (gw-nbuf w) 0 (gw-nimg w) 0 (gw-nsto w) 0 (gw-failed w) 0
        (gw-why w) 0 (gw-scc w) 0 (gw-nopen w) 0 (gw-scc-vary w) 0
        (gw-hash w) #xCBF29CE484222325
        (aref (gw-sgpr w) 126) 1 (aref (gw-sgpr w) 127) 0 (aref (gw-sgpr w) 106) 0 (aref (gw-sgpr w) 107) 0)
  (dotimes (i 128) (setf (aref (gw-vary w) i) (if (and (>= i (gw-vary-from w)) (< i 106)) 1 0)))
  (setf (aref (gw-vary w) 126) 1 (aref (gw-vary w) 127) 1)
  (gw-mix w (gw-stage w))
  (let ((pc address) (steps 0) (isa (gw-isa w)))
    (declare (type u32 pc steps) (type u8 isa))
    (loop
      (when (or (= (gw-failed w) 1) (>= steps 4096))
        (when (>= steps 4096) (setf (gw-why w) 5))
        (return-from gcn-walk-program 0))
      (setq steps (+ steps 1))
      (let* ((lo (mem-read 32 pc :le)) (hi (mem-read 32 (+ pc 4) :le))
             (op (amd-decode isa lo hi)) (f (amd-afmt isa lo hi))
             (size (amd-dwords isa lo hi)) (next (wrap 32 (+ pc (* 4 size)))) (slot 0))
        (declare (type u32 lo hi size next slot f) (type s32 op))
        ;; the per-lane branches that land here are joined
        (loop while (and (> (gw-nopen w) 0) (= (aref (gw-open w) (- (gw-nopen w) 1)) pc))
              do (setf (gw-nopen w) (- (gw-nopen w) 1)))
        (gw-mix w lo)
        (dotimes (i (- size 1)) (gw-mix w (mem-read 32 (+ pc (* 4 (+ i 1))) :le)))
        (cond
          ((and (< op 0) (/= f (gfmt exp))) (setf (gw-failed w) 1 (gw-why w) 6) (return-from gcn-walk-program 0))   ; EXP has no opcode
          ;; scalar loads: their values into the table
          ((= f (gfmt smem))
           (let* ((o (amd-isa-case isa (gcn-smem-op lo) (rdna-smem-op lo)))
                  (n (case (logand o 7) (0 1) (1 2) (2 4) (3 8) (otherwise 16)))
                  (base (amd-isa-case isa (gcn-smem-base lo) (rdna-smem-base lo)))
                  (dst (amd-isa-case isa (gcn-smem-dst lo) (rdna-smem-dst lo)))
                  (off (amd-isa-case isa (gcn-smem-offset lo (gcn-literal pc lo) (gw-sgpr w)) (rdna-smem-offset hi (gw-sgpr w))))
                  (at (wrap 32 (+ (aref (gw-sgpr w) base) off))))
             (declare (type u32 o n base dst off at))
             (if (> o 12)
                 (setq slot 0)            ; s_dcache_inv, s_memtime: nothing to load
                 (progn
                   (when (> (+ (gw-tn w) n) +gcn-table-dwords+)
                     (setf (gw-failed w) 1 (gw-why w) 1) (return-from gcn-walk-program 0))
                   (setq slot (gw-tn w))
                   ;; AT is taken before the loads: the destination may be the base's own SGPRs
                   ;; (s_buffer_load_dwordx4 s[0:3], s[0:3]); s_buffer_load reads from the V#'s base
                   ;; (its dword 0) with no range check
                   (dotimes (i n)
                     (let ((v (mem-read 32 (wrap 32 (+ at (* 4 i))) :le)))
                       (setf (aref (gw-table w) (+ slot i)) v)
                       (gw-set w (+ dst i) v)
                       (when (< (+ dst i) 128) (setf (aref (gw-vary w) (+ dst i)) 0))))
                   (setf (gw-tn w) (+ slot n))))
             (gw-push w pc slot)
             (setq pc next)))
          ((= f (gfmt sopp))
           (let ((o (ldb (byte 7 16) lo)) (target (wrap 32 (+ pc 4 (* 4 (sext 16 (ldb (byte 16 0) lo)))))))
             (declare (type u32 o target))
             (gw-push w pc target)
             (cond ((= o 1) (return-from gcn-walk-program (if (= (gw-failed w) 0) 1 0)))
                   ((= o 2)
                    (let ((top (if (> (gw-nopen w) 0) (aref (gw-open w) (- (gw-nopen w) 1)) 0)))
                      (declare (type u32 top))
                      (cond ((and (> target pc) (= top next) (> target next))
                             ;; over the code the innermost per-lane branch goes to: its else, joining at TARGET
                             (gw-mark w +gw-else+)
                             (setf (aref (gw-open w) (- (gw-nopen w) 1)) target)
                             (setq pc next))
                            ((and (<= target pc) (= (gw-breaks-past w pc) 1))
                             ;; back, with lanes leaving the body: a loop per lane
                             (gw-mark w +gw-latch+)
                             (setq pc next))
                            (t (gw-mark w +gw-followed+) (setq pc target)))))
                   ((or (= o 4) (= o 5))
                    (gw-mark w +gw-followed+)
                    (if (= (gw-scc w) (- o 4)) (setq pc target) (setq pc next)))
                   ((and (>= o 6) (<= o 9))
                    ;; on EXEC or VCC: per lane; forward a selection (or a break), back a loop
                    (if (<= target pc)
                        (gw-mark w +gw-latch+)
                        (progn
                          (when (>= (gw-nopen w) 16)
                            (setf (gw-failed w) 1 (gw-why w) 4) (return-from gcn-walk-program 0))
                          (gw-mark w +gw-select+)
                          (setf (aref (gw-open w) (gw-nopen w)) target (gw-nopen w) (+ (gw-nopen w) 1))))
                    (setq pc next))
                   (t (setq pc next)))))
          ((= f (gfmt sop1))
           (let* ((o (ldb (byte 8 8) lo)) (s (ldb (byte 8 0) lo)) (d (ldb (byte 7 16) lo)))
             (declare (type u32 o s d))
             (gw-push w pc 0)
             (cond ((= o 31) (gw-set w d next) (gw-set w (+ d 1) 0) (setq pc next))                ; s_getpc_b64
                   ((= o 33) (let ((to (aref (gw-sgpr w) s)))                                        ; s_swappc_b64
                               (gw-set w d next) (gw-set w (+ d 1) 0) (setq pc to)))
                   ((= o 32) (setq pc (aref (gw-sgpr w) s)))                                         ; s_setpc_b64
                   (t (let ((done (gw-salu-any w op lo (gw-src w s pc lo hi) 0 (gw-src-hi w s) 0 d
                                               (if (< d 128) (aref (gw-sgpr w) d) 0) (if (< d 127) (aref (gw-sgpr w) (+ d 1)) 0))))
                        (declare (type u32 done) (ignorable done))
                        (amd-isa-case isa nil (gw-rdna-salu w op lo (if (= done 1) s 251) 128 d pc)))
                      (setq pc next)))))
          ((or (= f (gfmt sop2)) (= f (gfmt sopc)) (= f (gfmt sopk)))
           (let* ((k (= f (gfmt sopk))) (c (= f (gfmt sopc)))
                  (d (if c 128 (ldb (byte 7 16) lo)))
                  (s0 (ldb (byte 8 0) lo)) (s1 (ldb (byte 8 8) lo)))
             (declare (type u32 d s0 s1))
             (gw-push w pc 0)
             (let ((done (gw-salu-any w op lo (if k 0 (gw-src w s0 pc lo hi)) (if k 0 (gw-src w s1 pc lo hi))
                                      (if k 0 (gw-src-hi w s0)) (if k 0 (gw-src-hi w s1)) d
                                      (if (< d 128) (aref (gw-sgpr w) d) 0) (if (< d 127) (aref (gw-sgpr w) (+ d 1)) 0))))
               (declare (type u32 done) (ignorable done))
               ;; SOPK reads its destination (s_addk, s_cmpk)
               (amd-isa-case isa nil (gw-rdna-salu w op lo (if (= done 1) (if k (if c 128 d) s0) 251) (if k 128 s1) d pc)))
             (setq pc next)))
          ;; vector memory: the buffer each reads, its format; images: their descriptors
          ((or (= f (gfmt mubuf)) (= f (gfmt mtbuf)))
           (let* ((r (* 4 (ldb (byte 5 16) hi)))
                  (v0 (aref (gw-sgpr w) r)) (v1 (aref (gw-sgpr w) (+ r 1))) (v2 (aref (gw-sgpr w) (+ r 2)))
                  (v3 (aref (gw-sgpr w) (+ r 3)))
                  (fmt (if (= f (gfmt mtbuf))
                           (amd-isa-case isa (gcn-mtbuf-fmt lo) (rdna-mtbuf-fmt lo))
                           (amd-isa-case isa (gcn-vsharp-fmt v3) (rdna-vsharp-fmt v3))))
                  (o (if (= f (gfmt mtbuf)) (amd-isa-case isa (gcn-mtbuf-op lo hi) (rdna-mtbuf-op lo hi)) (ldb (byte 7 18) lo)))
                  (store (if (or (and (>= o 4) (<= o 7)) (and (/= f (gfmt mtbuf)) (>= o 24) (<= o 31))) 1 0)))
             (declare (type u32 r v0 v1 v2 v3 fmt o store))
             (gw-push w pc (gw-buffer w v0 v1 v2 v3 fmt store))
             (setq pc next)))
          ((and (= f (gfmt mimg)) (= (amd-mimg-op isa lo) 14))
           ;; image_get_resinfo: the T#'s sizes into the table (width, height, depth or slices, levels),
           ;; the translator shifts them by the lane's level
           (let* ((r (* 4 (ldb (byte 5 16) hi))) (ty (ldb (byte 4 28) (aref (gw-sgpr w) (+ r 3)))) (slot (gw-tn w)))
             (declare (type u32 r ty slot))
             (when (> (+ slot 4) +gcn-table-dwords+) (setf (gw-failed w) 1 (gw-why w) 1) (return-from gcn-walk-program 0))
             (dotimes (i 4)
               (setf (aref (gw-table w) (+ slot i))
                     (amd-isa-case isa (gcn-tsharp-size (gw-sgpr w) r i) (rdna-tsharp-size (gw-sgpr w) r i))))
             (setf (gw-tn w) (+ slot 4))
             (gw-mix w (ash ty 8))
             (gw-push w pc slot)
             (setq pc next)))
          ((and (= f (gfmt mimg)) (< (amd-mimg-op isa lo) 16))
           ;; image_load*, image_store*: a storage image (no sampler)
           (let ((o (amd-mimg-op isa lo)))
             (declare (type u32 o))
             (gw-push w pc (gw-storage w (* 4 (ldb (byte 5 16) hi)) (if (and (>= o 8) (<= o 13)) 1 0)))
             (setq pc next)))
          ((= f (gfmt mimg))
           ;; the T# and S# as an image of the draw: one per different pair (and depth compare or not)
           (let* ((r (* 4 (ldb (byte 5 16) hi))) (s (* 4 (ldb (byte 5 21) hi))) (n (gw-nimg w))
                  (o (ldb (byte 7 18) lo)) (shadow (if (and (>= o 40) (<= o 47)) 1 0)))
             (declare (type u32 r s n o shadow))
             (when (>= n 16) (setf (gw-failed w) 1 (gw-why w) 3) (return-from gcn-walk-program 0))
             (dotimes (i 8) (setf (aref (gw-img w) (+ (* 12 n) i)) (aref (gw-sgpr w) (+ r i))))
             (dotimes (i 4) (setf (aref (gw-img w) (+ (* 12 n) 8 i)) (aref (gw-sgpr w) (+ s i))))
             (setf (aref (gw-img-shadow w) n) shadow)
             (let ((same n))
               (declare (type u32 same))
               (dotimes (k n)
                 (when (and (= same n) (= (aref (gw-img-shadow w) k) shadow)
                            (dotimes (i 12 t)
                              (unless (= (aref (gw-img w) (+ (* 12 k) i)) (aref (gw-img w) (+ (* 12 n) i)))
                                (return nil))))
                   (setq same k)))
               (when (= same n) (setf (gw-nimg w) (+ n 1)))
               ;; the module depends on the image's type (its dimensionality)
               (gw-mix w (logior same (ash (ldb (byte 4 28) (aref (gw-img w) (+ (* 12 same) 3))) 8)))
               (gw-push w pc same))
             (setq pc next)))
          (t
           ;; VALU, VINTRP, EXP, DS: the scalar unit only sees a VOP3/VOPC compare's lane bits in its own
           ;; registers (RDNA: not known to the walk)
           (amd-isa-case isa nil
                         (let ((d (rdna-valu-sdst f lo (rdna-tail-word pc lo hi))))
                           (declare (type u32 d))
                           (when (< d 127) (setf (aref (gw-vary w) d) 1 (aref (gw-vary w) (+ d 1)) 1))))
           (gw-push w pc 0)
           (setq pc next))))))
  1)
