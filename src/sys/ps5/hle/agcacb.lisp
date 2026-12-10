;;;; agcacb.lisp - libSceAgc's asynchronous compute buffer (ACB): the packets its Acb functions write.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A compute queue's command buffer has the DCB's structure (agc.lisp's
;;;; AGC-ALLOC) and mostly its packets (agcdcb.lisp); what differs is as
;;;; KytyPS5's src/libs/agc.cpp writes it [KYTYPS5]: the driver's tags with
;;;; R 0, not 1; DISPATCH_INDIRECT with the arguments' address in the
;;;; packet; a jump that always chains; COPY_DATA's selectors not shifted.
;;;; sceAgcAcbWaitUntilSafeForRendering, which KytyPS5 has not, is AnyPS5's
;;;; libSceAgc/Acb/src/Control.cpp and tests/Commands.cpp [ANYPS5]. Each
;;;; function returns the packet's address, or 0 when the buffer has no
;;;; room. A submission of an ACB runs at once (agcdcb.lisp,
;;;; sceAgcDriverSubmitAcb).

(in-package :sys.ps5)

;; (buffer, string, colour), (buffer): the DCB's markers
(defhle "libSceAgc" "sceAgcAcbPushMarker" :ret :addr :args ((buf :addr) (str :addr) (color :u32)) (agc-push-marker buf str))
(defhle "libSceAgc" "sceAgcAcbPopMarker" :ret :addr :args ((buf :addr)) (agc-pop-marker buf))

;; (buffer, event type, address): EVENT_WRITE (#x46), 2 dwords whatever the type; event index 4 for
;; type 7 only
(defhle "libSceAgc" "sceAgcAcbEventWrite" :ret :addr :args ((buf :addr) (type :u8) (addr :addr))
  (let ((p (agc-alloc buf 2)) (t8 (logand type #xFF)))
    (unless (= p 0)
      (agc-w p 0 (agc-pm4 2 #x46)) (agc-w p 1 (logior (logand t8 #x3F) (if (= t8 7) #x400 0))))
    p))

;; (buffer, gcr_cntl, base, size in bytes, poll cycles): the DCB's ACQUIRE_MEM, engine 0, cb_db_op 0
(defhle "libSceAgc" "sceAgcAcbAcquireMem" :ret :addr :args ((buf :addr) (gcr :u32) (base :addr) (size :u64) (poll :u32))
  (agc-acquire-mem buf 0 0 (logand gcr #xFFFFFFFF) base size poll))

;; (buffer, op): the reset tag in SQ_THREAD_TRACE_USERDATA_2 (R 0), #xCE000000 with the op (bits 1, 6,
;; 7, 8 known), then for bit 6 or 8 ACQUIRE_MEM: gcr_cntl #xC3A1 for bit 8 (every cache invalidated,
;; GL2 written back), else #xC1 (the instruction and scalar caches) -> the tag, or 0 when the
;; ACQUIRE_MEM had no room
(defhle "libSceAgc" "sceAgcAcbResetQueue" :ret :addr :args ((buf :addr) (op :u32) (value :u32))
  (let ((p (agc-alloc buf 3)) (o (logand op #xFFFFFFFF)))
    (if (= p 0)
        0
        (progn
          (agc-w p 0 (agc-pm4 3 #x79)) (agc-w p 1 +userdata-2+) (agc-w p 2 (logior +tag-reset-queue+ o))
          (if (and (logtest o #x140) (= (agc-acquire-mem buf 0 0 (if (logbitp 8 o) #xC3A1 #xC1) 0 0 0) 0))
              0
              p)))))

;; (buffer, cache policy, target, dwords): INDIRECT_BUFFER (#x3F), CHAIN (bit 20) always set
(defhle "libSceAgc" "sceAgcAcbJump" :ret :addr :args ((buf :addr) (policy :u8) (target :addr) (size :u32))
  (let ((p (agc-alloc buf 4)))
    (unless (= p 0)
      (agc-w p 0 (agc-pm4 4 #x3F)) (agc-w p 1 (logand target #xFFFFFFFC)) (agc-w p 2 (ash target -32))
      (agc-w p 3 (logior #x0F900000 (ash (logand policy 3) 28) (logand size #xFFFFF))))
    p))

;; (buffer, dst, cache policy, address or offset, data, dwords | increment, write confirm): WRITE_DATA
;; (#x37): DST_SEL 11:8 the dst's 4 bits, increment at 16, confirm at 20 (none to a register, dst 0),
;; the policy at 26:25; the address as given. No data, 0 dwords or more than #x3FFD: nothing
(defhle "libSceAgc" "sceAgcAcbWriteData" :ret :addr :args ((buf :addr) (dst :u8) (policy :u8) (addr :u64) (data :addr) (n :u32) (increment :u8) (write-confirm :u8))
  (let ((d (logand dst #xFF)) (k (logand n #xFFFFFFFF)))
    (if (or (= buf 0) (= data 0) (= k 0) (> k #x3FFD))
        0
        (let ((p (agc-alloc buf (+ k 4))))
          (unless (= p 0)
            (agc-w p 0 (agc-pm4 (+ k 4) #x37))
            (agc-w p 1 (logior (ash (logand d #xF) 8) (ash (logand (stack-arg 0) 1) 16)
                               (ash (if (= d 0) 0 (logand (stack-arg 1) 1)) 20) (ash (logand policy 3) 25)))
            (agc-w p 2 addr) (agc-w p 3 (ash addr -32))
            (dotimes (i k) (mem-write 32 (+ p 16 (* 4 i)) (mem-read 32 (+ data (* 4 i)) :le) :le)))
          p))))

;; (buffer, size, compare function, cache policy, address, reference | mask, poll cycles): the DCB's
;; wait (agcdcb.lisp) with op 0, its tags' R 0
(defhle "libSceAgc" "sceAgcAcbWaitRegMem" :ret :addr :args ((buf :addr) (size :u8) (f :u8) (policy :u8) (addr :addr) (ref :u64) (mask :u64) (poll-cycles :u32))
  (agc-wait-reg-mem buf (logand size #xFF) (logand f #xFF) 0 (logand policy #xFF) addr ref (stack-arg 0)
                    (stack-arg 1) 0))

;; (buffer, arguments' address, modifier): DISPATCH_INDIRECT (#x16) of a compute queue, 4 dwords: the
;; address, the initiator
(defhle "libSceAgc" "sceAgcAcbDispatchIndirect" :ret :addr :args ((buf :addr) (args :addr) (modifier :u32))
  (let ((p (agc-alloc buf 4)))
    (unless (= p 0)
      (agc-w p 0 (agc-pm4 4 #x16)) (agc-w p 1 args) (agc-w p 2 (ash args -32))
      (agc-w p 3 (logior (logand modifier #xA038) #x41)))
    p))

;; (buffer, dst, dst cache policy, dst address, src, src cache policy | src address or immediate, item
;; size, write confirm): COPY_DATA (agcdcb.lisp), the selectors as given
(defhle "libSceAgc" "sceAgcAcbCopyData" :ret :addr :args ((buf :addr) (dst :u8) (dpol :u8) (daddr :u64) (src :u8) (spol :u8) (src-address-or-immediate :u64) (item-size :u8) (write-confirm :u8))
  (agc-copy-data buf (agc-copy-ctl src dst spol dpol (stack-arg 1) (stack-arg 2)) (stack-arg 0) daddr))

;; (buffer, dst, dst cache policy, dst address, src, src cache policy | src address or immediate, bytes,
;; wait for previous, write confirm): DMA_DATA (agcdcb.lisp), engine 0, no block; the register sources
;; #x14, #x24, #x25 at the micro engine's addresses
(defhle "libSceAgc" "sceAgcAcbDmaData" :ret :addr :args ((buf :addr) (dst :u8) (dpol :u8) (daddr :u64) (src :u8) (spol :u8) (src-address :u64) (num-bytes :u32) (wait-for-previous :u8) (write-confirm :u8))
  (let* ((s (logand src #xFF))
         (saddr (case s (#x14 #x30174) (#x24 #x3017C) (#x25 #x30184) (otherwise (stack-arg 0)))))
    (agc-dma-data buf 0 (logand dst #xFF) dpol daddr s spol saddr (stack-arg 1) (stack-arg 2) (stack-arg 3) 0)))

;; (buffer, video out handle, buffer index): the driver's wait for a flip (a NOP with R 6, 4 dwords:
;; the handle, the index, 0), which the command processor skips as a NOP (it runs a submission whole,
;; at once: the flip before it is done). AnyPS5 refuses a handle of no open video output: not checked
(defconstant +agc-r-render-wait+ 6)
(defhle "libSceAgc" "sceAgcAcbWaitUntilSafeForRendering" :ret :addr :args ((buf :addr) (handle :u32) (index :u32))
  (let ((p (agc-alloc buf 4)))
    (unless (= p 0)
      (agc-w p 0 (agc-pm4 4 #x10 +agc-r-render-wait+)) (agc-w p 1 handle) (agc-w p 2 index) (agc-w p 3 0))
    p))
