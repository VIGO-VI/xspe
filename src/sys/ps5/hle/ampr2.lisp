;;;; ampr2.lisp - libSceAmpr's AMM command buffers (memory maps a submission makes), its
;;;; OnCompletion commands and the C library functions it exports.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Facts (names, arguments, checks, errors, record sizes, the usage statistics' values) are
;;;; [KYTYPS5] src/libs/libAmpr.cpp and src/kernel/memory.{h,cpp}, and [ANYPS5]
;;;; core/libs/prx/libSceAmpr/Export.cpp, core/libs/prx/libkernel/Apr/include/AprCommandBuffer.hpp
;;;; and core/libs/prx/libc/include/SonyCrt.hpp; no code of theirs is taken.
;;;;
;;;; AMM ("address memory manager") buffers are the command buffer objects of ampr.lisp (the same
;;;; header: write offset at 4, count at 8, size at #xC, address at #x10). A command is a record in
;;;; the guest buffer: a header (opcode u32, bytes u32), then its fields, the sizes [ANYPS5]'s
;;;; structures have (map #x28, unmap #x18, remap #x28, protect #x28; [KYTYPS5] gives a map #x20 and a
;;;; direct map #x30: the sources differ, *unverified*). The opcodes are ours. A submission
;;;; (sceAmprAmmSubmitCommandBuffer, the buffer's address and its bytes) walks the records and runs
;;;; them at once, so a wait for its completion returns at once.
;;;;
;;;; The console's AMM range is 512 GiB at #x80000000000 ([KYTYPS5] memory.h); the guest memory here
;;;; is 4 GiB, so the range is a window of +AMM-WINDOW+ bytes the kernel's allocator gives
;;;; (sceAmprAmmGetVirtualAddressRanges reports it; the multimap range is empty). A map in it is a
;;;; range of the kernel's table (sceKernelVirtualQuery sees it), the memory always there; an unmap
;;;; forgets the range, the bytes stay; a remap copies the bytes; a multimap is a range of its own,
;;;; not an alias (two addresses of one memory are not modelled); a protection change sets the
;;;; ranges' protection. A command outside the window is logged and skipped.

(in-package :sys.orbis)

(defconstant +amm-window+ #x10000000)                  ; 256 MiB
(defparameter *amm-base* 0)
(defparameter *amm-submit* 0)
(defparameter *amp-handler* 0)                          ; set_constraint_handler_s's handler
(defparameter *amp-lconv* 0)                            ; localeconv's object

(defun amm-base ()
  "the window's address, taken at the first use (0 when the allocator has no room)"
  (when (= *amm-base* 0)
    (setq *amm-base* (kmem-alloc +amm-window+ #x200000))
    (say 2 "amm: window at " (hex *amm-base* 8)))
  *amm-base*)

(defun amm-range-ok (va size)
  "16 KiB pages, not empty, not wrapping"
  (declare (type u64 va size))
  (and (/= va 0) (/= size 0) (= (logand (logior va size) #x3FFF) 0) (> (wrap 64 (+ va size)) va)))
(defun amm-prot-ok (prot)
  (declare (type u64 prot))
  (= (logand prot #xFFFFFC0C) 0))

;;; ---- recording ---------------------------------------------------------------------------------

(defun amm-put (cb op size a b c)
  "a record of SIZE bytes, opcode OP, the u64s A B C after its header -> its address, or the error
   (EINVAL no object, EPERM no buffer, EBUSY full) with bit 63 set"
  (declare (type u64 cb op size a b c))
  (cond ((= cb 0) (logior (ash 1 63) #x80020016))
        ((= (mem-read 64 (+ cb #x10) :le) 0) (logior (ash 1 63) #x80020001))
        (t (let ((at (apr-record cb size)))
             (if (>= at #x80000000)
                 (logior (ash 1 63) at)
                 (let ((p (+ (mem-read 64 (+ cb #x10) :le) at)))
                   (mem-write 32 p op :le) (mem-write 32 (+ p 4) size :le)
                   (mem-write 64 (+ p 8) a :le) (mem-write 64 (+ p 16) b :le)
                   (when (> size #x18) (mem-write 64 (+ p 24) c :le))
                   p))))))
(defun amm-ret (p)
  (declare (type u64 p))
  (if (logbitp 63 p) (logand p #xFFFFFFFF) 0))

(defconstant +amm-map+ 1)
(defconstant +amm-map-direct+ 2)
(defconstant +amm-unmap+ 3)
(defconstant +amm-remap+ 4)
(defconstant +amm-multimap+ 5)
(defconstant +amm-protect+ 6)
(defconstant +amm-mtype+ 7)
(defconstant +amm-map-prt+ 8)
(defconstant +amm-unmap-prt+ 9)
(defconstant +amm-pa-prt+ 10)
(defconstant +amm-remap-prt+ 11)

(defun amm-map (cb op va off size type prot)
  "a map record: address, direct-memory offset, size, type s32, protection s32"
  (declare (type u64 cb op va off size type prot))
  (cond ((= cb 0) #x80020016)
        ((= (mem-read 64 (+ cb #x10) :le) 0) #x80020001)
        ((or (not (amm-range-ok va size)) (/= (logand off #x3FFF) 0) (not (amm-prot-ok (wrap 32 prot)))) #x80020016)
        (t (let ((p (amm-put cb op #x28 va off size)))
             (unless (logbitp 63 p)
               (mem-write 32 (+ p 32) type :le) (mem-write 32 (+ p 36) prot :le))
             (amm-ret p)))))
(defun amm-unmap (cb op va size)
  (declare (type u64 cb op va size))
  (cond ((= cb 0) #x80020016)
        ((= (mem-read 64 (+ cb #x10) :le) 0) #x80020001)
        ((not (amm-range-ok va size)) #x80020016)
        (t (amm-ret (amm-put cb op #x18 va size 0)))))
(defun amm-remap (cb op va src size prot)
  "a remap record: address, source, size, protection s32"
  (declare (type u64 cb op va src size prot))
  (cond ((= cb 0) #x80020016)
        ((= (mem-read 64 (+ cb #x10) :le) 0) #x80020001)
        ((or (not (amm-range-ok va size)) (not (amm-range-ok src size)) (not (amm-prot-ok (wrap 32 prot)))) #x80020016)
        (t (let ((p (amm-put cb op #x28 va src size)))
             (unless (logbitp 63 p) (mem-write 32 (+ p 32) prot :le))
             (amm-ret p)))))
(defun amm-protect (cb op va size type prot mask)
  "a protection record: address, size, type s32, protection s32, mask s32"
  (declare (type u64 cb op va size type prot mask))
  (cond ((= cb 0) #x80020016)
        ((= (mem-read 64 (+ cb #x10) :le) 0) #x80020001)
        ((or (not (amm-range-ok va size)) (not (amm-prot-ok (wrap 32 prot))) (not (amm-prot-ok (wrap 32 mask)))) #x80020016)
        (t (let ((p (amm-put cb op #x28 va size 0)))
             (unless (logbitp 63 p)
               (mem-write 32 (+ p 24) type :le) (mem-write 32 (+ p 28) prot :le) (mem-write 32 (+ p 32) mask :le))
             (amm-ret p)))))

(defhle "libSceAmpr" "sceAmprAmmCommandBufferConstructor" :ret :i32 :args ((cb :addr))
  (if (= cb 0)
      #x80020016
      (progn (dotimes (i 3) (mem-write 64 (+ cb (* 8 i)) 0 :le)) (apr-forget cb) 0)))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferDestructor" :ret :i32 :args ((cb :addr)) (when (/= cb 0) (apr-forget cb)) 0)
;; (cb va size type prot [gpu-mask-id])
(defhle "libSceAmpr" "sceAmprAmmCommandBufferMap" :ret :i32 :args ((cb :addr) (va :u64) (size :u64) (type :i32) (prot :i32)) (amm-map cb +amm-map+ va 0 size type prot))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferMapWithGpuMaskId" :ret :i32 :args ((cb :addr) (va :u64) (size :u64) (type :i32) (prot :i32) (gpu-mask-id :u8))
  (amm-map cb +amm-map+ va 0 size type prot))
;; (cb va direct-offset size type prot [gpu-mask-id])
(defhle "libSceAmpr" "sceAmprAmmCommandBufferMapDirect" :ret :i32 :args ((cb :addr) (va :u64) (off :u64) (size :u64) (type :i32) (prot :i32))
  (amm-map cb +amm-map-direct+ va off size type prot))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferMapDirectWithGpuMaskId" :ret :i32 :args ((cb :addr) (va :u64) (off :u64) (size :u64) (type :i32) (prot :i32) (gpu-mask-id :u8))
  (amm-map cb +amm-map-direct+ va off size type prot))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferUnmap" :ret :i32 :args ((cb :addr) (va :u64) (size :u64)) (amm-unmap cb +amm-unmap+ va size))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferUnmapToPrt" :ret :i32 :args ((cb :addr) (va :u64) (size :u64)) (amm-unmap cb +amm-unmap-prt+ va size))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferMapAsPrt" :ret :i32 :args ((cb :addr) (va :u64) (size :u64)) (amm-unmap cb +amm-map-prt+ va size))
;; (cb va size type prot): the type 11 to 20 ([KYTYPS5]), the protection's other bits than #x3F3 zero
(defhle "libSceAmpr" "sceAmprAmmCommandBufferAllocatePaForPrt" :ret :i32 :args ((cb :addr) (va :u64) (size :u64) (type :i32) (prot :i32))
  (if (or (< (wrap 32 type) 11) (> (wrap 32 type) 20) (/= (logand prot (lognot #x3F3) #xFFFFFFFF) 0))
      #x80020016
      (amm-protect cb +amm-pa-prt+ va size type prot 0)))
;; (cb va source size prot [gpu-mask-id])
(defhle "libSceAmpr" "sceAmprAmmCommandBufferRemap" :ret :i32 :args ((cb :addr) (va :u64) (src :u64) (size :u64) (prot :i32)) (amm-remap cb +amm-remap+ va src size prot))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferRemapWithGpuMaskId" :ret :i32 :args ((cb :addr) (va :u64) (src :u64) (size :u64) (prot :i32) (gpu-mask-id :u8))
  (amm-remap cb +amm-remap+ va src size prot))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferRemapIntoPrt" :ret :i32 :args ((cb :addr) (va :u64) (src :u64) (size :u64) (prot :i32) (opcode :u32))
  (amm-remap cb +amm-remap-prt+ va src size prot))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferMultiMap" :ret :i32 :args ((cb :addr) (va :u64) (alias :u64) (size :u64) (prot :i32))
  (amm-remap cb +amm-multimap+ va alias size prot))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferMultiMapWithGpuMaskId" :ret :i32 :args ((cb :addr) (va :u64) (alias :u64) (size :u64) (prot :i32) (gpu-mask-id :u8))
  (amm-remap cb +amm-multimap+ va alias size prot))
;; (cb va size prot mask [gpu-mask-id]); (cb va size type prot mask [gpu-mask-id])
(defhle "libSceAmpr" "sceAmprAmmCommandBufferModifyProtect" :ret :i32 :args ((cb :addr) (va :u64) (size :u64) (prot :i32) (mask :i32))
  (amm-protect cb +amm-protect+ va size 0 prot mask))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferModifyProtectWithGpuMaskId" :ret :i32 :args ((cb :addr) (va :u64) (size :u64) (prot :i32) (mask :i32) (gpu-mask-id :u8))
  (amm-protect cb +amm-protect+ va size 0 prot mask))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferModifyMtypeProtect" :ret :i32 :args ((cb :addr) (va :u64) (size :u64) (type :i32) (prot :i32) (mask :i32))
  (amm-protect cb +amm-mtype+ va size type prot mask))
(defhle "libSceAmpr" "sceAmprAmmCommandBufferModifyMtypeProtectWithGpuMaskId" :ret :i32 :args ((cb :addr) (va :u64) (size :u64) (type :i32) (prot :i32) (mask :i32) (gpu-mask-id :u8))
  (amm-protect cb +amm-mtype+ va size type prot mask))

;;; the measures: the record's size, or EINVAL for arguments a record would refuse
(defun amm-msize (ok size) (declare (type u64 size)) (if ok size #x80020016))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeMap" :ret :i64 :args ((va :u64) (size :u64) (type :i32) (prot :i32))
  (amm-msize (and (amm-range-ok va size) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeMapWithGpuMaskId" :ret :i64 :args ((va :u64) (size :u64) (type :i32) (prot :i32) (gpu-mask-id :u8))
  (amm-msize (and (amm-range-ok va size) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeMapDirect" :ret :i64 :args ((va :u64) (off :u64) (size :u64) (type :i32) (prot :i32))
  (amm-msize (and (amm-range-ok va size) (= (logand off #x3FFF) 0) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeMapDirectWithGpuMaskId" :ret :i64 :args ((va :u64) (off :u64) (size :u64) (type :i32) (prot :i32) (gpu-mask-id :u8))
  (amm-msize (and (amm-range-ok va size) (= (logand off #x3FFF) 0) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeUnmap" :ret :i64 :args ((va :u64) (size :u64)) (amm-msize (amm-range-ok va size) #x18))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeMapAsPrt" :ret :i64 :args ((va :u64) (size :u64)) (amm-msize (amm-range-ok va size) #x18))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeAllocatePaForPrt" :ret :i64 :args ((va :u64) (size :u64) (type :i32) (prot :i32))
  (amm-msize (and (amm-range-ok va size) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeRemap" :ret :i64 :args ((va :u64) (src :u64) (size :u64) (prot :i32))
  (amm-msize (and (amm-range-ok va size) (amm-range-ok src size) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeRemapWithGpuMaskId" :ret :i64 :args ((va :u64) (src :u64) (size :u64) (prot :i32) (gpu-mask-id :u8))
  (amm-msize (and (amm-range-ok va size) (amm-range-ok src size) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeMultiMap" :ret :i64 :args ((va :u64) (src :u64) (size :u64) (prot :i32))
  (amm-msize (and (amm-range-ok va size) (amm-range-ok src size) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeMultiMapWithGpuMaskId" :ret :i64 :args ((va :u64) (src :u64) (size :u64) (prot :i32) (gpu-mask-id :u8))
  (amm-msize (and (amm-range-ok va size) (amm-range-ok src size) (amm-prot-ok (wrap 32 prot))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeModifyProtect" :ret :i64 :args ((va :u64) (size :u64) (prot :i32) (mask :i32))
  (amm-msize (and (amm-range-ok va size) (amm-prot-ok (wrap 32 prot)) (amm-prot-ok (wrap 32 mask))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeModifyProtectWithGpuMaskId" :ret :i64 :args ((va :u64) (size :u64) (prot :i32) (mask :i32) (gpu-mask-id :u8))
  (amm-msize (and (amm-range-ok va size) (amm-prot-ok (wrap 32 prot)) (amm-prot-ok (wrap 32 mask))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeModifyMtypeProtect" :ret :i64 :args ((va :u64) (size :u64) (type :i32) (prot :i32) (mask :i32))
  (amm-msize (and (amm-range-ok va size) (amm-prot-ok (wrap 32 prot)) (amm-prot-ok (wrap 32 mask))) #x28))
(defhle "libSceAmpr" "sceAmprAmmMeasureAmmCommandSizeModifyMtypeProtectWithGpuMaskId" :ret :i64 :args ((va :u64) (size :u64) (type :i32) (prot :i32) (mask :i32) (gpu-mask-id :u8))
  (amm-msize (and (amm-range-ok va size) (amm-prot-ok (wrap 32 prot)) (amm-prot-ok (wrap 32 mask))) #x28))

;;; ---- running -------------------------------------------------------------------------------------

(defun amm-in (va size)
  "the range in the window"
  (declare (type u64 va size))
  (let ((b (amm-base)))
    (and (/= b 0) (>= va b) (<= (+ va size) (+ b +amm-window+)))))
(defun amm-forget (va size)
  "the kernel's ranges starting in VA..VA+SIZE forgotten"
  (declare (type u64 va size))
  (let ((i 0))
    (declare (type u32 i))
    (loop while (< i *vr-count*) do
      (if (and (>= (aref *vr-start* i) va) (< (aref *vr-start* i) (+ va size)))
          (let ((n (- *vr-count* 1)))
            (setf (aref *vr-start* i) (aref *vr-start* n) (aref *vr-end* i) (aref *vr-end* n)
                  (aref *vr-offset* i) (aref *vr-offset* n) (aref *vr-name* i) (aref *vr-name* n)
                  (aref *vr-prot* i) (aref *vr-prot* n) (aref *vr-kind* i) (aref *vr-kind* n))
            (setq *vr-count* n))
          (setq i (+ i 1)))))
  nil)
(defun amm-protect-ranges (va size prot)
  (declare (type u64 va size prot))
  (dotimes (i *vr-count*)
    (when (and (>= (aref *vr-start* i) va) (< (aref *vr-start* i) (+ va size)))
      (setf (aref *vr-prot* i) (wrap 32 prot))))
  nil)
(defun amm-copy (dst src size)
  (declare (type u64 dst src size))
  (dotimes (k (ash size -3)) (mem-write 64 (+ dst (* 8 k)) (mem-read 64 (+ src (* 8 k)) :le) :le))
  nil)

(defun amm-exec (p)
  "the record at P run"
  (declare (type u64 p))
  (let ((op (mem-read 32 p :le)) (a (mem-read 64 (+ p 8) :le)) (b (mem-read 64 (+ p 16) :le))
        (c (mem-read 64 (+ p 24) :le)))
    (declare (type u64 op a b c))
    (cond ((or (= op +amm-map+) (= op +amm-map-direct+))
           (if (amm-in a c)
               (progn (amm-forget a c)
                      (vrange-add a c b (mem-read 32 (+ p 36) :le) (if (= op +amm-map+) +vr-flexible+ +vr-direct+) 0))
               (say 1 "amm: a map at " (hex a 8) " outside the window, skipped")))
          ((or (= op +amm-unmap+) (= op +amm-unmap-prt+) (= op +amm-map-prt+))
           (if (amm-in a b) (amm-forget a b) (say 1 "amm: an unmap at " (hex a 8) " outside the window, skipped")))
          ((or (= op +amm-remap+) (= op +amm-remap-prt+))
           (if (and (amm-in a c) (amm-in b c))
               (progn (amm-copy a b c) (amm-forget b c) (amm-forget a c)
                      (vrange-add a c 0 (mem-read 32 (+ p 32) :le) +vr-direct+ 0))
               (say 1 "amm: a remap to " (hex a 8) " outside the window, skipped")))
          ((= op +amm-multimap+)
           (if (amm-in a c)
               (progn (say 1 "amm: a multimap at " (hex a 8) " of " (hex b 8) ": an alias is not modelled")
                      (amm-forget a c)
                      (vrange-add a c 0 (mem-read 32 (+ p 32) :le) +vr-direct+ 0))
               (say 1 "amm: a multimap at " (hex a 8) " outside the window, skipped")))
          ((or (= op +amm-protect+) (= op +amm-mtype+))
           (amm-protect-ranges a b (mem-read 32 (+ p 28) :le)))
          ((= op +amm-pa-prt+)
           (if (amm-in a b)
               (progn (amm-forget a b) (vrange-add a b 0 (mem-read 32 (+ p 28) :le) +vr-direct+ 0))
               (say 1 "amm: a PRT allocation at " (hex a 8) " outside the window, skipped")))
          (t (say 1 "amm: opcode " (udec op) " unknown, skipped")))
    nil))

(defun amm-submit (base bytes prio)
  "the records in BYTES bytes at BASE run -> the submission's id, or an error with bit 63 set"
  (declare (type u64 base bytes prio))
  (cond ((> (wrap 32 prio) 2) (logior (ash 1 63) #x80020016))
        ((= base 0) (logior (ash 1 63) #x80020001))
        (t (let ((at 0) (end (wrap 32 bytes)))
             (declare (type u64 at end))
             (loop while (< (+ at 8) end) do
               (let ((n (mem-read 32 (+ base at 4) :le)))
                 (if (or (< n 8) (> (+ at n) end))
                     (progn (say 1 "amm: a record of " (udec n) " bytes at " (udec at) ", the rest skipped")
                            (setq at end))
                     (progn (amm-exec (+ base at)) (setq at (+ at n))))))
             (setq *amm-submit* (wrap 32 (max 1 (+ *amm-submit* 1))))
             *amm-submit*))))
;; (base, bytes, priority 0..2)
(defhle "libSceAmpr" "sceAmprAmmSubmitCommandBuffer" :ret :i32 :args ((base :addr) (bytes :u32) (prio :u32))
  (let ((r (amm-submit base bytes prio))) (if (logbitp 63 r) (logand r #xFFFFFFFF) 0)))
;; (base, bytes, priority, *result {s32 result, u32 offset}, *id)
(defhle "libSceAmpr" "sceAmprAmmSubmitCommandBuffer2" :ret :i32 :args ((base :addr) (bytes :u32) (prio :u32) (result :addr) (out-id :addr))
  (let ((r (amm-submit base bytes prio)))
    (if (logbitp 63 r)
        (logand r #xFFFFFFFF)
        (progn (when (/= result 0) (mem-write 64 result 0 :le))
               (when (/= out-id 0) (mem-write 32 out-id r :le))
               0))))
;; (base, bytes, priority, *id): the id needed
(defhle "libSceAmpr" "sceAmprAmmSubmitCommandBuffer3" :ret :i32 :args ((base :addr) (bytes :u32) (prio :u32) (out-id :addr))
  (if (= out-id 0)
      #x80020016
      (let ((r (amm-submit base bytes prio)))
        (if (logbitp 63 r) (logand r #xFFFFFFFF) (progn (mem-write 32 out-id r :le) 0)))))
;; ESRCH for an id never given
(defhle "libSceAmpr" "sceAmprAmmWaitCommandBufferCompletion" :ret :i32 :args ((id :u32))
  (if (or (= (wrap 32 id) 0) (> (wrap 32 id) *amm-submit*)) #x80020003 0))
(defhle "libSceAmpr" "sceAmprAmmSetPageTablePoolOccupancyNotificationThreshold" :ret :i32 :args ((n :i32)) 0)

;; (*stats): its size u64 in, at most #x18; the page table pool's 512 entries, none taken, the
;; rings idle (flags 7)
(defhle "libSceAmpr" "sceAmprAmmGetUsageStatsData" :ret :i32 :args ((stats :addr))
  (let ((n (if (= stats 0) 0 (mem-read 64 stats :le))))
    (cond ((or (= stats 0) (> n #x18)) #x80020016)
          (t (dotimes (i n) (mem-write 8 (+ stats i) 0))
             (when (>= n 8) (mem-write 64 stats n :le))
             (when (>= n 10) (mem-write 16 (+ stats 8) 512 :le))
             (when (>= n 20) (mem-write 32 (+ stats 16) 7 :le))
             0))))
;; (*start *end *multimap-start *multimap-end): the window; no multimap range
(defhle "libSceAmpr" "sceAmprAmmGetVirtualAddressRanges" :ret :i32 :args ((s :addr) (e :addr) (ms :addr) (me :addr))
  (let* ((b (amm-base)) (end (if (= b 0) 0 (+ b +amm-window+))))
    (when (/= s 0) (mem-write 64 s b :le))
    (when (/= e 0) (mem-write 64 e end :le))
    (when (/= ms 0) (mem-write 64 ms end :le))
    (when (/= me 0) (mem-write 64 me end :le))
    0))
;; (search-start search-end size align usage *offset): 2 MiB blocks, usage 0 (direct) or 1 (auto)
(defhle "libSceAmpr" "sceAmprAmmGiveDirectMemory" :ret :i32 :args ((s :i64) (e :i64) (size :usize) (align :usize) (usage :i32) (out :addr))
  (if (or (= out 0) (= size 0) (/= (logand size #x1FFFFF) 0) (/= (logand align #x1FFFFF) 0) (> (wrap 32 usage) 1))
      #x80020016
      (direct-alloc size (if (= align 0) #x200000 align) 0 out)))

;;; ---- the OnCompletion commands: ampr.lisp's _04_00 ones -----------------------------------------

(defhle-as "libSceAmpr" "sceAmprCommandBufferWaitOnAddress" hle/sceamprcommandbufferwaitonaddress_04_00)
(defhle-as "libSceAmpr" "sceAmprMeasureCommandSizeWaitOnAddress" hle/sceamprmeasurecommandsizewaitonaddress_04_00)
(defhle-as "libSceAmpr" "sceAmprCommandBufferWriteKernelEventQueueOnCompletion"
           hle/sceamprcommandbufferwritekerneleventqueue_04_00)
(defhle-as "libSceAmpr" "sceAmprMeasureCommandSizeWriteKernelEventQueueOnCompletion"
           hle/sceamprmeasurecommandsizewritekerneleventqueue_04_00)
(defhle-as "libSceAmpr" "sceAmprCommandBufferWriteAddressFromTimeCounterOnCompletion"
           hle/sceamprcommandbufferwriteaddressfromtimecounter_04_00)
(defhle-as "libSceAmpr" "sceAmprCommandBufferWriteAddressFromCounterOnCompletion"
           hle/sceamprcommandbufferwriteaddressfromcounter_04_00)
(defhle-as "libSceAmpr" "sceAmprCommandBufferWriteAddressFromCounterPairOnCompletion"
           hle/sceamprcommandbufferwriteaddressfromcounterpair_04_00)
;; (cb, u64 *address, value): EPERM inside a map
(defhle "libSceAmpr" "sceAmprCommandBufferWriteAddressOnCompletion" :ret :i32 :args ((cb :addr) (addr :addr) (v :u64))
  (cond ((or (= addr 0) (/= (logand addr 7) 0)) #x80020016)
        ((and (/= cb 0) (/= (logand (mem-read 32 cb :le) +apr-type-map-active+) 0)) #x80020001)
        (t (apr-add cb (apr-write-size v) +ac-write+ addr v 0))))
;; (cb, counter, value u32): a set of the counter's 32 bits
(defhle "libSceAmpr" "sceAmprCommandBufferWriteCounterOnCompletion" :ret :i32 :args ((cb :addr) (index :u8) (v :u32))
  (let ((n (apr-counter-write-size (wrap 8 index) 1 (wrap 32 v) 0)))
    (cond ((or (= cb 0) (>= n #x80000000)) #x80020016)
          ((/= (logand (mem-read 32 cb :le) +apr-type-map-active+) 0) #x80020001)
          (t (apr-add cb n +ac-counter+ 0 (wrap 32 v) (wrap 8 index))))))
;; (cb, counter, reference u32, compare 0..3, flush): its 32 bits; not waited (ampr.lisp)
(defhle "libSceAmpr" "sceAmprCommandBufferWaitOnCounter" :ret :i32 :args ((cb :addr) (index :u8) (v :u32) (cmp :u8) (flush :u8))
  (let ((n (apr-counter-wait-size 1 (wrap 32 v) (wrap 8 cmp) 0 0 (wrap 8 flush))))
    (if (or (= cb 0) (>= (wrap 8 index) 128) (> (wrap 8 cmp) 3) (>= n #x80000000))
        #x80020016
        (apr-add cb n +ac-wait+ 0 (wrap 32 v) (wrap 8 index)))))
(defhle "libSceAmpr" "sceAmprMeasureCommandSizeWaitOnCounter" :ret :u64 :args ((index :u64) (v :u64) (cmp :u64) (flush :u64))
  (if (or (>= (wrap 8 index) 128) (> (wrap 8 cmp) 3))
      #x80020016
      (apr-counter-wait-size 1 (wrap 32 v) (wrap 8 cmp) 0 0 (wrap 8 flush))))
(defhle "libSceAmpr" "sceAmprMeasureCommandSizeWriteAddressOnCompletion" :ret :u64 :args ((addr :u64) (v :u64)) (apr-write-size v))
(defhle "libSceAmpr" "sceAmprMeasureCommandSizeWriteCounterOnCompletion" :ret :u64 :args ((index :u64) (v :u64))
  (apr-counter-write-size (wrap 8 index) 1 (wrap 32 v) 0))
(defhle "libSceAmpr" "sceAmprMeasureCommandSizeWriteAddressFromTimeCounterOnCompletion" :ret :u64 :args ((addr :addr))
  (if (or (= addr 0) (/= (logand addr 7) 0)) #x80020016 #x20))
(defhle "libSceAmpr" "sceAmprMeasureCommandSizeWriteAddressFromCounterOnCompletion" :ret :u64 :args ((addr :addr) (index :u8))
  (if (or (= addr 0) (/= (logand addr 7) 0)) #x80020016 #x20))
;; a pair: an even counter ([ANYPS5])
(defhle "libSceAmpr" "sceAmprMeasureCommandSizeWriteAddressFromCounterPairOnCompletion" :ret :u64 :args ((addr :addr) (index :u8))
  (if (or (= addr 0) (/= (logand addr 7) 0) (logbitp 0 index)) #x80020016 #x20))

;;; ---- the C library's functions the library exports ----------------------------------------------

;; fpclassify of a double: NaN 2, infinite 1, zero 0, subnormal -2, normal -1
(defhle "libSceAmpr" "sceAmprFpclassifyd" :ret :i32 :args ((x :f64))
  (let ((m (logand x #x7FFFFFFFFFFFFFFF)))
    (cond ((> m #x7FF0000000000000) 2) ((= m #x7FF0000000000000) 1) ((= m 0) 0)
          ((< m #x0010000000000000) (wrap 64 -2)) (t (wrap 64 -1)))))
;; FLT_ROUNDS: to nearest (1); the guest's MXCSR not read
(defhle "libSceAmpr" "sceAmprFltrounds" :ret :i32 :args () 1)
;; (x, y) -> y * sinh x; NaN for an infinity times a zero
(defun amp-sinh (x)
  "sinh of the double of bits X: below 1 in size its series to x^17, else (e^x - e^-x) / 2"
  (declare (type u64 x))
  (if (< (logand x #x7FFFFFFFFFFFFFFF) #x3FF0000000000000)
      (let ((x2 (fmul :f64 :rne x x)) (term x) (sum x))
        (declare (type u64 x2 term sum))
        (dotimes (k 8)
          (setq term (fdiv :f64 :rne (fmul :f64 :rne term x2) (int-to-f :f64 :rne (* (+ (* 2 k) 2) (+ (* 2 k) 3)))))
          (setq sum (fadd :f64 :rne sum term)))
        sum)
      (let ((e (host-f64 exp x)))
        (fmul :f64 :rne #x3FE0000000000000 (fsub :f64 :rne e (fdiv :f64 :rne #x3FF0000000000000 e))))))
(defhle "libSceAmpr" "sceAmprSinh" :ret :f64 :args ((x :f64) (y :f64))
  (let ((ex (logand x #x7FFFFFFFFFFFFFFF)) (ey (logand y #x7FFFFFFFFFFFFFFF)))
    (cond ((> ex #x7FF0000000000000) x)
          ((> ey #x7FF0000000000000) y)
          ((or (and (= ex #x7FF0000000000000) (= ey 0)) (and (= ex 0) (= ey #x7FF0000000000000)))
           #x7FF8000000000000)
          ((or (= ex 0) (= ey 0) (= ex #x7FF0000000000000) (= ey #x7FF0000000000000))
           (fmul :f64 :rne x y))
          (t (fmul :f64 :rne y (amp-sinh x))))))

;; (dividend lo hi, divisor lo hi) -> the quotient, RAX low and RDX high; a zero divisor gives 0
(defhle "libSceAmpr" "sceAmprUdivti3" :ret :u64 :args ((lo :u64) (hi :u64) (dlo :u64) (dhi :u64))
  (let ((ql 0) (qh 0) (rl 0) (rh 0))
    (declare (type u64 ql qh rl rh))
    (if (and (= dlo 0) (= dhi 0))
        (say 1 "ampr: __udivti3 by zero")
        (dotimes (i 128)
          (let* ((idx (- 127 i))
                 (bit (if (>= idx 64) (logand (ash hi (- 64 idx)) 1) (logand (ash lo (- idx)) 1)))
                 (carry (ash rh -63)))
            (setq rh (logior (wrap 64 (ash rh 1)) (ash rl -63)) rl (logior (wrap 64 (ash rl 1)) bit))
            (when (or (= carry 1) (> rh dhi) (and (= rh dhi) (>= rl dlo)))
              (let ((borrow (if (< rl dlo) 1 0)))
                (setq rl (wrap 64 (- rl dlo)) rh (wrap 64 (- rh dhi borrow))))
              (if (>= idx 64) (setq qh (logior qh (ash 1 (- idx 64)))) (setq ql (logior ql (ash 1 idx))))))))
    (setf (aref (isa.x86:x86-gprs cpu) 2) qh)
    ql))

;; (handler) -> the one before (0 at first: the default); IgnoreHandlerS does nothing
(defhle "libSceAmpr" "sceAmprSetConstraintHandlerS" :ret :addr :args ((h :addr))
  (let ((old *amp-handler*)) (setq *amp-handler* h) old))
(defhle "libSceAmpr" "sceAmprIgnoreHandlerS" :ret :void :args ((msg :addr) (p :addr) (err :i32)) 0)

;; the "C" locale's lconv: ten strings ("." the decimal point, the others empty) and fourteen chars
;; of CHAR_MAX (the BSD layout, *unverified* for the console's C library)
(defhle "libSceAmpr" "sceAmprLocaleconv" :ret :addr :args ()
  (when (= *amp-lconv* 0)
    (let ((p (kmem-alloc #x100 #x4000)))
      (when (/= p 0)
        (dotimes (i #x100) (mem-write 8 (+ p i) 0))
        (mem-write 8 (+ p #x80) 46)
        (dotimes (i 10) (mem-write 64 (+ p (* 8 i)) (+ p (if (= i 0) #x80 #x82)) :le))
        (dotimes (i 14) (mem-write 8 (+ p #x50 i) 127))
        (setq *amp-lconv* p))))
  *amp-lconv*)

;; (u16 *dest, src, n): bytes widened, to the NUL or N -> the count (without the NUL); no DEST: the length
(defhle "libSceAmpr" "sceAmprMbstowcs" :ret :usize :args ((d :addr) (s :addr) (n :usize))
  (cond ((= s 0) 0)
        ((= d 0) (cstr-len s #x7FFFFFFF))
        (t (let ((k 0) (more t))
             (declare (type u64 k))
             (loop while (and more (< k n)) do
               (let ((c (mem-read 8 (+ s k))))
                 (mem-write 16 (+ d (* 2 k)) c :le)
                 (if (= c 0) (setq more nil) (setq k (+ k 1)))))
             k))))

(defconstant +amp-rsize-max+ #x1FFFFFFFFFFFFFFF)
;; (u16 *dest, size, u16 *src): EINVAL for no destination or no source, ERANGE for no room; the
;; destination emptied on an error
(defhle "libSceAmpr" "sceAmprWcscpyS" :ret :i32 :args ((d :addr) (size :usize) (s :addr))
  (cond ((or (= d 0) (= size 0) (> size +amp-rsize-max+)) 22)
        ((= s 0) (mem-write 16 d 0 :le) 22)
        (t (let ((n 0))
             (declare (type u64 n))
             (loop while (and (< n size) (/= (mem-read 16 (+ s (* 2 n)) :le) 0)) do (setq n (+ n 1)))
             (if (>= n size)
                 (progn (mem-write 16 d 0 :le) 34)
                 (progn (dotimes (i (+ n 1)) (mem-write 16 (+ d (* 2 i)) (mem-read 16 (+ s (* 2 i)) :le) :le)) 0))))))

;; (size_t *result, dest, capacity, u16 *src, limit): the characters below #x80 as bytes (others
;; EILSEQ: the console's multibyte encoding not modelled)
(defhle "libSceAmpr" "sceAmprWcstombsS" :ret :i32 :args ((res :addr) (d :addr) (cap :usize) (s :addr) (lim :usize))
  (cond ((or (= res 0) (= s 0) (and (= d 0) (/= cap 0)) (> cap +amp-rsize-max+)) 22)
        (t (let ((n 0) (bad 0) (most (if (= d 0) +amp-rsize-max+ lim)))
             (declare (type u64 n bad most))
             (loop while (and (< n most) (= bad 0) (/= (mem-read 16 (+ s (* 2 n)) :le) 0)) do
               (if (>= (mem-read 16 (+ s (* 2 n)) :le) #x80) (setq bad 1) (setq n (+ n 1))))
             (cond ((= bad 1)
                    (when (/= d 0) (mem-write 8 d 0))
                    (mem-write 64 res (wrap 64 -1) :le)
                    86)
                   ((= d 0) (mem-write 64 res n :le) 0)
                   ((>= n cap) (mem-write 8 d 0) (mem-write 64 res (wrap 64 -1) :le) 34)
                   (t (dotimes (i n) (mem-write 8 (+ d i) (mem-read 16 (+ s (* 2 i)) :le)))
                      (mem-write 8 (+ d n) 0)
                      (mem-write 64 res n :le)
                      0))))))

(defun amp-delim (dl c)
  "C one of the delimiters at DL"
  (declare (type u64 dl c))
  (let ((k 0) (hit nil))
    (declare (type u64 k))
    (loop while (and (not hit) (/= (mem-read 8 (+ dl k)) 0)) do
      (when (= (mem-read 8 (+ dl k)) c) (setq hit t))
      (setq k (+ k 1)))
    hit))
;; strtok_s (str, rsize_t *max, delimiters, char **context) -> the token or 0
(defhle "libSceAmpr" "sceAmprStrtokS" :ret :addr :args ((str :addr) (pmax :addr) (dl :addr) (ctx :addr))
  (if (or (= pmax 0) (= ctx 0) (= dl 0) (> (mem-read 64 pmax :le) +amp-rsize-max+)
          (and (= str 0) (= (mem-read 64 ctx :le) 0)))
      0
      (let* ((p (if (= str 0) (mem-read 64 ctx :le) str)) (left (mem-read 64 pmax :le)) (ok t))
        (declare (type u64 p left))
        ;; the delimiters before the token
        (loop while (and ok (/= (mem-read 8 p) 0) (amp-delim dl (mem-read 8 p))) do
          (if (<= left 1) (setq ok nil) (setq p (+ p 1) left (- left 1))))
        (cond ((or (not ok) (= left 0)) 0)
              ((= (mem-read 8 p) 0) (mem-write 64 pmax left :le) (mem-write 64 ctx p :le) 0)
              (t (let ((q p) (fin nil))
                   (declare (type u64 q))
                   (loop while (and ok (not fin)) do
                     (let ((c (mem-read 8 q)))
                       (cond ((= c 0) (setq fin t))
                             ((amp-delim dl c) (mem-write 8 q 0) (setq q (+ q 1) left (- left 1) fin t))
                             ((<= left 1) (setq ok nil))
                             (t (setq q (+ q 1) left (- left 1))))))
                   (if ok
                       (progn (mem-write 64 pmax left :le) (mem-write 64 ctx q :le) p)
                       0)))))))

;;; asctime_s / ctime_s: "Www Mmm dd hh:mm:ss yyyy\n", 26 bytes with the NUL
(defmacro amp-name3 (i str)
  `(case ,i
     ,@(loop for k below (floor (length str) 3)
             collect `(,k ,(+ (char-code (char str (* 3 k))) (ash (char-code (char str (+ (* 3 k) 1))) 8)
                              (ash (char-code (char str (+ (* 3 k) 2))) 16))))
     (otherwise #x3F3F3F)))
(defun amp-put3 (p v) (declare (type u64 p v)) (dotimes (k 3) (mem-write 8 (+ p k) (logand (ash v (* -8 k)) 255))) nil)
(defun amp-put2 (p v pad)
  "V (0..99) in two places: PAD the tens' character when V < 10"
  (declare (type u64 p v pad))
  (mem-write 8 p (if (< v 10) pad (+ 48 (floor v 10))))
  (mem-write 8 (+ p 1) (+ 48 (mod v 10)))
  nil)
(defun amp-asctime (buf size sec mn hr mday mon year wday)
  "the text of the time, YEAR from 1900, to BUF -> 0, or EINVAL for a field out of range"
  (declare (type u64 buf size sec mn hr mday mon year wday))
  (let ((y (+ year 1900)))
    (declare (type u64 y))
    (if (or (> sec 60) (> mn 59) (> hr 23) (< mday 1) (> mday 31) (> mon 11) (> wday 6) (< y 1000) (> y 9999))
        (progn (mem-write 8 buf 0) 22)
        (progn
          (amp-put3 buf (amp-name3 wday "SunMonTueWedThuFriSat"))
          (mem-write 8 (+ buf 3) 32)
          (amp-put3 (+ buf 4) (amp-name3 mon "JanFebMarAprMayJunJulAugSepOctNovDec"))
          (mem-write 8 (+ buf 7) 32)
          (amp-put2 (+ buf 8) mday 32)
          (mem-write 8 (+ buf 10) 32)
          (amp-put2 (+ buf 11) hr 48) (mem-write 8 (+ buf 13) 58)
          (amp-put2 (+ buf 14) mn 48) (mem-write 8 (+ buf 16) 58)
          (amp-put2 (+ buf 17) sec 48) (mem-write 8 (+ buf 19) 32)
          (amp-put2 (+ buf 20) (floor y 100) 48) (amp-put2 (+ buf 22) (mod y 100) 48)
          (mem-write 8 (+ buf 24) 10) (mem-write 8 (+ buf 25) 0)
          0))))
(defun amp-tm-field (tm i)
  "the Ith int of a struct tm; a negative one made too large to pass"
  (declare (type u64 tm i))
  (let ((v (mem-read 32 (+ tm (* 4 i)) :le))) (if (logbitp 31 v) #xFFFFFFFF v)))
;; (buffer, size, struct tm *): EINVAL without a buffer, ERANGE when it is under 26 bytes
(defhle "libSceAmpr" "sceAmprAsctimeS" :ret :i32 :args ((buf :addr) (size :usize) (tm :addr))
  (cond ((or (= buf 0) (= size 0) (> size +amp-rsize-max+)) 22)
        ((< size 26) (mem-write 8 buf 0) 34)
        ((= tm 0) (mem-write 8 buf 0) 22)
        (t (amp-asctime buf size (amp-tm-field tm 0) (amp-tm-field tm 1) (amp-tm-field tm 2) (amp-tm-field tm 3)
                        (amp-tm-field tm 4) (amp-tm-field tm 5) (amp-tm-field tm 6)))))
;; (buffer, size, time_t *): the local time is UTC (an offline console with no zone set); a time
;; before 1970 refused
(defhle "libSceAmpr" "sceAmprCtimeS" :ret :i32 :args ((buf :addr) (size :usize) (pt :addr))
  (cond ((or (= buf 0) (= size 0) (> size +amp-rsize-max+)) 22)
        ((< size 26) (mem-write 8 buf 0) 34)
        ((or (= pt 0) (logbitp 63 (mem-read 64 pt :le))) (mem-write 8 buf 0) 22)
        (t (let* ((tv (mem-read 64 pt :le)) (days (floor tv 86400)) (s (mod tv 86400))
                  ;; the civil date of a day count (the era algorithm of H. Hinnant's date library)
                  (z (+ days 719468)) (era (floor z 146097)) (doe (- z (* era 146097)))
                  (yoe (floor (- (+ doe (floor doe 146096)) (floor doe 1460) (floor doe 36524)) 365))
                  (doy (- doe (- (+ (* 365 yoe) (floor yoe 4)) (floor yoe 100))))
                  (mp (floor (+ (* 5 doy) 2) 153))
                  (d (+ (- doy (floor (+ (* 153 mp) 2) 5)) 1))
                  (m (if (< mp 10) (+ mp 3) (- mp 9)))
                  (y (+ yoe (* era 400) (if (<= m 2) 1 0))))
             (declare (type u64 tv days s z era doe yoe doy mp d m y))
             (if (< y 1900)
                 (progn (mem-write 8 buf 0) 22)
                 (amp-asctime buf size (mod s 60) (mod (floor s 60) 60) (floor s 3600) d (- m 1) (- y 1900)
                              (mod (+ days 4) 7)))))))

;;; no source has these (two of them the C++ library's time_get): logged
(defhle-todo "libSceAmpr"
  "#Bu6ZdQrSG2o" "#wvFdEwBfpQI"
  "#-vXEQdRADLI" :ret :addr :args ((str :addr) (remaining :addr) (delimiters :addr) (context :addr))
  "#0hlfW1O4Aa4" :ret :addr :args ()
  "#2UFh+YKfuzk" :ret :i32 :args ((buffer :addr) (size :usize) (time :addr))
  "#6f5f-qx4ucA" :ret :i32 :args ((dest :addr) (size :usize) (src :addr))
  "#802pFCwC9w0"
  "#ENLfKJEZTjE" :ret :addr :args ((handler :addr))
  "#Jo9ON-AX9eU" :ret :i32 :args ()
  "#MU25eqxSDTw" :ret :f64 :args ((x :f64) (y :f64))
  "#ODGONXcSmz4" :ret :void :args ((message :addr) (pointer :addr) (error :i32))
  "#VUzjXknPPBs" :ret :usize :args ((dest :addr) (src :addr) (size :usize))
  "#qPe7-h5Jnuc" :ret :i32 :args ((buffer :addr) (size :usize) (time :addr))
  "#qlWiRfOJx1A" :ret :i32 :args ((value :f64))
  "#sZLrjx-yEx4" :ret :i32 :args ((result :addr) (destination :addr) (capacity :usize) (source :addr) (limit :usize)))
