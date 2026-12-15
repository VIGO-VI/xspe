;;;; rsxairt.lisp - RSX programs -> AIR at run time: the vertex path's sources, banks and epilogue.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The run-time translator of the RSX/AIR pair. For each instruction of a
;;;; vertex program it reads the sources (registers, inputs, constants), writes
;;;; the operation through the plan the cover proved (rsxairemit.lisp:
;;;; RSXAIR-PLAN) and writes the result back (masks, saturation). The banks are
;;;; SSA value ids in this file's record, not the builder's memory: AIR's
;;;; builder has 64 temps and the RSX has four banks of 128 registers.
;;;;
;;;; Fragment programs lower their IFE branches and LOOP or REP bodies to AIR
;;;; blocks with merged register phis and their KIL to discard. Calls and
;;;; returns are still refused by name.
;;;; A half register lowers through its own f32 bank, where every finite value
;;;; and infinity a half write stores is exactly the f16 it would hold (a NaN
;;;; payload can differ). A register used both as R and as H needs the packed
;;;; form this bank does not carry and is refused by name. Each refusal is
;;;; counted in RSS-FAILURES, so a program that needs one is refused rather
;;;; than translated wrongly.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rsx-air-shade make-rsx-air-shade rsr-sh rsr-key rsr-count rsr-failures rsr-harness
            rsr-const-count rsr-const-slot
            rsx-air-vp-translate rsx-air-fp-translate))

  (defstruct (rsx-air-shade (:conc-name rsr-))
    (sh (isa.air:make-air-shader) :type isa.air:air-shader)
    (key (make-rsx-shade-key) :type rsx-shade-key)
    (count 0 :type u32)
    (failures 0 :type u32)
    (harness 0 :type u1)
    (r (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (128)))
    (h (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (128)))
    (r-use (make-array 48 :element-type '(unsigned-byte 8) :initial-element 0)
     :type (simple-array (unsigned-byte 8) (48)))
    (ccb (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (128)))
    ;; saved register banks for IFE arms, per IFE depth plus loop depth (16 x 128)
    (if-r (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (2048)))
    (if-h (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (2048)))
    (if-ccb (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (2048)))
    (then-r (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (2048)))
    (then-h (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (2048)))
    (then-ccb (make-array 2048 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (2048)))
    ;; the registers a loop body writes, and the loop header phi of each written entry
    (loop-wrote-r (make-array 512 :element-type '(unsigned-byte 8) :initial-element 0)
     :type (simple-array (unsigned-byte 8) (512)))
    (loop-wrote-h (make-array 512 :element-type '(unsigned-byte 8) :initial-element 0)
     :type (simple-array (unsigned-byte 8) (512)))
    (loop-wrote-ccb (make-array 512 :element-type '(unsigned-byte 8) :initial-element 0)
     :type (simple-array (unsigned-byte 8) (512)))
    (loop-phi-r (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (512)))
    (loop-phi-h (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (512)))
    (loop-phi-ccb (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (512)))
    (loop-index (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (4)))
    (loop-exit-r (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (512)))
    (loop-exit-h (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (512)))
    (loop-exit-ccb (make-array 512 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (512)))
    (loop-exit-block (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (4)))
    (loop-exit-any (make-array 4 :element-type '(unsigned-byte 8) :initial-element 0)
     :type (simple-array (unsigned-byte 8) (4)))
    (loop-entry-depth (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (4)))
    (scan-loop-end (make-array 4 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (4)))
    (loops 0 :type u32)
    (o (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (16)))
    (a 0 :type u32) (cc 0 :type u32) (v 0 :type u32)
    (reach (make-array 544 :element-type '(unsigned-byte 8) :initial-element 0)
     :type (simple-array (unsigned-byte 8) (544)))
    (leader (make-array 544 :element-type '(unsigned-byte 8) :initial-element 0)
     :type (simple-array (unsigned-byte 8) (544)))
    (work (make-array 64 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (64)))
    (sources (make-array 3 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (3)))
    (leaders (make-array 544 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (544)))
    (tests (make-array 544 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (544)))
    (blocks (make-array 544 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (544)))
    (in-used 0 :type u32)                 ; the fragment interface slots the program reads
    (flow 0 :type u1)
    (pc 0 :type u32)
    (address 0 :type u32)
    (length 0 :type u32)
    (const-count 0 :type u32)
    (const-slot (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (256)))
    (slot-const (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (1024))))

  ;; One canonical kind for every instruction the translator dispatches on,
  ;; and a per-ISA table from the description: kind 0 is "no plan", 1..N the
  ;; special ops below, +RSX-AIR-PLAN-BASE+ + i the i-th plan of
  ;; RSX-AIR-EMIT-PLANS. The emitter's case is keyed by the plan index, so
  ;; no instruction-name symbol is matched at run time.
  (defparameter *rsx-air-kinds*
    '(isa.rsx::vnop isa.rsx::varl isa.rsx::snop isa.rsx::vmov isa.rsx::mov
      isa.rsx::sbra isa.rsx::sbri isa.rsx::scal isa.rsx::scli isa.rsx::sret isa.rsx::sbrb isa.rsx::sclb
      isa.rsx::nop isa.rsx::fenct isa.rsx::fencb
      isa.rsx::cal isa.rsx::kil isa.rsx::ife isa.rsx::loop isa.rsx::rep isa.rsx::brk isa.rsx::ret
      isa.rsx::tex isa.rsx::txp isa.rsx::txd isa.rsx::vtxl isa.rsx::txb isa.rsx::txl))

  (defconstant +rsx-air-plan-base+ 64)

  (defun rsx-air-kind-of (name plans)
    "the kind of instruction NAME: its special code, its plan, or 0"
    (let ((special (position name *rsx-air-kinds* :test #'eq))
          ;; the emitter's case index counts the covered plans only, in plan order
          (plan (position name (remove-if-not #'third plans) :key #'second :test #'eq)))
      (cond (special (+ special 1))
            (plan (+ +rsx-air-plan-base+ plan))
            (t 0))))

  (defun rsx-air-kind-table (isa plans)
    "the kind of each instruction of ISA, in its definition order"
    (let* ((insns (isa-insn-list isa)) (n (length insns))
           (tbl (make-array n :element-type '(unsigned-byte 16) :initial-element 0)))
      (dotimes (i n)
        (setf (aref tbl i) (rsx-air-kind-of (insn-name (nth i insns)) plans)))
      tbl))

  (defmacro rsx-air-kind-vector (isa)
    "ISA's instruction kinds as a literal vector, from the same plan list the emitter is generated from"
    (let* ((plans (rsx-air-emit-plans)) (insns (isa-insn-list isa)))
      `(make-array ,(length insns) :element-type '(unsigned-byte 16)
                   :initial-contents ',(mapcar (lambda (in) (rsx-air-kind-of (insn-name in) plans))
                                               insns))))

  (defparameter *rsx-air-vps-kind* (rsx-air-kind-vector isa.rsx::rsx-vps))
  (defparameter *rsx-air-vpv-kind* (rsx-air-kind-vector isa.rsx::rsx-vpv))
  (defparameter *rsx-air-fp-kind* (rsx-air-kind-vector isa.rsx::rsx-fp))

  (defun rsx-air-op-kind (which index)
    "the kind of instruction INDEX of the vertex ISA WHICH (0 scalar, 1 vector)"
    (declare (type u1 which) (type s32 index))
    (let ((tbl (if (= which 0) *rsx-air-vps-kind* *rsx-air-vpv-kind*)))
      (if (and (>= index 0) (< index (length tbl))) (aref tbl index) 0)))

  (defun rsx-air-fp-kind-of (index)
    "the kind of fragment instruction INDEX"
    (declare (type s32 index))
    (if (and (>= index 0) (< index (length *rsx-air-fp-kind*)))
        (aref *rsx-air-fp-kind* index)
        0))

  (defun rsx-air-kind-dim (kind)
    "the shade-dim of a texture kind (none 0, 2d 1, 3d 2, cube 3, 2d-shadow 4, cube-shadow 5)"
    (declare (type u8 kind))
    (case kind (2 (gfx-code shade-dim dim-3d)) ((3 5) (gfx-code shade-dim dim-cube))
          (otherwise (gfx-code shade-dim dim-2d))))

  (defun rsx-air-kind-flags (kind)
    "the shade-sample flags of a texture kind"
    (declare (type u8 kind))
    (if (or (= kind 4) (= kind 5)) +shade-sample-shadow+ 0))

  (defun rsx-air-kind-code (name)
    (declare (type symbol name))
    (+ 1 (position name *rsx-air-kinds* :test #'eq)))

  (defparameter *rsx-air-k-vnop* (rsx-air-kind-code 'isa.rsx::vnop))
  (defparameter *rsx-air-k-varl* (rsx-air-kind-code 'isa.rsx::varl))
  (defparameter *rsx-air-k-snop* (rsx-air-kind-code 'isa.rsx::snop))
  (defparameter *rsx-air-k-vmov* (rsx-air-kind-code 'isa.rsx::vmov))
  (defparameter *rsx-air-k-mov* (rsx-air-kind-code 'isa.rsx::mov))
  (defparameter *rsx-air-k-sbra* (rsx-air-kind-code 'isa.rsx::sbra))
  (defparameter *rsx-air-k-sbri* (rsx-air-kind-code 'isa.rsx::sbri))
  (defparameter *rsx-air-k-scal* (rsx-air-kind-code 'isa.rsx::scal))
  (defparameter *rsx-air-k-scli* (rsx-air-kind-code 'isa.rsx::scli))
  (defparameter *rsx-air-k-sret* (rsx-air-kind-code 'isa.rsx::sret))
  (defparameter *rsx-air-k-sbrb* (rsx-air-kind-code 'isa.rsx::sbrb))
  (defparameter *rsx-air-k-sclb* (rsx-air-kind-code 'isa.rsx::sclb))
  (defparameter *rsx-air-k-nop* (rsx-air-kind-code 'isa.rsx::nop))
  (defparameter *rsx-air-k-fenct* (rsx-air-kind-code 'isa.rsx::fenct))
  (defparameter *rsx-air-k-fencb* (rsx-air-kind-code 'isa.rsx::fencb))
  (defparameter *rsx-air-k-cal* (rsx-air-kind-code 'isa.rsx::cal))
  (defparameter *rsx-air-k-kil* (rsx-air-kind-code 'isa.rsx::kil))
  (defparameter *rsx-air-k-ife* (rsx-air-kind-code 'isa.rsx::ife))
  (defparameter *rsx-air-k-loop* (rsx-air-kind-code 'isa.rsx::loop))
  (defparameter *rsx-air-k-rep* (rsx-air-kind-code 'isa.rsx::rep))
  (defparameter *rsx-air-k-brk* (rsx-air-kind-code 'isa.rsx::brk))
  (defparameter *rsx-air-k-ret* (rsx-air-kind-code 'isa.rsx::ret))
  (defparameter *rsx-air-k-tex* (rsx-air-kind-code 'isa.rsx::tex))
  (defparameter *rsx-air-k-txp* (rsx-air-kind-code 'isa.rsx::txp))
  (defparameter *rsx-air-k-txd* (rsx-air-kind-code 'isa.rsx::txd))
  (defparameter *rsx-air-k-txb* (rsx-air-kind-code 'isa.rsx::txb))
  (defparameter *rsx-air-k-txl* (rsx-air-kind-code 'isa.rsx::txl))
  (defparameter *rsx-air-k-vtxl* (rsx-air-kind-code 'isa.rsx::vtxl))

  (defun rsx-air-flow-p (kind)
    "KIND is a vertex program's control flow"
    (declare (type u32 kind))
    (and (>= kind *rsx-air-k-sbra*) (<= kind *rsx-air-k-sclb*)))

  (defun rsx-air-fp-control-p (kind)
    "KIND is a fragment program's control that the slot walker refuses (IFE, KIL,
     LOOP and REP are lowered by RSX-AIR-FP-RANGE before they become instructions)"
    (declare (type u32 kind))
    (and (>= kind *rsx-air-k-cal*) (<= kind *rsx-air-k-ret*)))

  (defvar *rsx-air-fail-src* 0 "refusals: a source operand")
  (defvar *rsx-air-fail-write* 0 "refusals: a conditional or masked write")
  (defvar *rsx-air-fail-plan* 0 "refusals: no plan for the op")
  (defvar *rsx-air-fail-flow* 0 "refusals: control flow")

  (defun rsx-air-vp-scan (rs program start)
    "mark the slots reachable from START, the block leaders, whether the program branches"
    (declare (type rsx-air-shade rs) (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
    (let ((work (rsr-work rs)) (n 1) (bra 0))
      (declare (type u32 n) (type u1 bra))
      (dotimes (i 544) (setf (aref (rsr-reach rs) i) 0 (aref (rsr-leader rs) i) 0))
      (setf (rsr-flow rs) 0 (aref work 0) (min start 543) (aref (rsr-leader rs) (min start 543)) 1)
      (loop
        (when (= n 0) (return))
        (setq n (- n 1))
        (let ((s (aref work n)))
          (loop
            (when (or (>= s 544) (= (aref (rsr-reach rs) s) 1)) (return))
            (setf (aref (rsr-reach rs) s) 1)
            (let* ((insn (isa.rsx:vp-word program s))
                   (si (isa.rsx:vp-decode-sca insn))
                   (kind (rsx-air-op-kind 0 si))
                   (never (and (= (ldb (byte 1 109) insn) 1) (= (ldb (byte 3 106) insn) 0))))
              (when (and (not never) (rsx-air-flow-p kind))
                (setf (rsr-flow rs) 1)
                (when (< (+ s 1) 544) (setf (aref (rsr-leader rs) (+ s 1)) 1))
                (cond
                  ((= kind *rsx-air-k-sbra*) (setq bra 1))
                  ((or (= kind *rsx-air-k-sbri*) (= kind *rsx-air-k-scal*) (= kind *rsx-air-k-scli*)
                       (= kind *rsx-air-k-sbrb*) (= kind *rsx-air-k-sclb*))
                   (let ((target (isa.rsx:vp-target insn)))
                     (when (and (< target 544) (< n 64))
                       (setf (aref (rsr-leader rs) target) 1 (aref work n) target)
                       (setq n (+ n 1)))))
                  (t nil)))
              (when (= (ldb (byte 1 0) insn) 1) (return))
              (setq s (+ s 1))))))
      (when (= bra 1)
        (dotimes (i 544) (when (= (aref (rsr-reach rs) i) 1) (setf (aref (rsr-leader rs) i) 1))))
      (setf (rsr-in-used rs) 0)
      (dotimes (s 544)
        (when (= (aref (rsr-reach rs) s) 1)
          (let ((insn (isa.rsx:vp-word program s)))
            (dotimes (k 3)
              (let* ((operand (ldb (byte 17 (case k (0 55) (1 38) (otherwise 21))) insn))
                     (type (ldb (byte 2 0) operand)))
                (when (= type 2)
                  (setf (rsr-in-used rs) (logior (rsr-in-used rs) (ash 1 (ldb (byte 4 72) insn))))))))))
      ;; the vertex texture units a reachable vtxl samples: gfx 16 + u, at slot u - 16
      (dotimes (s 544)
        (when (= (aref (rsr-reach rs) s) 1)
          (let ((insn (isa.rsx:vp-word program s)))
            (let ((vi (isa.rsx:vp-decode-vec insn)))
              (when (and (>= vi 0) (= (rsx-air-op-kind 1 vi) *rsx-air-k-vtxl*))
                (let* ((u (ldb (byte 2 40) insn)) (unit (+ 16 u))
                       (iface (isa.air::ash-iface (rsr-sh rs)))
                       (kind (aref (rsk-vtex-kind (rsr-key rs)) u)))
                  (declare (type u32 u unit) (type u8 kind))
                  (setf (sif-sampler-used iface) (logior (sif-sampler-used iface) (ash 1 unit))
                        (aref (sif-sampler-dim iface) unit) kind)))))))
      nil))

  (defun rsx-air-pc-set (rs v)
    "store the program counter V"
    (isa.air::ais-store (rsr-sh rs) (rsr-pc rs) v 4))

  (defun rsx-air-vp-flow (rs insn slot)
    "the control of the block's last instruction SLOT: the next program counter"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 slot))
    (let* ((sh (rsr-sh rs))
           (kind (rsx-air-op-kind 0 (isa.rsx:vp-decode-sca insn)))
           (next (isa.air::ais-const-i32 sh (+ slot 1)))
           (target (isa.air::ais-const-i32 sh (isa.rsx:vp-target insn))))
      (cond
        ((or (= kind *rsx-air-k-sbri*) (= kind *rsx-air-k-sbrb*))
         (if (= (ldb (byte 3 106) insn) 7)
             (rsx-air-pc-set rs target)
             (progn (incf (rsr-failures rs)) (rsx-air-pc-set rs next))))
        ((= kind *rsx-air-k-sbra*) (incf (rsr-failures rs)) (rsx-air-pc-set rs next))
        ((or (= kind *rsx-air-k-scal*) (= kind *rsx-air-k-scli*) (= kind *rsx-air-k-sclb*)
             (= kind *rsx-air-k-sret*))
         (incf (rsr-failures rs)) (rsx-air-pc-set rs next))
        (t (rsx-air-pc-set rs next)))
      nil))

  (defun rsx-air-vp-dispatcher (rs program start)
    "the program as a loop over the private program counter, one block per leader"
    (declare (type rsx-air-shade rs) (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
    (let* ((sh (rsr-sh rs)) (leaders (rsr-leaders rs)) (tests (rsr-tests rs)) (blocks (rsr-blocks rs))
           (n 0))
      (declare (type u32 n))
      (dotimes (i 544)
        (when (and (= (aref (rsr-leader rs) i) 1) (= (aref (rsr-reach rs) i) 1))
          (setf (aref leaders n) i)
          (setq n (+ n 1))))
      (setf (rsr-pc rs) (isa.air::ais-alloca sh isa.air::+aty-i32+ isa.air::+aty-ptr-i32-priv+ 4))
      (isa.air::ais-store sh (rsr-pc rs) (isa.air::ais-const-i32 sh start) 4)
      (let ((header (isa.air::ais-begin-block sh)))
        (dotimes (k n) (setf (aref tests k) (isa.air::ais-begin-block sh)))
        (dotimes (k n) (setf (aref blocks k) (isa.air::ais-begin-block sh)))
        (let ((merge (isa.air::ais-begin-block sh)))
          (isa.air::ais-set-block sh 0)
          (isa.air::ais-br sh header)
          (isa.air::ais-set-block sh header)
          (let ((pc (isa.air::ais-load sh isa.air::+aty-i32+ (rsr-pc rs) 4)))
            (dotimes (k n)
              (let ((i (aref leaders k)) (tst (aref tests k)) (blk (aref blocks k)))
                (isa.air::ais-set-block sh tst)
                (let ((eq (isa.air::ais-icmp sh isa.air::+aty-i1+ isa.air::+icmp-eq+ pc
                                             (isa.air::ais-const-i32 sh i))))
                  (isa.air::ais-condbr sh eq blk
                                       (if (< (+ k 1) n) (aref tests (+ k 1)) merge)))))
          (dotimes (k n)
            (let ((i (aref leaders k)) (blk (aref blocks k)))
              (isa.air::ais-set-block sh blk)
              (let ((s i))
                (loop
                  (let* ((insn (isa.rsx:vp-word program s))
                         (kind (rsx-air-op-kind 0 (isa.rsx:vp-decode-sca insn))))
                    (rsx-air-vp-insn rs insn)
                    (cond ((rsx-air-flow-p kind)
                           (rsx-air-vp-flow rs insn s)
                           (isa.air::ais-br sh header)
                           (return))
                          ((= (ldb (byte 1 0) insn) 1)
                           (isa.air::ais-br sh merge)
                           (return))
                          ((or (>= (+ s 1) 544) (= (aref (rsr-leader rs) (+ s 1)) 1))
                           (rsx-air-pc-set rs (isa.air::ais-const-i32 sh (+ s 1)))
                           (isa.air::ais-br sh header)
                           (return))))
                  (setq s (+ s 1))))))
          (isa.air::ais-set-block sh merge)
          nil)))))

  (defun rsx-air-sources (rs s0 s1 s2)
    "the three source ids for the plan, in the record's array"
    (declare (type rsx-air-shade rs) (type u32 s0 s1 s2))
    (let ((a (rsr-sources rs)))
      (setf (aref a 0) s0 (aref a 1) s1 (aref a 2) s2)
      a))

  (defun rsx-air-vp-src (rs insn k)
    "source K of the VP instruction INSN as a v4 id"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type (unsigned-byte 2) k))
    (let* ((sh (rsr-sh rs))
           (operand (ldb (byte 17 (case k (0 55) (1 38) (otherwise 21))) insn))
           (abs (ldb (byte 1 (+ 117 k)) insn))
           (csrc (ldb (byte 10 76) insn)))
      (let ((raw (case (ldb (byte 2 0) operand)
                   (1 (aref (rsr-r rs) (ldb (byte 6 2) operand)))
                   (2 (isa.air::ais-in sh (ldb (byte 4 72) insn)))
                   (3 (if (< csrc 468)
                          (isa.air::ais-buffer-load sh (aref (isa.air::ash-bank-handle sh) 0)
                                                     isa.air::+aty-v4f32+ isa.air::+aty-ptr-v4f32-const+
                                                     (isa.air::ais-const-i32 sh csrc) 0)
                          (isa.air::ais-const-v4f32 sh 0 0 0 0)))
                   (otherwise (isa.air::ais-const-v4f32 sh 0 0 0 0)))))
        (rsxair-vec-vp-operand-value sh raw (isa.rsx:vp-swizzle-sel operand) abs
                                     (ldb (byte 1 16) operand)))))

  (defun rsx-air-write-cond (condp code ccreg csel)
    "a write's condition, packed: CONDP (0: none), its CODE (SHADE-COND-LANE), the condition register,
     its swizzle"
    (declare (type u1 condp ccreg) (type (unsigned-byte 3) code) (type (unsigned-byte 8) csel))
    (logior (ash condp 12) (ash code 9) (ash ccreg 8) csel))

  (defun rsx-air-merge (rs old v mask wc)
    "the register OLD (an id) with V written in the lanes of MASK where the write condition WC holds"
    (declare (type rsx-air-shade rs) (type u32 old v wc) (type (unsigned-byte 4) mask))
    (let* ((sh (rsr-sh rs)) (condp (ldb (byte 1 12) wc)) (code (ldb (byte 3 9) wc))
           (cc (if (and (= condp 1) (/= code 0) (/= code 7))
                   (aref (rsr-ccb rs) (ldb (byte 1 8) wc))
                   old)))
      (rsxair-vec-shade-write-merge sh old v mask cc (ldb (byte 8 0) wc) code condp)))

  (defun rsx-air-store (rs bank i v mask wc)
    "register I of BANK := V in the lanes of MASK where the write condition WC holds"
    (declare (type rsx-air-shade rs) (type u32 bank i v wc) (type (unsigned-byte 4) mask))
    (if (= bank 2)
        (let* ((arr (rsr-o rs))
               (old (aref arr i))
               (new (rsx-air-merge rs old v mask wc)))
          (setf (aref arr i) new))
        (let* ((arr (if (= bank 1) (rsr-ccb rs) (if (= bank 3) (rsr-h rs) (rsr-r rs))))
               (old (aref arr i))
               (new (rsx-air-merge rs old v mask wc)))
          (setf (aref arr i) new))))

  (defun rsx-air-sat (rs v)
    "V saturated to [0, 1]"
    (let ((sh (rsr-sh rs)))
      (isa.air::ais-call sh isa.air::+ax-fmin-f32+ isa.air::+aty-v4f32+ 2
                         (isa.air::ais-call sh isa.air::+ax-fmax-f32+ isa.air::+aty-v4f32+ 2 v
                                            (isa.air::ais-const-v4f32 sh 0 0 0 0) 0 0)
                         (isa.air::ais-const-v4f32 sh #x3F800000 #x3F800000 #x3F800000 #x3F800000)
                         0 0)))

  (defun rsx-air-vp-write (rs insn v sca)
    "VP-WRITE-VEC (SCA 0) or VP-WRITE-SCA (SCA 1) of the value id V"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 v) (type u1 sca))
    (let* ((v (if (= (ldb (byte 1 122) insn) 1) (rsx-air-sat rs v) v))
           (at (if (= sca 1) 17 13))
           (mask (logior (ldb (byte 1 (+ at 3)) insn) (ash (ldb (byte 1 (+ at 2)) insn) 1)
                         (ash (ldb (byte 1 (+ at 1)) insn) 2) (ash (ldb (byte 1 at) insn) 3)))
           (csel (logior (ldb (byte 2 104) insn) (ash (ldb (byte 2 102) insn) 2)
                         (ash (ldb (byte 2 100) insn) 4) (ash (ldb (byte 2 98) insn) 6)))
           (wc (rsx-air-write-cond (ldb (byte 1 109) insn) (ldb (byte 3 106) insn)
                                   (ldb (byte 1 121) insn) csel))
           (dst (ldb (byte 5 2) insn))
           (vres (ldb (byte 1 126) insn))
           (ccs (ldb (byte 1 121) insn)))
      (if (= sca 0)
          (let ((dtmp (ldb (byte 6 111) insn)))
            (unless (= dtmp 63) (rsx-air-store rs 0 dtmp v mask wc))
            (when (and (= vres 1) (< dst 16)) (rsx-air-store rs 2 dst v mask wc))
            (when (and (= dtmp 63) (= vres 0)) (rsx-air-store rs 1 ccs v mask wc)))
          (let ((stmp (ldb (byte 6 7) insn)))
            (cond ((/= stmp 63) (rsx-air-store rs 0 stmp v mask wc))
                  ((= vres 0) (when (< dst 16) (rsx-air-store rs 2 dst v mask wc)))
                  (t (rsx-air-store rs 1 ccs v mask wc)))))
      nil))

  (defun rsx-air-vp-sample (rs insn)
    "a 2D vertex texture sample of unit 16 + source 1's bits 2..3, 0 when refused"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
    (let* ((sh (rsr-sh rs)) (u (ldb (byte 2 40) insn)) (unit (+ 16 u))
           (kind (aref (rsk-vtex-kind (rsr-key rs)) u))
           (coords (rsx-air-vp-src rs insn 0)))
      (declare (type u32 u unit coords) (type u8 kind))
      ;; the refusal is counted once by the caller with its reason, as the other ops are
      (unless (and (/= coords 0) (= kind (gfx-code texture-kind d2)))
        (return-from rsx-air-vp-sample 0))
      (let* ((x (isa.air::ais-extractelt sh isa.air::+aty-f32+ coords (isa.air::ais-const-i32 sh 0)))
             (y (isa.air::ais-extractelt sh isa.air::+aty-f32+ coords (isa.air::ais-const-i32 sh 1)))
             (v0 (isa.air::ais-undef sh isa.air::+aty-v2f32+))
             (v1 (isa.air::ais-insertelt sh isa.air::+aty-v2f32+ v0 x (isa.air::ais-const-i32 sh 0)))
             (xy (isa.air::ais-insertelt sh isa.air::+aty-v2f32+ v1 y (isa.air::ais-const-i32 sh 1)))
             (lod (isa.air::ais-extractelt sh isa.air::+aty-f32+ coords (isa.air::ais-const-i32 sh 3))))
        (declare (type u32 x y v0 v1 xy lod))
        (isa.air::ais-sample-lod sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit) xy lod))))

  (defun rsx-air-vp-insn (rs insn)
    "one VP instruction's vector and scalar operations"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
    (unless (and (= (ldb (byte 1 109) insn) 1) (= (ldb (byte 3 106) insn) 0))
      (let ((vi (isa.rsx:vp-decode-vec insn)) (si (isa.rsx:vp-decode-sca insn)))
        (let ((vk (rsx-air-op-kind 1 vi)) (sk (rsx-air-op-kind 0 si)))
          (cond ((< vi 0) (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                ((= vk *rsx-air-k-vnop*) nil)
                ((= vk *rsx-air-k-varl*) (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                ;; a move is its source: the cover has no plan for a copy
                ((= vk *rsx-air-k-vmov*)
                 (rsx-air-vp-write rs insn (rsx-air-vp-src rs insn 0) 0))
                ((= vk *rsx-air-k-vtxl*)
                 (let ((v (rsx-air-vp-sample rs insn)))
                   (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                       (rsx-air-vp-write rs insn v 0))))
                (t (let* ((s0 (rsx-air-vp-src rs insn 0)) (s1 (rsx-air-vp-src rs insn 1))
                          (s2 (rsx-air-vp-src rs insn 2))
                          (v (if (>= vk +rsx-air-plan-base+)
                                 (rsxair-plan (rsr-sh rs) (- vk +rsx-air-plan-base+)
                                              (rsx-air-sources rs s0 s1 s2))
                                 0)))
                     (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                         (rsx-air-vp-write rs insn v 0)))))
          (cond ((< si 0) (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                ((or (= sk *rsx-air-k-snop*) (rsx-air-flow-p sk)) nil)
                (t (let* ((s2 (rsx-air-vp-src rs insn 2))
                          (v (if (>= sk +rsx-air-plan-base+)
                                 (rsxair-plan (rsr-sh rs) (- sk +rsx-air-plan-base+)
                                              (rsx-air-sources rs 0 0 s2))
                                 0)))
                     (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                         (rsx-air-vp-write rs insn v 1))))))))
    nil)

  (defun rsx-air-vp-init (rs)
    "the banks start as the zero vector"
    (let ((z (isa.air::ais-const-v4f32 (rsr-sh rs) 0 0 0 0)))
      (dotimes (i 128)
        (setf (aref (rsr-r rs) i) z (aref (rsr-h rs) i) z (aref (rsr-ccb rs) i) z))
      (dotimes (i 16) (setf (aref (rsr-o rs) i) z))
      (setf (rsr-a rs) z (rsr-cc rs) z (rsr-v rs) z)))

  (defun rsx-air-fp-input-index (insn)
    "the fragment input location a named source reads: ATTR, or 4 + AREG when IDX
     asks for a texture input (an IDX source in a loop uses RSX-AIR-FP-INDEXED-INPUT)"
    (declare (type (unsigned-byte 128) insn))
    (if (= (ldb (byte 1 30) insn) 1)
        (+ 4 (ldb (byte 11 19) insn))
        (ldb (byte 4 109) insn)))

  (defun rsx-air-fp-slot (loc)
    "the interface slot of fragment input location LOC, 31 for none"
    (declare (type u8 loc))
    (case loc (0 0) (1 1) (2 2) (5 3) (7 4) (8 5) (9 6) (10 7) (11 8) (12 9) (13 10)
          (14 11) (15 12) (6 13) (3 15) (4 16) (otherwise 31)))

  (defun rsx-air-note-use (rs index half)
    "temporary INDEX is read or written as R (HALF 0) or as a half register"
    (declare (type rsx-air-shade rs) (type u32 index) (type u1 half))
    (let ((n (if (= half 1) (ash index -1) index)))
      (when (< n 48)
        (setf (aref (rsr-r-use rs) n)
              (logior (aref (rsr-r-use rs) n) (if (= half 1) 2 1)))))
    nil)

  (defun rsx-air-mixed-p (rs n)
    "1 when R N is used both as R and as a half register"
    (declare (type rsx-air-shade rs) (type u32 n))
    (if (and (< n 48) (= (aref (rsr-r-use rs) n) 3)) 1 0))

  (defun rsx-air-fp-mark-writes (rs depth from to)
    "mark in DEPTH's table the R, H and condition entries the slots FROM up to TO
     write, so a loop header can carry each one in a phi"
    (declare (type rsx-air-shade rs) (type u32 depth from to))
    (let ((s from) (address (rsr-address rs)) (off (* depth 128)))
      (declare (type u32 s off))
      (dotimes (i 128)
        (setf (aref (rsr-loop-wrote-r rs) (+ off i)) 0
              (aref (rsr-loop-wrote-h rs) (+ off i)) 0
              (aref (rsr-loop-wrote-ccb rs) (+ off i)) 0))
      (loop
        (when (or (>= s to) (>= s 1023)) (return))
        (let* ((insn (isa.rsx:fp-fetch address s))
               (c (isa.rsx:fp-has-constant insn))
               (i (isa.rsx:fp-decode insn)))
          (when (>= i 0)
            (let ((kind (rsx-air-fp-kind-of i)))
              (unless (or (rsx-air-fp-control-p kind)
                          (= kind *rsx-air-k-nop*)
                          (= kind *rsx-air-k-fenct*)
                          (= kind *rsx-air-k-fencb*))
                (when (= (ldb (byte 1 126) insn) 0)
                  (if (= (ldb (byte 1 103) insn) 1)
                      (setf (aref (rsr-loop-wrote-h rs) (+ off (ldb (byte 6 97) insn))) 1)
                      (setf (aref (rsr-loop-wrote-r rs) (+ off (ldb (byte 6 97) insn))) 1)))
                (when (= (ldb (byte 1 104) insn) 1)
                  (setf (aref (rsr-loop-wrote-ccb rs) (+ off (ldb (byte 1 94) insn))) 1)))))
          (setq s (+ s 1 c))))))

  (defun rsx-air-fp-scan (rs address)
    "the fragment program's length, the slots of its constants, the inputs it reads and how each R
     register is used (R, half, or both)"
    (declare (type rsx-air-shade rs) (type u32 address))
    (let ((s 0) (key (rsr-key rs)))
      (declare (type u32 s))
      (setf (rsr-const-count rs) 0 (rsr-in-used rs) 0 (rsr-loops rs) 0)
      (dotimes (i 48) (setf (aref (rsr-r-use rs) i) 0))
      ;; what the epilogue reads: one colour register per target (R0, R2, R3, R4), and R1 for depth
      (when (logtest (rsk-shader-control key) #x40)
        (let ((n (min 4 (max 1 (rsk-targets key)))))
          (dotimes (i n)
            (rsx-air-note-use rs (case i (0 0) (1 2) (2 3) (otherwise 4)) 0))))
      (when (logtest (rsk-shader-control key) #x0E)
        (rsx-air-note-use rs 1 0))
      (loop
        (when (>= s 1023) (return))
        (loop
          (when (= (rsr-loops rs) 0) (return))
          (when (< s (aref (rsr-scan-loop-end rs) (- (rsr-loops rs) 1))) (return))
          (setf (rsr-loops rs) (- (rsr-loops rs) 1)))
        (let* ((insn (isa.rsx:fp-fetch address s)) (c (isa.rsx:fp-has-constant insn)))
          (when (and (= c 1) (< (rsr-const-count rs) 252))
            (setf (aref (rsr-const-slot rs) (rsr-const-count rs)) (+ s 1)
                  (aref (rsr-slot-const rs) (+ s 1)) (rsr-const-count rs)
                  (rsr-const-count rs) (+ (rsr-const-count rs) 1)))
          (dotimes (k 3)
            (let* ((operand (ldb (byte 18 (case k (0 64) (1 32) (otherwise 0))) insn))
                   (type (ldb (byte 2 0) operand)))
              (when (= type 1)
                (if (and (= (ldb (byte 1 30) insn) 1) (> (rsr-loops rs) 0))
                    ;; an indexed input can name any of TEX0..9 when a loop selects it
                    (dotimes (k 10)
                      (let ((slot (rsx-air-fp-slot (+ 4 k))))
                        (when (< slot 31)
                          (setf (rsr-in-used rs)
                                (logior (rsr-in-used rs) (ash 1 slot))))))
                    (let ((i (rsx-air-fp-input-index insn)))
                      (when (< i 15)
                        (let ((slot (rsx-air-fp-slot i)))
                          (when (< slot 31)
                            (setf (rsr-in-used rs)
                                  (logior (rsr-in-used rs) (ash 1 slot)))))))))))
          ;; each temporary source and the destination, as R or as a half register
          (let ((op (isa.rsx::fp-opcode insn)))
            (unless (isa.rsx::fp-flow-p op)
              (dotimes (k 3)
                (let ((o (ldb (byte 18 (case k (0 64) (1 32) (otherwise 0))) insn)))
                  (when (= (ldb (byte 2 0) o) 0)
                    (rsx-air-note-use rs (ldb (byte 6 2) o) (ldb (byte 1 8) o)))))
              (when (= (ldb (byte 1 126) insn) 0)
                (rsx-air-note-use rs (ldb (byte 6 97) insn) (ldb (byte 1 103) insn)))))
          ;; a texture sample marks its unit and its dimension, so ais-begin-fragment declares it
          (let ((i (isa.rsx:fp-decode insn)))
            (when (>= i 0)
              (let ((kind (rsx-air-fp-kind-of i)))
                (when (or (= kind *rsx-air-k-loop*) (= kind *rsx-air-k-rep*))
                  (let ((end (ash (ldb (byte 32 0) insn) -2)))
                    (when (< (rsr-loops rs) 4)
                      (setf (aref (rsr-scan-loop-end rs) (rsr-loops rs)) end)
                      (setf (rsr-loops rs) (+ (rsr-loops rs) 1)))))
                (when (or (= kind *rsx-air-k-tex*) (= kind *rsx-air-k-txp*) (= kind *rsx-air-k-txd*)
                          (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                  (let* ((unit (ldb (byte 4 113) insn))
                         (tk (aref (isel::rsk-tex-kind (rsr-key rs)) unit))
                         (dim (rsx-air-kind-dim tk))
                         (iface (isa.air::ash-iface (rsr-sh rs))))
                    (setf (sif-sampler-used iface) (logior (sif-sampler-used iface) (ash 1 unit))
                          (aref (sif-sampler-dim iface) unit) dim
                          (aref (sif-sampler-flags iface) unit) (rsx-air-kind-flags tk)))))))
          (setq s (+ s 1 c))
          (when (= (ldb (byte 1 96) insn) 1) (return))))
      (setf (rsr-length rs) s (rsr-loops rs) 0)
      nil))

  (defun rsx-air-fp-indexed-input (rs insn)
    "the vec4 an IDX source reads: TEX0..9 selected by the innermost loop index"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
    (let* ((sh (rsr-sh rs)) (l (rsr-loops rs)))
      (if (= l 0)
          (let* ((i (+ 4 (ldb (byte 11 19) insn))) (slot (rsx-air-fp-slot i)))
            (if (< slot 31) (isa.air::ais-in sh slot) (isa.air::ais-const-v4f32 sh 0 0 0 1)))
          (let* ((idx (aref (rsr-loop-index rs) (- l 1)))
                 (sum (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-add+ idx
                                          (isa.air::ais-const-i32 sh (ldb (byte 11 19) insn))))
                 (sv (isa.air::ais-splat-i32 sh sum))
                 (v (isa.air::ais-const-v4f32 sh 0 0 0 1)))
            (declare (type u32 idx sum sv v))
            (dotimes (k 10 v)
              (let* ((kv (isa.air::ais-const-v4i32 sh k k k k))
                     (c (isa.air::ais-icmp sh isa.air::+aty-v4i1+ isa.air::+icmp-eq+ sv kv))
                     (slot (rsx-air-fp-slot (+ 4 k)))
                     (in (if (< slot 31) (isa.air::ais-in sh slot)
                             (isa.air::ais-const-v4f32 sh 0 0 0 1))))
                (setq v (isa.air::ais-select sh isa.air::+aty-v4f32+ c in v))))))))

  (defun rsx-air-fp-src (rs insn k)
    "source K of the FP instruction INSN as a v4 id, or 0 when a named input is not supported"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type (unsigned-byte 2) k))
    (let* ((sh (rsr-sh rs))
           (operand (ldb (byte 18 (case k (0 64) (1 32) (otherwise 0))) insn))
           (type (ldb (byte 2 0) operand)) (index (ldb (byte 6 2) operand))
           (fp16 (ldb (byte 1 8) operand))
           (prec (ldb (byte 3 (case k (0 51) (1 54) (otherwise 57))) insn))
           (abs (ldb (byte 1 (case k (0 93) (1 50) (otherwise 18))) insn)))
      ;; a half source names H for a temporary; an input or constant has no H form, and a register
      ;; used both as R and as H needs the packed form this bank does not hold
      (when (and (= fp16 1)
                 (or (/= type 0) (= (rsx-air-mixed-p rs (ash index -1)) 1)))
        (incf (rsr-failures rs))
        (incf *rsx-air-fail-src*)
        (return-from rsx-air-fp-src 0))
      (when (and (= type 0) (= fp16 1) (= prec 1)) (setq prec 0))
      ;; input 14 is the SSA input and has no AIR fragment parameter; 15 and above are zero
      (when (and (= type 1) (/= (ldb (byte 1 30) insn) 1)
                 (= (rsx-air-fp-input-index insn) 14))
        (incf (rsr-failures rs))
        (incf *rsx-air-fail-src*)
        (return-from rsx-air-fp-src 0))
      (let* ((raw (case type
                    (0 (if (= fp16 1) (aref (rsr-h rs) index) (aref (rsr-r rs) index)))
                    (1 (if (= (ldb (byte 1 30) insn) 1)
                           (let ((v (rsx-air-fp-indexed-input rs insn)))
                             (if (= (ldb (byte 1 31) insn) 1)
                                 (isa.air::ais-fop
                                  sh isa.air::+aty-v4f32+ isa.air::+binop-mul+ v
                                  (isa.air::ais-splat
                                   sh (isa.air::ais-extractelt
                                       sh isa.air::+aty-f32+ (isa.air::ais-in sh 0)
                                       (isa.air::ais-const-i32 sh 3))))
                                 v))
                           (let ((i (rsx-air-fp-input-index insn)))
                             (when (or (< i 4) (> i 13)) (setq prec 0))
                             (if (or (>= i 15) (>= (rsx-air-fp-slot i) 31))
                                 (isa.air::ais-const-v4f32 sh 0 0 0 0)
                                 (let ((v (isa.air::ais-in sh (rsx-air-fp-slot i))))
                                   (when (or (= i 1) (= i 2)) (setq v (rsx-air-sat rs v)))
                                   (if (and (= (ldb (byte 1 31) insn) 1) (>= i 4) (<= i 13))
                                       (isa.air::ais-fop
                                        sh isa.air::+aty-v4f32+ isa.air::+binop-mul+ v
                                        (isa.air::ais-splat
                                         sh (isa.air::ais-extractelt
                                             sh isa.air::+aty-f32+ (isa.air::ais-in sh 0)
                                             (isa.air::ais-const-i32 sh 3))))
                                       v))))))
                    (2 (isa.air::ais-buffer-load sh (aref (isa.air::ash-bank-handle sh) 1)
                                                  isa.air::+aty-v4f32+ isa.air::+aty-ptr-v4f32-const+
                                                  (isa.air::ais-const-i32 sh (+ +rsx-fp-params+
                                                                                 (aref (rsr-slot-const rs)
                                                                                       (+ (rsr-pc rs) 1)))) 0))
                    (otherwise (isa.air::ais-const-v4f32 sh 0 0 0 0)))))
        ;; the 3-bit field again: ctil types a variable set in a branch as any integer
        (rsxair-vec-fp-operand-value sh raw (ldb (byte 8 9) operand) (ldb (byte 3 0) prec) abs
                                     (ldb (byte 1 17) operand)))))

  (defun rsx-air-fp-write (rs insn v)
    "the fragment result V written to its register, or a named refusal"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 v))
    (let* ((sh (rsr-sh rs))
           (code (ldb (byte 3 82) insn))
           (ccreg (ldb (byte 1 95) insn))
           (csel (ldb (byte 8 85) insn))
           (mask (ldb (byte 4 105) insn))
           (scale (ldb (byte 3 60) insn))
           (dh (ldb (byte 1 103) insn))
           (prec (ldb (byte 2 118) insn))
           (ccm (ldb (byte 1 94) insn))
           (setcc (ldb (byte 1 104) insn)))
      (when (= code 0) (return-from rsx-air-fp-write nil))
      (let ((wc (rsx-air-write-cond 1 code ccreg csel)))
        (if (= (ldb (byte 1 126) insn) 1)
            (when (= setcc 1)
              (let ((scaled (rsxair-lane-fp-scale-lane sh v scale)))
                (rsx-air-store rs 1 ccm scaled mask wc)))
            (progn
              ;; a half destination writes the H bank; a register used both as R and as H needs the
              ;; packed form this bank does not hold
              (when (and (= dh 1)
                         (= (rsx-air-mixed-p rs (ash (ldb (byte 6 97) insn) -1)) 1))
                (incf (rsr-failures rs))
                (incf *rsx-air-fail-write*)
                (return-from rsx-air-fp-write nil))
              (let* ((op (isa.rsx::fp-opcode insn))
                     (res (rsxair-lane-fp-result-precision
                           sh
                           (rsxair-lane-fp-half-if
                            sh
                            (rsxair-lane-fp-scale-lane sh v scale)
                            dh)
                           dh prec (ldb (byte 1 127) insn)
                           (if (isa.rsx::fp-exempt-p op) 1 0))))
                (if (= dh 1)
                    (rsx-air-store rs 3 (ldb (byte 6 97) insn) res mask wc)
                    (rsx-air-store rs 0 (ldb (byte 6 97) insn) res mask wc))
                (when (= setcc 1) (rsx-air-store rs 1 ccm res mask wc)))))))
    nil)

  (defun rsx-air-sample-signed (rs v mask)
    "V's channels in MASK expanded from an unsigned byte to a signed one: (b-256)/127 clamped at -1"
    (declare (type rsx-air-shade rs) (type u32 v) (type u8 mask))
    (let* ((sh (rsr-sh rs))
           (c255 (isa.air::ais-splat sh (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-scale+))))
           (c127h (isa.air::ais-splat sh (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-half+))))
           (c256 (isa.air::ais-splat sh (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-bias+))))
           (c127 (isa.air::ais-splat sh (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-max+))))
           (cm1 (isa.air::ais-splat sh (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-snorm-floor+))))
           (b (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-mul+ v c255))
           (neg (isa.air::ais-fcmp sh isa.air::+aty-v4i1+ isa.air::+fcmp-oge+ b c127h))
           (d (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-sub+ b c256))
           (s (isa.air::ais-select sh isa.air::+aty-v4f32+ neg d b))
           (q (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-sdiv+ s c127))
           (lo (isa.air::ais-fcmp sh isa.air::+aty-v4i1+ isa.air::+fcmp-olt+ q cm1))
           (s2 (isa.air::ais-select sh isa.air::+aty-v4f32+ lo cm1 q)))
      (isa.air::ais-merge sh v s2 mask)))

  (defun rsx-air-sample-srgb (rs v mask)
    "V's channels in MASK decoded from sRGB to linear, one channel at a time"
    (declare (type rsx-air-shade rs) (type u32 v) (type u8 mask))
    (let ((sh (rsr-sh rs)) (out v))
      (declare (type u32 out))
      (dotimes (c 4)
        (when (logbitp c mask)
          (let* ((i (isa.air::ais-const-i32 sh c))
                 (x (isa.air::ais-extractelt sh isa.air::+aty-f32+ v i))
                 (lo (isa.air::ais-fop sh isa.air::+aty-f32+ isa.air::+binop-mul+ x
                                       (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-scale+))))
                 (t1 (isa.air::ais-fop sh isa.air::+aty-f32+ isa.air::+binop-add+ x
                                       (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-offset+))))
                 (t2 (isa.air::ais-fop sh isa.air::+aty-f32+ isa.air::+binop-sdiv+ t1
                                       (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-gain+))))
                 (hi (isa.air::ais-call sh isa.air::+ax-pow-f32+ isa.air::+aty-f32+ 2 t2
                                        (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-power+)) 0 0))
                 (small (isa.air::ais-fcmp sh isa.air::+aty-i1+ isa.air::+fcmp-ole+ x
                                           (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-srgb-threshold+))))
                 (d (isa.air::ais-select sh isa.air::+aty-f32+ small lo hi)))
            (setq out (isa.air::ais-insertelt sh isa.air::+aty-v4f32+ out d i)))))
      out))

  (defun rsx-air-sample-expand (rs v mask)
    "V's channels in MASK expanded: x * 2 - 1"
    (declare (type rsx-air-shade rs) (type u32 v) (type u8 mask))
    (let* ((sh (rsr-sh rs))
           (two (isa.air::ais-splat sh (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-expand-scale+))))
           (one (isa.air::ais-splat sh (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-expand-bias+))))
           (m (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-mul+ v two))
           (e (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-sub+ m one)))
      (isa.air::ais-merge sh v e mask)))

  (defun rsx-air-sample-kill (rs v)
    "discard the fragment when V's alpha is 0: the kill block branches back to the continuation"
    (declare (type rsx-air-shade rs) (type u32 v))
    (let* ((sh (rsr-sh rs))
           (a (isa.air::ais-extractelt sh isa.air::+aty-f32+ v
                                       (isa.air::ais-const-i32 sh isa.rsx:+rsx-tex-kill-component+)))
           (c (isa.air::ais-fcmp sh isa.air::+aty-i1+ isa.air::+fcmp-oeq+ a
                                 (isa.air::ais-const-f32 sh (f32-bits isa.rsx:+rsx-tex-kill-value+))))
           (cur (isa.air::ash-cur-bb sh))
           (kill (isa.air::ais-begin-block sh))
           (cont (isa.air::ais-begin-block sh)))
      (declare (type u32 cur kill cont))
      (isa.air::ais-set-block sh cur)
      (isa.air::ais-condbr sh c kill cont)
      (isa.air::ais-set-block sh kill)
      (isa.air::ais-kill sh)
      (isa.air::ais-br sh cont)
      (isa.air::ais-set-block sh cont)
      nil))

  (defun rsx-air-fp-v2-of (sh v)
    "the x and y components of V as a v2f32"
    (declare (type u32 v))
    (let* ((v0 (isa.air::ais-undef sh isa.air::+aty-v2f32+))
           (v1 (isa.air::ais-insertelt
                sh isa.air::+aty-v2f32+ v0
                (isa.air::ais-extractelt sh isa.air::+aty-f32+ v (isa.air::ais-const-i32 sh 0))
                (isa.air::ais-const-i32 sh 0))))
      (isa.air::ais-insertelt
       sh isa.air::+aty-v2f32+ v1
       (isa.air::ais-extractelt sh isa.air::+aty-f32+ v (isa.air::ais-const-i32 sh 1))
       (isa.air::ais-const-i32 sh 1))))

  (defun rsx-air-fp-v3-of (sh v)
    "the x, y and z components of V as a v3f32"
    (declare (type u32 v))
    (let* ((v0 (isa.air::ais-undef sh isa.air::+aty-v3f32+))
           (v1 (isa.air::ais-insertelt
                sh isa.air::+aty-v3f32+ v0
                (isa.air::ais-extractelt sh isa.air::+aty-f32+ v (isa.air::ais-const-i32 sh 0))
                (isa.air::ais-const-i32 sh 0)))
           (v2 (isa.air::ais-insertelt
                sh isa.air::+aty-v3f32+ v1
                (isa.air::ais-extractelt sh isa.air::+aty-f32+ v (isa.air::ais-const-i32 sh 1))
                (isa.air::ais-const-i32 sh 1))))
      (isa.air::ais-insertelt
       sh isa.air::+aty-v3f32+ v2
       (isa.air::ais-extractelt sh isa.air::+aty-f32+ v (isa.air::ais-const-i32 sh 2))
       (isa.air::ais-const-i32 sh 2))))

  (defun rsx-air-fp-sample (rs insn coords dx dy kind)
    "a 2D, 3D or cube texture sample or a 2D or cube shadow compare of the unit in INSN
     from COORDS, DX and DY the txd gradients, 0 when refused"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn)
             (type u32 coords dx dy kind))
    (let* ((sh (rsr-sh rs)) (unit (ldb (byte 4 113) insn))
           (control (aref (rsk-tex-control (rsr-key rs)) unit))
           (tk (aref (rsk-tex-kind (rsr-key rs)) unit)))
      (declare (type u8 unit tk) (type u32 control))
      ;; tex, txp, txd, txb and txl; an unbound unit samples its 2D dummy, and the unit must be
      ;; 2D, 3D, cube, 2D shadow or cube shadow
      (unless (and (or (= kind *rsx-air-k-tex*) (= kind *rsx-air-k-txp*)
                       (= kind *rsx-air-k-txd*) (= kind *rsx-air-k-txb*)
                       (= kind *rsx-air-k-txl*))
                   (or (= tk 0) (= tk 1) (= tk 2) (= tk 3) (= tk 4) (= tk 5)))
        (incf (rsr-failures rs))
        (return-from rsx-air-fp-sample 0))
      ;; the AIR gradient, bias and level samples for a 3D unit are refused
      (when (and (or (= kind *rsx-air-k-txd*) (= kind *rsx-air-k-txb*)
                     (= kind *rsx-air-k-txl*))
                 (= tk 2))
        (return-from rsx-air-fp-sample 0))
      ;; unnormalised coordinates divide by width, height and depth (1 for a cube, so x and y
      ;; scale and z stays). The gradients of a txd are not rescaled, so an unnormalised txd is
      ;; refused.
      (when (and (= kind *rsx-air-k-txd*) (= (ldb (byte 1 12) control) 1))
        (return-from rsx-air-fp-sample 0))
      (let* ((x (isa.air::ais-extractelt sh isa.air::+aty-f32+ coords (isa.air::ais-const-i32 sh 0)))
             (y (isa.air::ais-extractelt sh isa.air::+aty-f32+ coords (isa.air::ais-const-i32 sh 1)))
             (v (if (or (= tk 0) (= tk 1) (= tk 4))
                    (let* ((v0 (isa.air::ais-undef sh isa.air::+aty-v2f32+))
                           (v1 (isa.air::ais-insertelt sh isa.air::+aty-v2f32+ v0 x
                                                       (isa.air::ais-const-i32 sh 0)))
                           (xy (isa.air::ais-insertelt sh isa.air::+aty-v2f32+ v1 y
                                                       (isa.air::ais-const-i32 sh 1)))
                           ;; unnormalised coordinates are in texels: divided by the unit's size
                           (xy (if (= (ldb (byte 1 12) control) 1)
                                   (let* ((size (aref (rsk-tex-size (rsr-key rs)) unit))
                                          (wf (float (logand size #xFFFF) 1.0))
                                          (hf (float (ldb (byte 16 16) size) 1.0))
                                          (sv (isa.air::ais-insertelt
                                               sh isa.air::+aty-v2f32+
                                               (isa.air::ais-insertelt
                                                sh isa.air::+aty-v2f32+
                                                (isa.air::ais-undef sh isa.air::+aty-v2f32+)
                                                (isa.air::ais-const-f32 sh (f32-bits wf))
                                                (isa.air::ais-const-i32 sh 0))
                                               (isa.air::ais-const-f32 sh (f32-bits hf))
                                               (isa.air::ais-const-i32 sh 1))))
                                     (isa.air::ais-fop sh isa.air::+aty-v2f32+
                                                       isa.air::+binop-sdiv+ xy sv))
                                   xy))
                           ;; txp divides the coordinates by w; a cube direction is not divided
                           (xy (if (= kind *rsx-air-k-txp*)
                                   (let* ((w (isa.air::ais-extractelt
                                              sh isa.air::+aty-f32+ coords
                                              (isa.air::ais-const-i32 sh 3)))
                                          (w0 (isa.air::ais-insertelt
                                               sh isa.air::+aty-v2f32+
                                               (isa.air::ais-undef sh isa.air::+aty-v2f32+) w
                                               (isa.air::ais-const-i32 sh 0)))
                                          (w2 (isa.air::ais-insertelt
                                               sh isa.air::+aty-v2f32+ w0 w
                                               (isa.air::ais-const-i32 sh 1))))
                                     (isa.air::ais-fop sh isa.air::+aty-v2f32+
                                                       isa.air::+binop-sdiv+ xy w2))
                                   xy)))
                      (if (= tk 4)
                          (let ((ref (isa.air::ais-extractelt
                                      sh isa.air::+aty-f32+ coords
                                      (isa.air::ais-const-i32 sh 2))))
                            (cond
                              ((= kind *rsx-air-k-txd*)
                               (isa.air::ais-sample-compare-2d-grad
                                sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                xy ref (rsx-air-fp-v2-of sh dx) (rsx-air-fp-v2-of sh dy)))
                              ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                               (let ((lod (isa.air::ais-extractelt sh isa.air::+aty-f32+ dx
                                                                   (isa.air::ais-const-i32 sh 0))))
                                 (if (= kind *rsx-air-k-txl*)
                                     (isa.air::ais-sample-compare-2d
                                      sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                      xy ref 1 lod)
                                     (isa.air::ais-sample-compare-2d
                                      sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                      xy ref 0 lod))))
                              (t
                               (isa.air::ais-sample-compare-2d
                                sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                xy ref))))
                          (cond
                            ((= kind *rsx-air-k-txd*)
                             (isa.air::ais-sample-grad
                              sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                              xy (rsx-air-fp-v2-of sh dx) (rsx-air-fp-v2-of sh dy)))
                            ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                             (let ((lod (isa.air::ais-extractelt sh isa.air::+aty-f32+ dx
                                                                 (isa.air::ais-const-i32 sh 0))))
                               (if (= kind *rsx-air-k-txl*)
                                   (isa.air::ais-sample-lod sh (isa.air::ais-tex sh unit)
                                                            (isa.air::ais-samp sh unit) xy lod)
                                   (isa.air::ais-sample-bias sh (isa.air::ais-tex sh unit)
                                                             (isa.air::ais-samp sh unit) xy lod))))
                            (t
                             (isa.air::ais-sample sh (isa.air::ais-tex sh unit)
                                                  (isa.air::ais-samp sh unit) xy)))))
                    (let* ((z (isa.air::ais-extractelt sh isa.air::+aty-f32+ coords
                                                       (isa.air::ais-const-i32 sh 2)))
                           (v0 (isa.air::ais-undef sh isa.air::+aty-v3f32+))
                           (v1 (isa.air::ais-insertelt sh isa.air::+aty-v3f32+ v0 x
                                                       (isa.air::ais-const-i32 sh 0)))
                           (v2 (isa.air::ais-insertelt sh isa.air::+aty-v3f32+ v1 y
                                                       (isa.air::ais-const-i32 sh 1)))
                           (xyz (isa.air::ais-insertelt sh isa.air::+aty-v3f32+ v2 z
                                                        (isa.air::ais-const-i32 sh 2)))
                           ;; unnormalised 3D coordinates are divided by width, height and depth
                           (xyz (if (= (ldb (byte 1 12) control) 1)
                                   (let* ((size (aref (rsk-tex-size (rsr-key rs)) unit))
                                          (wf (float (logand size #xFFFF) 1.0))
                                          (hf (float (ldb (byte 16 16) size) 1.0))
                                          (df (float (aref (rsk-tex-depth (rsr-key rs)) unit) 1.0))
                                          (sv (isa.air::ais-insertelt
                                               sh isa.air::+aty-v3f32+
                                               (isa.air::ais-insertelt
                                                sh isa.air::+aty-v3f32+
                                                (isa.air::ais-insertelt
                                                 sh isa.air::+aty-v3f32+
                                                 (isa.air::ais-undef sh isa.air::+aty-v3f32+)
                                                 (isa.air::ais-const-f32 sh (f32-bits wf))
                                                 (isa.air::ais-const-i32 sh 0))
                                                (isa.air::ais-const-f32 sh (f32-bits hf))
                                                (isa.air::ais-const-i32 sh 1))
                                               (isa.air::ais-const-f32 sh (f32-bits df))
                                               (isa.air::ais-const-i32 sh 2))))
                                     (isa.air::ais-fop sh isa.air::+aty-v3f32+
                                                       isa.air::+binop-sdiv+ xyz sv))
                                   xyz))
                           ;; txp of 3D divides by w; the cube direction is not divided
                           (xyz (if (and (= kind *rsx-air-k-txp*) (= tk 2))
                                   (let* ((w (isa.air::ais-extractelt
                                              sh isa.air::+aty-f32+ coords
                                              (isa.air::ais-const-i32 sh 3)))
                                          (w0 (isa.air::ais-insertelt
                                               sh isa.air::+aty-v3f32+
                                               (isa.air::ais-undef sh isa.air::+aty-v3f32+) w
                                               (isa.air::ais-const-i32 sh 0)))
                                          (w1 (isa.air::ais-insertelt
                                               sh isa.air::+aty-v3f32+ w0 w
                                               (isa.air::ais-const-i32 sh 1)))
                                          (w3 (isa.air::ais-insertelt
                                               sh isa.air::+aty-v3f32+ w1 w
                                               (isa.air::ais-const-i32 sh 2))))
                                     (isa.air::ais-fop sh isa.air::+aty-v3f32+
                                                       isa.air::+binop-sdiv+ xyz w3))
                                   xyz)))
                      (cond
                        ((= tk 2)
                         (isa.air::ais-sample-3d sh (isa.air::ais-tex sh unit)
                                                 (isa.air::ais-samp sh unit) xyz))
                        ((= tk 5)
                         (let ((ref (isa.air::ais-extractelt
                                     sh isa.air::+aty-f32+ coords
                                     (isa.air::ais-const-i32 sh 3))))
                           (cond
                             ((= kind *rsx-air-k-txd*)
                              (isa.air::ais-sample-compare-cube-grad
                               sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                               xyz ref (rsx-air-fp-v3-of sh dx) (rsx-air-fp-v3-of sh dy)))
                             ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                              (let ((lod (isa.air::ais-extractelt sh isa.air::+aty-f32+ dx
                                                                  (isa.air::ais-const-i32 sh 0))))
                                (if (= kind *rsx-air-k-txl*)
                                    (isa.air::ais-sample-compare-cube
                                     sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                     xyz ref 1 lod)
                                    (isa.air::ais-sample-compare-cube
                                     sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                     xyz ref 0 lod))))
                             (t
                              (isa.air::ais-sample-compare-cube
                               sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                               xyz ref)))))
                        (t
                         (cond
                           ((= kind *rsx-air-k-txd*)
                            (isa.air::ais-sample-cube-grad
                             sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                             xyz (rsx-air-fp-v3-of sh dx) (rsx-air-fp-v3-of sh dy)))
                           ((or (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                            (let ((lod (isa.air::ais-extractelt sh isa.air::+aty-f32+ dx
                                                                (isa.air::ais-const-i32 sh 0))))
                              (if (= kind *rsx-air-k-txl*)
                                  (isa.air::ais-sample-cube
                                   sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                   xyz 1 lod)
                                  (isa.air::ais-sample-cube
                                   sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                                   xyz 0 lod))))
                           (t
                            (isa.air::ais-sample-cube
                             sh (isa.air::ais-tex sh unit) (isa.air::ais-samp sh unit)
                             xyz))))))))
             (ops (isa.rsx:rsx-sample-ops control (ldb (byte 1 117) insn))))
        (dotimes (i 3)
          (let ((e (ldb (byte 8 (* 8 i)) ops)))
            (when (/= e 0)
              (let ((op (ldb (byte 4 0) e)) (mask (ldb (byte 4 4) e)))
                (declare (type u8 op mask))
                (case op
                  (1 (setq v (rsx-air-sample-signed rs v mask)))
                  (2 (setq v (rsx-air-sample-srgb rs v mask)))
                  (otherwise (setq v (rsx-air-sample-expand rs v mask))))))))
        (when (logbitp 13 control) (rsx-air-sample-kill rs v))
        v)))

  (defun rsx-air-fp-insn (rs insn)
    "one fragment instruction's result"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
    (let ((i (isa.rsx:fp-decode insn)))
      (when (< i 0) (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*) (return-from rsx-air-fp-insn nil))
      (let ((kind (rsx-air-fp-kind-of i)))
        (cond ((or (= kind *rsx-air-k-nop*) (= kind *rsx-air-k-fenct*) (= kind *rsx-air-k-fencb*)) nil)
              ((rsx-air-fp-control-p kind) (incf (rsr-failures rs)) (incf *rsx-air-fail-flow*))
              ;; a move is its source: the cover has no plan for a copy
              ((= kind *rsx-air-k-mov*)
               (rsx-air-fp-write rs insn (rsx-air-fp-src rs insn 0)))
              (t (let* ((s0 (rsx-air-fp-src rs insn 0)) (s1 (rsx-air-fp-src rs insn 1))
                        (s2 (rsx-air-fp-src rs insn 2)))
                   (cond
                     ((or (= kind *rsx-air-k-tex*) (= kind *rsx-air-k-txp*) (= kind *rsx-air-k-txd*)
                          (= kind *rsx-air-k-txb*) (= kind *rsx-air-k-txl*))
                      (let ((v (rsx-air-fp-sample rs insn s0 s1 s2 kind)))
                        (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                            (rsx-air-fp-write rs insn v))))
                     (t (let ((v (if (>= kind +rsx-air-plan-base+)
                                     (rsxair-plan (rsr-sh rs) (- kind +rsx-air-plan-base+)
                                                  (rsx-air-sources rs s0 s1 s2))
                                     0)))
                          (if (= v 0) (progn (incf (rsr-failures rs)) (incf *rsx-air-fail-plan*))
                              (rsx-air-fp-write rs insn v)))))))))
      nil))

  (defun rsx-air-fp-cond (rs insn)
    "the condition of a fragment flow instruction as an i1 AIR handle"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
    (let* ((sh (rsr-sh rs))
           (code (ldb (byte 3 82) insn))
           (pred 0)
           (zero (isa.air::ais-const-f32 sh 0))
           (any (isa.air::ais-const-i32 sh 0)))
      (declare (type u8 code) (type u16 pred) (type u32 zero any))
      (when (= code 7) (return-from rsx-air-fp-cond (isa.air::ais-const-i1 sh 1)))
      (when (= code 0) (return-from rsx-air-fp-cond (isa.air::ais-const-i1 sh 0)))
      (setq pred (case code
                   (1 isa.air::+fcmp-olt+)
                   (2 isa.air::+fcmp-oeq+)
                   (3 isa.air::+fcmp-ole+)
                   (4 isa.air::+fcmp-ogt+)
                   (5 isa.air::+fcmp-one+)
                   (otherwise isa.air::+fcmp-oge+)))
      (let ((cvec (isa.air::ais-swizzle
                   sh (aref (rsr-ccb rs) (ldb (byte 1 95) insn))
                   (ldb (byte 8 85) insn))))
        (declare (type u32 cvec))
        (dotimes (k 4)
          (let* ((idx (isa.air::ais-const-i32 sh k))
                 (x (isa.air::ais-extractelt sh isa.air::+aty-f32+ cvec idx))
                 (b (isa.air::ais-fcmp sh isa.air::+aty-i1+ pred x zero))
                 (u (isa.air::ais-cast sh isa.air::+aty-i32+ isa.air::+cast-zext+ b)))
            (declare (type u32 idx x b u))
            (setq any (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-or+ any u)))))
      (isa.air::ais-icmp sh isa.air::+aty-i1+ isa.air::+icmp-ne+ any
                         (isa.air::ais-const-i32 sh 0))))

  (defun rsx-air-fp-if-save (rs depth)
    "save the current register banks as an IFE entry state at DEPTH"
    (declare (type rsx-air-shade rs) (type u32 depth))
    (let ((off (* depth 128)))
      (declare (type u32 off))
      (dotimes (i 128)
        (setf (aref (rsr-if-r rs) (+ off i)) (aref (rsr-r rs) i)
              (aref (rsr-if-h rs) (+ off i)) (aref (rsr-h rs) i)
              (aref (rsr-if-ccb rs) (+ off i)) (aref (rsr-ccb rs) i)))))

  (defun rsx-air-fp-if-restore (rs depth)
    "restore the IFE entry register banks at DEPTH"
    (declare (type rsx-air-shade rs) (type u32 depth))
    (let ((off (* depth 128)))
      (declare (type u32 off))
      (dotimes (i 128)
        (setf (aref (rsr-r rs) i) (aref (rsr-if-r rs) (+ off i))
              (aref (rsr-h rs) i) (aref (rsr-if-h rs) (+ off i))
              (aref (rsr-ccb rs) i) (aref (rsr-if-ccb rs) (+ off i))))))

  (defun rsx-air-fp-if-save-then (rs depth)
    "save the current register banks as the IFE then state at DEPTH"
    (declare (type rsx-air-shade rs) (type u32 depth))
    (let ((off (* depth 128)))
      (declare (type u32 off))
      (dotimes (i 128)
        (setf (aref (rsr-then-r rs) (+ off i)) (aref (rsr-r rs) i)
              (aref (rsr-then-h rs) (+ off i)) (aref (rsr-h rs) i)
              (aref (rsr-then-ccb rs) (+ off i)) (aref (rsr-ccb rs) i)))))

  (defun rsx-air-fp-exit-add (rs d cur)
    "add the register state at CUR to loop depth D's exit chain -> its exit block"
    (declare (type rsx-air-shade rs) (type u32 d cur))
    (let* ((sh (rsr-sh rs))
           (off (* d 128))
           (prev (aref (rsr-loop-exit-block rs) d))
           (any (aref (rsr-loop-exit-any rs) d)))
      (declare (type u32 off prev) (type u8 any))
      (when (> (+ (isa.air::ash-bb-n sh) 1) (isa.air::ais-max-bbs))
        (incf (rsr-failures rs))
        (incf *rsx-air-fail-flow*)
        (return-from rsx-air-fp-exit-add 0))
      (let ((x (isa.air::ais-begin-block sh)))
        (declare (type u32 x))
        (when (= (isa.air::ais-failed sh) 1)
          (incf (rsr-failures rs))
          (incf *rsx-air-fail-flow*)
          (return-from rsx-air-fp-exit-add 0))
        (when (= any 1)
          (dotimes (i 128)
            (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
              (let ((new (aref (rsr-r rs) i)) (old (aref (rsr-loop-exit-r rs) (+ off i))))
                (setf (aref (rsr-loop-exit-r rs) (+ off i))
                      (if (/= new old)
                          (isa.air::ais-phi sh isa.air::+aty-v4f32+ new cur old prev)
                          old))))
            (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
              (let ((new (aref (rsr-h rs) i)) (old (aref (rsr-loop-exit-h rs) (+ off i))))
                (setf (aref (rsr-loop-exit-h rs) (+ off i))
                      (if (/= new old)
                          (isa.air::ais-phi sh isa.air::+aty-v4f32+ new cur old prev)
                          old))))
            (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
              (let ((new (aref (rsr-ccb rs) i)) (old (aref (rsr-loop-exit-ccb rs) (+ off i))))
                (setf (aref (rsr-loop-exit-ccb rs) (+ off i))
                      (if (/= new old)
                          (isa.air::ais-phi sh isa.air::+aty-v4f32+ new cur old prev)
                          old)))))
          (isa.air::ais-set-block sh prev)
          (isa.air::ais-br sh x))
        (unless (= any 1)
          (dotimes (i 128)
            (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
              (setf (aref (rsr-loop-exit-r rs) (+ off i)) (aref (rsr-r rs) i)))
            (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
              (setf (aref (rsr-loop-exit-h rs) (+ off i)) (aref (rsr-h rs) i)))
            (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
              (setf (aref (rsr-loop-exit-ccb rs) (+ off i)) (aref (rsr-ccb rs) i)))))
        (setf (aref (rsr-loop-exit-block rs) d) x
              (aref (rsr-loop-exit-any rs) d) 1)
        x)))

  (defun rsx-air-fp-loop (rs insn next end depth)
    "lower one LOOP or REP at NEXT whose body ends at END; returns END"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn)
             (type u32 next end depth))
    (let* ((sh (rsr-sh rs))
           (count (ldb (byte 8 34) insn))
           (start (ldb (byte 8 42) insn))
           (step (wrap 32 (sext 8 (ldb (byte 8 51) insn))))
           (code (ldb (byte 3 82) insn))
           (d (rsr-loops rs)))
      (declare (type u32 count start step d) (type u8 code))
      (cond
        ((or (<= end next) (= count 0) (= code 0) (>= d 4)) end)
        ((> (+ (isa.air::ash-bb-n sh) (if (= code 7) 3 4)) (isa.air::ais-max-bbs))
         (incf (rsr-failures rs))
         (incf *rsx-air-fail-flow*)
         end)
        (t
         (let* ((cur (isa.air::ash-cur-bb sh))
                (header (isa.air::ais-begin-block sh))
                (latch (isa.air::ais-begin-block sh))
                (skip (if (= code 7) 0 (isa.air::ais-begin-block sh)))
                (cnt0 (isa.air::ais-const-i32 sh count))
                (idx0 (isa.air::ais-const-i32 sh start))
                (one (isa.air::ais-const-i32 sh 1))
                (zero (isa.air::ais-const-i32 sh 0))
                (stepc (isa.air::ais-const-i32 sh step)))
           (declare (type u32 cur header latch skip cnt0 idx0 one zero stepc))
           (setf (aref (rsr-loop-entry-depth rs) d) depth
                 (aref (rsr-loop-exit-any rs) d) 0)
           (isa.air::ais-set-block sh cur)
           (if (= code 7)
               (isa.air::ais-br sh header)
               (isa.air::ais-condbr sh (rsx-air-fp-cond rs insn) header skip))
           (isa.air::ais-set-block sh header)
           (let* ((cnt (isa.air::ais-phi sh isa.air::+aty-i32+ cnt0 cur cnt0 latch))
                  (idx (isa.air::ais-phi sh isa.air::+aty-i32+ idx0 cur idx0 latch))
                  (off (* d 128)))
             (declare (type u32 cnt idx off))
             (setf (aref (rsr-loop-index rs) d) idx)
             (rsx-air-fp-mark-writes rs d next end)
             (dotimes (i 128)
               (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                 (let* ((v (aref (rsr-r rs) i))
                        (p (isa.air::ais-phi sh isa.air::+aty-v4f32+ v cur v latch)))
                   (setf (aref (rsr-r rs) i) p
                         (aref (rsr-loop-phi-r rs) (+ off i)) p)))
               (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                 (let* ((v (aref (rsr-h rs) i))
                        (p (isa.air::ais-phi sh isa.air::+aty-v4f32+ v cur v latch)))
                   (setf (aref (rsr-h rs) i) p
                         (aref (rsr-loop-phi-h rs) (+ off i)) p)))
               (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                 (let* ((v (aref (rsr-ccb rs) i))
                        (p (isa.air::ais-phi sh isa.air::+aty-v4f32+ v cur v latch)))
                   (setf (aref (rsr-ccb rs) i) p
                         (aref (rsr-loop-phi-ccb rs) (+ off i)) p))))
             (when (/= code 7)
               (setf (aref (rsr-loop-exit-block rs) d) skip
                     (aref (rsr-loop-exit-any rs) d) 1)
               (dotimes (i 128)
                 (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                   (setf (aref (rsr-loop-exit-r rs) (+ off i))
                         (isa.air::ais-phi-v0 sh (aref (rsr-loop-phi-r rs) (+ off i)))))
                 (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                   (setf (aref (rsr-loop-exit-h rs) (+ off i))
                         (isa.air::ais-phi-v0 sh (aref (rsr-loop-phi-h rs) (+ off i)))))
                 (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                   (setf (aref (rsr-loop-exit-ccb rs) (+ off i))
                         (isa.air::ais-phi-v0 sh (aref (rsr-loop-phi-ccb rs) (+ off i)))))))
             (setf (rsr-loops rs) (+ d 1))
             (rsx-air-fp-range rs next end depth)
             (setf (rsr-loops rs) d)
             (isa.air::ais-br sh latch)
             (let ((after (isa.air::ais-begin-block sh)))
               (declare (type u32 after))
               (when (= (isa.air::ais-failed sh) 1)
                 (incf (rsr-failures rs))
                 (incf *rsx-air-fail-flow*)
                 (return-from rsx-air-fp-loop end))
               (isa.air::ais-set-block sh latch)
               (let* ((n (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-sub+ cnt one))
                      (j (isa.air::ais-binop sh isa.air::+aty-i32+ isa.air::+binop-add+ idx stepc))
                      (more (isa.air::ais-icmp sh isa.air::+aty-i1+ isa.air::+icmp-sgt+ n zero)))
                 (declare (type u32 n j more))
                 (isa.air::ais-phi-set-v1 sh cnt n)
                 (isa.air::ais-phi-set-v1 sh idx j)
                 (dotimes (i 128)
                   (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                     (isa.air::ais-phi-set-v1 sh (aref (rsr-loop-phi-r rs) (+ off i))
                                              (aref (rsr-r rs) i)))
                   (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                     (isa.air::ais-phi-set-v1 sh (aref (rsr-loop-phi-h rs) (+ off i))
                                              (aref (rsr-h rs) i)))
                   (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                     (isa.air::ais-phi-set-v1 sh (aref (rsr-loop-phi-ccb rs) (+ off i))
                                              (aref (rsr-ccb rs) i))))
                 (isa.air::ais-condbr sh more header after))
               (if (= (aref (rsr-loop-exit-any rs) d) 1)
                   (let ((x (aref (rsr-loop-exit-block rs) d)))
                     (declare (type u32 x))
                     (isa.air::ais-set-block sh x)
                     (isa.air::ais-br sh after)
                     (isa.air::ais-set-block sh after)
                     (dotimes (i 128)
                       (when (= (aref (rsr-loop-wrote-r rs) (+ off i)) 1)
                         (let ((old (aref (rsr-loop-exit-r rs) (+ off i)))
                               (body (aref (rsr-r rs) i)))
                           (when (/= old body)
                             (setf (aref (rsr-r rs) i)
                                   (isa.air::ais-phi sh isa.air::+aty-v4f32+ old x body latch)))))
                       (when (= (aref (rsr-loop-wrote-h rs) (+ off i)) 1)
                         (let ((old (aref (rsr-loop-exit-h rs) (+ off i)))
                               (body (aref (rsr-h rs) i)))
                           (when (/= old body)
                             (setf (aref (rsr-h rs) i)
                                   (isa.air::ais-phi sh isa.air::+aty-v4f32+ old x body latch)))))
                       (when (= (aref (rsr-loop-wrote-ccb rs) (+ off i)) 1)
                         (let ((old (aref (rsr-loop-exit-ccb rs) (+ off i)))
                               (body (aref (rsr-ccb rs) i)))
                           (when (/= old body)
                             (setf (aref (rsr-ccb rs) i)
                                   (isa.air::ais-phi sh isa.air::+aty-v4f32+ old x body latch)))))))
                   (isa.air::ais-set-block sh after)))
             end))))))
  (defun rsx-air-fp-range (rs from to depth)
    "translate the fragment slots FROM up to TO, lowering IFE branches and LOOP or
     REP bodies and merging their register states with phis. DEPTH is the current
     IFE nesting, 0 at the top"
    (declare (type rsx-air-shade rs) (type u32 from to depth))
    (let ((s from) (address (rsr-address rs)) (length (rsr-length rs)))
      (declare (type u32 s))
      (loop
        (when (or (>= s to) (>= s length)) (return s))
        (setf (rsr-pc rs) s)
        (let* ((insn (isa.rsx:fp-fetch address s))
               (c (isa.rsx:fp-has-constant insn))
               (next (+ s 1 c))
               (i (isa.rsx:fp-decode insn))
               (kind (if (>= i 0) (rsx-air-fp-kind-of i) 0)))
          (declare (type u32 next))
          (cond
            ((= kind *rsx-air-k-kil*)
             (let ((sh (rsr-sh rs)) (code (ldb (byte 3 82) insn)))
               (declare (type u8 code))
               (cond
                 ((= code 0) (setq s next))
                 ((= code 7)
                  (isa.air::ais-kill sh)
                  (return-from rsx-air-fp-range to))
                 (t
                  (when (> (+ (isa.air::ash-bb-n sh) 2) (isa.air::ais-max-bbs))
                    (incf (rsr-failures rs))
                    (incf *rsx-air-fail-flow*)
                    (return-from rsx-air-fp-range to))
                  (let* ((pred (rsx-air-fp-cond rs insn))
                         (cur (isa.air::ash-cur-bb sh))
                         (kill-bb (isa.air::ais-begin-block sh))
                         (cont-bb (isa.air::ais-begin-block sh)))
                    (declare (type u32 pred cur kill-bb cont-bb))
                    (isa.air::ais-set-block sh cur)
                    (isa.air::ais-condbr sh pred kill-bb cont-bb)
                    (isa.air::ais-set-block sh kill-bb)
                    (isa.air::ais-kill sh)
                    (isa.air::ais-br sh cont-bb)
                    (isa.air::ais-set-block sh cont-bb))
                  (setq s next)))))
            ((or (= kind *rsx-air-k-loop*) (= kind *rsx-air-k-rep*))
             (setq s (rsx-air-fp-loop rs insn next (ash (ldb (byte 32 0) insn) -2) depth)))
            ((= kind *rsx-air-k-brk*)
             (let* ((sh (rsr-sh rs))
                    (d (rsr-loops rs))
                    (code (ldb (byte 3 82) insn)))
               (declare (type u32 d) (type u8 code))
               (cond
                 ((= d 0) (setq s next))
                 ((/= depth (aref (rsr-loop-entry-depth rs) (- d 1)))
                  ;; a break inside an IFE arm needs the arm's own closed path first
                  (incf (rsr-failures rs))
                  (incf *rsx-air-fail-flow*)
                  (setq s next))
                 ((or (= code 0) (= code 7))
                  (when (= code 7)
                    (incf (rsr-failures rs))
                    (incf *rsx-air-fail-flow*))
                  (setq s next))
                 (t
                  (when (> (+ (isa.air::ash-bb-n sh) 2) (isa.air::ais-max-bbs))
                    (incf (rsr-failures rs))
                    (incf *rsx-air-fail-flow*)
                    (return-from rsx-air-fp-range to))
                  (let* ((cur (isa.air::ash-cur-bb sh))
                         (pred (rsx-air-fp-cond rs insn))
                         (x (rsx-air-fp-exit-add rs (- d 1) cur)))
                    (when (= x 0)
                      (return-from rsx-air-fp-range to))
                    (let ((cont (isa.air::ais-begin-block sh)))
                      (declare (type u32 cont))
                      (isa.air::ais-set-block sh cur)
                      (isa.air::ais-condbr sh pred x cont)
                      (isa.air::ais-set-block sh cont)
                      (setq s next)))))))
            ((= kind *rsx-air-k-ife*)
              (let* ((end (max next (ash (ldb (byte 32 0) insn) -2)))
                     (else (min end (ash (ldb (byte 31 32) insn) -2)))
                     (code (ldb (byte 3 82) insn)))
                (declare (type u32 end else) (type u8 code))
                (cond
                  ((<= end next) (setq s next))
                  ((or (< else next) (>= depth 8))
                   (incf (rsr-failures rs))
                   (incf *rsx-air-fail-flow*)
                   (return-from rsx-air-fp-range end))
                  ((= code 7)
                   (rsx-air-fp-range rs next else (+ depth 1))
                   (setq s end))
                  ((= code 0)
                   (rsx-air-fp-range rs else end (+ depth 1))
                   (setq s end))
                  (t
                   (let* ((sh (rsr-sh rs))
                          (pred (rsx-air-fp-cond rs insn))
                          (slot (+ depth (rsr-loops rs)))
                          (pre (isa.air::ash-cur-bb sh))
                          (then-bb 0) (else-bb 0) (join-bb 0))
                     (declare (type u32 pred slot pre then-bb else-bb join-bb))
                     ;; the builder refuses a block past its table, so count the three this
                     ;; branch needs before any of them is allocated
                     (when (> (+ (isa.air::ash-bb-n sh) 3) (isa.air::ais-max-bbs))
                       (incf (rsr-failures rs))
                       (incf *rsx-air-fail-flow*)
                       (return-from rsx-air-fp-range end))
                     (rsx-air-fp-if-save rs slot)
                     (setq then-bb (isa.air::ais-begin-block sh)
                           else-bb (isa.air::ais-begin-block sh)
                           join-bb (isa.air::ais-begin-block sh))
                     (isa.air::ais-set-block sh pre)
                     (isa.air::ais-condbr sh pred then-bb else-bb)
                     (isa.air::ais-set-block sh then-bb)
                     (rsx-air-fp-range rs next else (+ depth 1))
                     (let ((then-end (isa.air::ash-cur-bb sh)))
                       (declare (type u32 then-end))
                       (isa.air::ais-br sh join-bb)
                       (rsx-air-fp-if-save-then rs slot)
                       (rsx-air-fp-if-restore rs slot)
                       (isa.air::ais-set-block sh else-bb)
                       (rsx-air-fp-range rs else end (+ depth 1))
                       (let ((else-end (isa.air::ash-cur-bb sh)))
                         (declare (type u32 else-end))
                         (isa.air::ais-br sh join-bb)
                         (isa.air::ais-set-block sh join-bb)
                         (let ((off (* slot 128)))
                           (declare (type u32 off))
                           (dotimes (k 128)
                             (let ((tv (aref (rsr-then-r rs) (+ off k)))
                                   (ev (aref (rsr-r rs) k)))
                               (when (/= tv ev)
                                 (setf (aref (rsr-r rs) k)
                                       (isa.air::ais-phi sh isa.air::+aty-v4f32+
                                                         tv then-end ev else-end))))
                             (let ((tv (aref (rsr-then-h rs) (+ off k)))
                                   (ev (aref (rsr-h rs) k)))
                               (when (/= tv ev)
                                 (setf (aref (rsr-h rs) k)
                                       (isa.air::ais-phi sh isa.air::+aty-v4f32+
                                                         tv then-end ev else-end))))
                             (let ((tv (aref (rsr-then-ccb rs) (+ off k)))
                                   (ev (aref (rsr-ccb rs) k)))
                               (when (/= tv ev)
                                 (setf (aref (rsr-ccb rs) k)
                                       (isa.air::ais-phi sh isa.air::+aty-v4f32+
                                                         tv then-end ev else-end)))))))))
                   (setq s end)))))
            (t
              (progn
                (rsx-air-fp-insn rs insn)
                ;; an end bit inside an arm ends the program on the hardware, while this walker
                ;; would join and continue after the branch, so refuse it until returns exist
                (when (and (= (ldb (byte 1 96) insn) 1)
                           (or (> depth 0) (> (rsr-loops rs) 0) (< next to)))
                  (incf (rsr-failures rs))
                  (incf *rsx-air-fail-flow*))
                (setq s next))))
        nil))))

  (defun rsx-air-fp-epilogue (rs)
    "the fragment program's colour and depth outputs"
    (declare (type rsx-air-shade rs))
    (let* ((sh (rsr-sh rs)) (key (rsr-key rs)))
      (unless (logtest (rsk-shader-control key) #x40)
        (incf (rsr-failures rs))
        (incf *rsx-air-fail-flow*)
        (return-from rsx-air-fp-epilogue nil))
      (let ((n (min 4 (max 1 (rsk-targets key)))))
        (dotimes (i n)
          (isa.air::ais-out sh i (aref (rsr-r rs) (case i (0 0) (1 2) (2 3) (otherwise 4))))))
      (when (logtest (rsk-shader-control key) #x0E)
        (isa.air::ais-out sh 4 (isa.air::ais-extractelt sh isa.air::+aty-f32+
                                                         (aref (rsr-r rs) 1)
                                                         (isa.air::ais-const-i32 sh 2))))
      nil))

  (defun rsx-air-fp-translate (rs address)
    "the fragment program at ADDRESS, under the key, as an AIR module -> its byte count"
    (declare (type rsx-air-shade rs) (type u32 address))
    (let* ((sh (rsr-sh rs)) (iface (isa.air::ash-iface sh)) (key (rsr-key rs))
           (interp (if (= (rsk-flat key) 1) (gfx-code shade-interp flat) (gfx-code shade-interp smooth))))
      (setf (rsr-failures rs) 0 (rsr-address rs) address)
      (setq *rsx-air-fail-src* 0 *rsx-air-fail-write* 0 *rsx-air-fail-plan* 0 *rsx-air-fail-flow* 0)
      (shade-iface-reset iface (gfx-code shade-stage fragment))
      (shade-iface-input iface 0 (gfx-code shade-slot frag-coord) 0 0)
      (shade-iface-input iface 1 (gfx-code shade-slot varying) 1 interp)
      (shade-iface-input iface 2 (gfx-code shade-slot varying) 2 interp)
      (shade-iface-input iface 3 (gfx-code shade-slot varying) 5 0)
      (dotimes (i 8) (shade-iface-input iface (+ 4 i) (gfx-code shade-slot varying) (+ 7 i) 0))
      (shade-iface-input iface 12 (gfx-code shade-slot varying) 15 0)
      (shade-iface-input iface 13 (gfx-code shade-slot varying) 6 0)
      (shade-iface-input iface 15 (gfx-code shade-slot varying) 3 interp)
      (shade-iface-input iface 16 (gfx-code shade-slot varying) 4 interp)
      (dotimes (i 4) (shade-iface-output iface i (gfx-code shade-slot color) i))
      (shade-iface-output iface 4 (gfx-code shade-slot depth) 0)
      (rsx-air-fp-scan rs address)
      (setf (sif-in-used iface) (logior (rsr-in-used rs) 1))
      (let ((n (min 4 (max 1 (rsk-targets key)))))
        (setf (sif-out-used iface) (if (logtest (rsk-shader-control key) #x0E)
                                       (logior (1- (ash 1 n)) #x10)
                                       (1- (ash 1 n)))))
      (setf (aref (sif-bank-size iface) 1) (+ +rsx-fp-params+ (rsr-const-count rs)))
      (isa.air::ais-begin-fragment sh iface)
      (rsx-air-vp-init rs)
      (rsx-air-fp-range rs 0 (rsr-length rs) 0)
      (rsx-air-fp-epilogue rs)
      (setf (rsr-count rs) (isa.air::ais-finish sh))
      (rsr-count rs)))

  (defun rsx-air-vp-window (rs pos)
    "POS through the viewport transform (A = c[513], B = c[514]): pos * A + w * B,
   the harness reads it as it is"
    (declare (type rsx-air-shade rs) (type u32 pos))
    (if (= (rsr-harness rs) 1)
        pos
        (let* ((sh (rsr-sh rs))
               (bank (aref (isa.air::ash-bank-handle sh) 0))
               (a (isa.air::ais-buffer-load sh bank isa.air::+aty-v4f32+ isa.air::+aty-ptr-v4f32-const+
                                            (isa.air::ais-const-i32 sh (+ +rsx-vp-params+ 1)) 0))
               (b (isa.air::ais-buffer-load sh bank isa.air::+aty-v4f32+ isa.air::+aty-ptr-v4f32-const+
                                            (isa.air::ais-const-i32 sh (+ +rsx-vp-params+ 2)) 0))
               (w (isa.air::ais-swizzle sh pos #b11111111)))
          (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-add+
                            (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-mul+ pos a)
                            (isa.air::ais-fop sh isa.air::+aty-v4f32+ isa.air::+binop-mul+ w b)))))

  (defun rsx-air-vp-epilogue (rs)
    "o[] to the stage outputs: position and the fifteen varyings"
    (let* ((sh (rsr-sh rs)) (mask (rsk-output-mask (rsr-key rs)))
           (default (isa.air::ais-const-v4f32 sh 0 0 0 #x3F800000)))
      (isa.air::ais-out sh 0 (rsx-air-vp-window rs (aref (rsr-o rs) 0)))
      (dotimes (k 15)
        (let* ((o (+ k 1)) (bit (case o (1 0) (2 1) (3 2) (4 3) (5 4) (6 13) (15 12) (otherwise (+ o 7)))))
          (isa.air::ais-out sh o (if (logbitp bit mask) (aref (rsr-o rs) o) default))))
      nil))

  (defun rsx-air-vp-translate (rs program start)
    "the vertex program of PROGRAM from slot START, under the key, as an AIR module -> its byte count"
    (declare (type rsx-air-shade rs) (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
    (let* ((sh (rsr-sh rs)) (iface (isa.air::ash-iface sh)))
      (setf (rsr-failures rs) 0)
      ;; the interface is set up before the scan: the scan marks the sampler units in it
      (shade-iface-reset iface (gfx-code shade-stage vertex))
      (dotimes (i 16) (shade-iface-input iface i (gfx-code shade-slot attribute) i 0))
      (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
      (dotimes (k 15) (shade-iface-output iface (+ k 1) (gfx-code shade-slot varying) (+ k 1)))
      (rsx-air-vp-scan rs program start)
      (setf (sif-in-used iface) (rsr-in-used rs) (sif-out-used iface) #xFFFF)
      (setf (aref (sif-bank-size iface) 0) (+ +rsx-vp-params+ 4))
      (isa.air::ais-begin-vertex sh iface)
      (rsx-air-vp-init rs)
      (if (= (rsr-flow rs) 0)
          (let ((s (min start 543)))
            (loop
              (let ((insn (isa.rsx:vp-word program s)))
                (rsx-air-vp-insn rs insn)
                (when (or (= (ldb (byte 1 0) insn) 1) (>= (+ s 1) 544)) (return)))
              (setq s (+ s 1))))
          (rsx-air-vp-dispatcher rs program start))
      (rsx-air-vp-epilogue rs)
      (setf (rsr-count rs) (isa.air::ais-finish sh))
      (rsr-count rs))))
