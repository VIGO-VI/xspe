;;;; alloc.lisp - alloc: malloc, free and the C library's other allocators, and operator delete, on a guest window.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;; After ScarletNX's src/nx/nn/alloc.c ([SCARLETNX]).
;;;;
;;;; The C library's allocation functions that a module exports (malloc,
;;;; calloc, realloc, free, aligned_alloc, memalign, posix_memalign, strdup,
;;;; strndup), every operator delete, and the SDK heap's functions that a
;;;; block of malloc's can reach (StandardAllocator::GetSizeOf, CentralHeap's
;;;; Free, FreeWithSize, Realloc, Shrink and GetAllocSize) take their blocks
;;;; from one allocator here, in a window of the wide space that no program
;;;; region reaches (+ALLOC-LO+ to +ALLOC-HI+, params.lisp). ScarletNX puts
;;;; the host's jemalloc on such a window; the kit describes the allocator
;;;; instead, in guest memory:
;;;;
;;;;   * A block of class C is 2^C bytes from a start B on its alignment
;;;;     (16 bytes, a page from class 12), from the window's bump pointer or
;;;;     from the class's free list (its next block at B + 16, past the
;;;;     header of a block P = B + 16).
;;;;   * The pointer P given out is B + 16, or B + a page from class 12, so
;;;;     that a block of a page or more starts on a page as the SDK's
;;;;     allocator starts it (a game hands such blocks to the kernel); an
;;;;     aligned block's P is further on, at its alignment.
;;;;   * The 16 bytes before P hold a header: +ALLOC-MAGIC+ and C, then B.
;;;;     Its first word changes when the block is freed.
;;;;
;;;; A pointer outside the window, which the game's own allocator made, goes
;;;; to the hooked function's own code (hook-original). So does a pointer in
;;;; the window with no header of a live block (a piece of a region that
;;;; the game's allocator carved out of a block of malloc's), counted in
;;;; *ALLOC-FOREIGN*; ScarletNX keeps a table of the live blocks instead. A
;;;; block freed twice is refused and counted (*ALLOC-TWICE*). An operator
;;;; new that finds no room runs its own code, which throws as the game's
;;;; build does.
;;;;
;;;; The window's pages up to the bump pointer are Normal RW in the process's
;;;; memory map (vm-alloc-map), as ScarletNX's extent_alloc maps them: a
;;;; game hands blocks of malloc's to the kernel (CreateTransferMemory,
;;;; SetMemoryAttribute), which refuses free pages with InvalidCurrentMemory.
;;;;
;;;; Not ported yet: operator new (its declarations have a check of the
;;;; module's code, alloc_new_shape, which the kit does not make yet),
;;;; std::vector's destructor (a pattern and a check), and TlsHeapCache's
;;;; functions (patterns).

(in-package :sys.horizon.nn)

(defconstant +alloc-magic+ #x4E4E414C)        ; "LANN"
(defconstant +alloc-freed+ #x4E4E4146)        ; "FANN"
(defconstant +alloc-page+ #x1000)
(defconstant alloc-class-min 5)                ; 32 bytes: 16 of header, 16 to use
(defconstant alloc-class-max 36)               ; 64 GiB
(defconstant +alloc-enomem+ 12)
(defconstant +alloc-einval+ 22)

(declaim (type (unsigned-byte 64) *alloc-top*)
         (type (unsigned-byte 32) *alloc-foreign* *alloc-twice* *alloc-said*)
         (type (simple-array (unsigned-byte 64) (40)) *alloc-free*))
(defparameter *alloc-top* +alloc-lo+)          ; the bump pointer
(declaim (type (unsigned-byte 64) *alloc-mapped*))
(defparameter *alloc-mapped* +alloc-lo+)       ; the end of the pages in the memory map (vm-alloc-map)
(defparameter *alloc-free* (make-array 40 :element-type '(unsigned-byte 64) :initial-element 0)) ; by class
(defparameter *alloc-foreign* 0)               ; pointers in the window that are no live block
(defparameter *alloc-twice* 0)                 ; blocks freed again
(defparameter *alloc-said* 0)

(defun alloc-reset ()
  (setq *alloc-top* +alloc-lo+ *alloc-mapped* +alloc-lo+ *alloc-foreign* 0 *alloc-twice* 0 *alloc-said* 0)
  (dotimes (i 40) (setf (aref *alloc-free* i) 0))
  nil)

(defun alloc-head (c)
  "the header's room before P in a block of class C"
  (declare (type (unsigned-byte 32) c))
  (if (>= c 12) +alloc-page+ 16))

(defun align-up (x a)
  (declare (type (unsigned-byte 64) x a))
  (logand (+ x (- a 1)) (lognot (- a 1))))

(defun alloc-map ()
  "the pages up to the bump pointer Normal RW in the process's memory map, as ScarletNX maps them
   (vm-alloc-map). With no room in the map's table they stay free there, and the next block tries again"
  (let ((end (align-up *alloc-top* +alloc-page+)))
    (declare (type (unsigned-byte 64) end))
    (when (and (> end *alloc-mapped*) (= (vm-alloc-map *alloc-mapped* (- end *alloc-mapped*)) 1))
      (setq *alloc-mapped* end)))
  nil)

(defun alloc-block (c)
  "a block of class C -> its start, or 0 when the window is full"
  (declare (type (unsigned-byte 32) c))
  (let ((b (aref *alloc-free* c)))
    (declare (type (unsigned-byte 64) b))
    (if (/= b 0)
        (progn (setf (aref *alloc-free* c) (wr64 (+ b 16))) b)
        (let ((at (align-up *alloc-top* (if (>= c 12) +alloc-page+ 16))))
          (declare (type (unsigned-byte 64) at))
          (if (> (+ at (ash 1 c)) +alloc-hi+)
              0
              (progn (setq *alloc-top* (+ at (ash 1 c)))
                     (alloc-map)
                     at))))))

(defun alloc-take (size align zero)
  "SIZE bytes (1 at least) at ALIGN (16 at least, a power of two; a page
   for a page or more), zeroed with ZERO 1 -> P, or 0 when there is no room"
  (declare (type (unsigned-byte 64) size align) (type (unsigned-byte 32) zero))
  (let* ((n (if (= size 0) 1 size))
         (a (cond ((and (>= n +alloc-page+) (< align +alloc-page+)) +alloc-page+) ((< align 16) 16) (t align)))
         (c alloc-class-min))
    (declare (type (unsigned-byte 64) n a) (type (unsigned-byte 32) c))
    ;; the class: room for the header, the alignment's slack beyond it, and N
    (loop while (and (<= c alloc-class-max)
                     (< (ash 1 c) (+ n (alloc-head c) (if (> a (alloc-head c)) (- a (alloc-head c)) 0))))
          do (setq c (+ c 1)))
    (if (or (> c alloc-class-max) (> n (ash 1 alloc-class-max)))
        0
        (let ((b (alloc-block c)))
          (declare (type (unsigned-byte 64) b))
          (if (= b 0)
              0
              (let ((p (align-up (+ b (alloc-head c)) a)))
                (declare (type (unsigned-byte 64) p))
                (ww64 (- p 16) (logior (ash +alloc-magic+ 32) c))
                (ww64 (- p 8) b)
                (when (= zero 1)
                  (let ((i 0))
                    (declare (type (unsigned-byte 64) i))
                    (loop while (< i n) do (ww8 (+ p i) 0) (setq i (+ i 1)))))
                p))))))

(defun alloc-say-foreign (p)
  (declare (type (unsigned-byte 64) p))
  (when (< *alloc-said* 4)
    (setq *alloc-said* (+ *alloc-said* 1))
    (say 1 "hooks: " (hex p 10) " is in the allocator's window but no block of it: the function's own code takes it")))

;; (alloc-own p): 1 when P is a live block's, 0 when it is outside the
;; window (the game's allocator's), 2 when it is in the window but no live
;; block (counted, said), 3 when it is a block freed already (counted)
(defun alloc-own (p)
  (declare (type (unsigned-byte 64) p))
  (cond ((or (< p (+ +alloc-lo+ 16)) (>= p +alloc-hi+) (/= (logand p 15) 0)) 0)
        (t (let* ((w (wr64 (- p 16))) (c (logand w #xFFFFFFFF)) (b (wr64 (- p 8))))
             (declare (type (unsigned-byte 64) w c b))
             (cond ((or (< c alloc-class-min) (> c alloc-class-max) (< b +alloc-lo+) (> b p)
                        (> (- p b) (ash 1 c)))
                    (setq *alloc-foreign* (+ *alloc-foreign* 1)) (alloc-say-foreign p) 2)
                   ((= (ash w -32) +alloc-magic+) 1)
                   ((= (ash w -32) +alloc-freed+) (setq *alloc-twice* (+ *alloc-twice* 1)) 3)
                   (t (setq *alloc-foreign* (+ *alloc-foreign* 1)) (alloc-say-foreign p) 2))))))

(defun alloc-usable (p)
  "the bytes the live block P holds"
  (declare (type (unsigned-byte 64) p))
  (- (+ (wr64 (- p 8)) (ash 1 (logand (wr64 (- p 16)) 63))) p))

(defun alloc-give (p)
  "the live block P back to its class's list"
  (declare (type (unsigned-byte 64) p))
  (let ((c (logand (wr64 (- p 16)) 63)) (b (wr64 (- p 8))))
    (declare (type (unsigned-byte 32) c) (type (unsigned-byte 64) b))
    (ww64 (- p 16) (logior (ash +alloc-freed+ 32) c))
    (ww64 (+ b 16) (aref *alloc-free* c))
    (setf (aref *alloc-free* c) b)
    nil))

(defun alloc-copy (to from n)
  (declare (type (unsigned-byte 64) to from n))
  (let ((i 0))
    (declare (type (unsigned-byte 64) i))
    (loop while (< i n) do (ww8 (+ to i) (wr8 (+ from i))) (setq i (+ i 1))))
  nil)

(defun alloc-resize (p size)
  "the live block P resized to SIZE -> the block, P or a new one with P's
   bytes (P freed), or 0 when there is no room (P kept)"
  (declare (type (unsigned-byte 64) p size))
  (if (<= size (alloc-usable p))
      p
      (let ((q (alloc-take size 16 0)))
        (declare (type (unsigned-byte 64) q))
        (when (/= q 0)
          (alloc-copy q p (alloc-usable p))
          (alloc-give p))
        q)))

(defun pow2-p (a)
  (declare (type (unsigned-byte 64) a))
  (and (/= a 0) (= (logand a (- a 1)) 0)))

;; the free of P: a live block back, a foreign one to the function's own code
(defun alloc-free-or-own (cpu p)
  (declare (type a64 cpu) (type (unsigned-byte 64) p))
  (let ((o (alloc-own p)))
    (declare (type (unsigned-byte 32) o))
    (cond ((= o 1) (alloc-give p))
          ((and (or (= o 0) (= o 2)) (/= p 0)) (hook-original cpu)))
    nil))

;;; ---- the C library's ----------------------------------------------------------------------------------------------

(defhook alloc-malloc "malloc"
  :family alloc :ret :addr :args ((size :u64))
  (alloc-take size 16 0))

(defhook alloc-calloc "calloc"
  :family alloc :ret :addr :args ((count :u64) (size :u64))
  (if (and (/= size 0) (> count (floor #xFFFFFFFFFFFFFFFF size)))
      0
      (alloc-take (* count size) 16 1)))

(defhook alloc-realloc "realloc"
  :family alloc :ret :addr :args ((p :addr) (size :u64))
  (if (= p 0)
      (alloc-take size 16 0)
      (let ((o (alloc-own p)))
        (declare (type (unsigned-byte 32) o))
        (cond ((= o 1) (alloc-resize p (if (= size 0) 1 size)))
              ((= o 3) 0)
              (t (hook-original cpu) 0)))))

(defhook alloc-free "free"
  :family alloc :ret :void :args ((p :addr))
  (alloc-free-or-own cpu p))
(defhook alloc-delete "_ZdaPv"
  :family alloc :ret :void :args ((p :addr))
  (alloc-free-or-own cpu p))

(defhook alloc-delete "_ZdaPvRKSt9nothrow_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdaPvSt11align_val_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdaPvSt11align_val_tRKSt9nothrow_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdaPvm"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdaPvmSt11align_val_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdlPv"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdlPvRKSt9nothrow_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdlPvSt11align_val_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdlPvSt11align_val_tRKSt9nothrow_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdlPvm"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-delete "_ZdlPvmSt11align_val_t"
  :family alloc :ret :void :args ((p :addr)))

(defhook alloc-aligned "aligned_alloc"
  :family alloc :ret :addr :args ((align :u64) (size :u64))
  (if (pow2-p align) (alloc-take size align 0) 0))

(defhook alloc-aligned "memalign"
  :family alloc :ret :addr :args ((align :u64) (size :u64)))

(defhook alloc-posix-memalign "posix_memalign"
  :family alloc :ret :i32 :args ((out :addr) (align :u64) (size :u64))
  (if (or (not (pow2-p align)) (/= (logand align 7) 0))
      +alloc-einval+
      (let ((p (alloc-take size align 0)))
        (declare (type (unsigned-byte 64) p))
        (if (= p 0) +alloc-enomem+ (progn (ww64 out p) 0)))))

(defhook alloc-strdup "strdup"
  :family alloc :ret :addr :args ((s :addr))
  (let ((n 0))
    (declare (type (unsigned-byte 64) n))
    (loop while (/= (wr8 (+ s n)) 0) do (setq n (+ n 1)))
    (let ((p (alloc-take (+ n 1) 16 0)))
      (declare (type (unsigned-byte 64) p))
      (when (/= p 0) (alloc-copy p s (+ n 1)))
      p)))

(defhook alloc-strndup "strndup"
  :family alloc :ret :addr :args ((s :addr) (max :u64))
  (let ((n 0))
    (declare (type (unsigned-byte 64) n))
    (loop while (and (< n max) (/= (wr8 (+ s n)) 0)) do (setq n (+ n 1)))
    (let ((p (alloc-take (+ n 1) 16 0)))
      (declare (type (unsigned-byte 64) p))
      (when (/= p 0) (alloc-copy p s n) (ww8 (+ p n) 0))
      p)))

;;; ---- the SDK heap's, for a block of malloc's --------------------------------------------------------------------
;;; A game whose malloc is its nn::mem::StandardAllocator's hands the
;;; allocator a block that malloc gave, which the heap never saw. These take
;;; a live block as the allocator's, and give any other pointer to their own
;;; code. The results are the heap's: a size, or 0 and an errno.

(defhook alloc-std-size "_ZN2nn7nlibsdk4heap11CentralHeap12GetAllocSizeEPKv"
  :family alloc :ret :u64 :args ((heap :addr) (p :addr))
  (if (= (alloc-own p) 1) (alloc-usable p) (progn (hook-original cpu) 0)))

(defhook alloc-std-size "_ZN2nn7nlibsdk4heap12TlsHeapCache21GetAllocSizeFuncMode0EPS2_PKv"
  :family alloc :ret :u64 :args ((cache :addr) (p :addr)))

(defhook alloc-std-size "_ZN2nn7nlibsdk4heap12TlsHeapCache22GetAllocSizeFunc_Mode0EPS2_PKv"
  :family alloc :ret :u64 :args ((cache :addr) (p :addr)))

(defhook alloc-std-size "_ZNK2nn3mem17StandardAllocator9GetSizeOfEPKv"
  :family alloc :ret :u64 :args ((self :addr) (p :addr)))

(defhook alloc-heap-free "_ZN2nn7nlibsdk4heap11CentralHeap4FreeEPv"
  :family alloc :ret :i32 :args ((heap :addr) (p :addr))
  (if (= (alloc-own p) 1) (progn (alloc-give p) 0) (progn (hook-original cpu) 0)))

(defhook alloc-heap-free "_ZN2nn7nlibsdk4heap12TlsHeapCache13FreeFuncMode0I*EEiPS2_Pv"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr))
  :pattern 1)

(defhook alloc-heap-free "_ZN2nn7nlibsdk4heap12TlsHeapCache14FreeFunc_Mode0I*EEiPS2_Pv"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr))
  :pattern 1)

(defhook alloc-heap-free-size "_ZN2nn7nlibsdk4heap11CentralHeap12FreeWithSizeEPvm"
  :family alloc :ret :i32 :args ((heap :addr) (p :addr) (size :u64))
  (if (= (alloc-own p) 1) (progn (alloc-give p) 0) (progn (hook-original cpu) 0)))

(defhook alloc-heap-free-size "_ZN2nn7nlibsdk4heap12TlsHeapCache17FreeFuncSizeMode0I*EEiPS2_Pvm"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr) (size :u64))
  :pattern 1)

(defhook alloc-heap-free-size "_ZN2nn7nlibsdk4heap12TlsHeapCache18FreeFuncSize_Mode0I*EEiPS2_Pvm"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr) (size :u64))
  :pattern 1)

;; the block resized at *OUT: 0, or ENOMEM with *OUT 0 and the block kept; a
;; size of 0 is EINVAL and one with its top bit set ENOMEM, *OUT untouched
(defhook alloc-heap-realloc "_ZN2nn7nlibsdk4heap11CentralHeap7ReallocEPvmPS3_"
  :family alloc :ret :i32 :args ((heap :addr) (p :addr) (size :u64) (out :addr))
  (cond ((/= (alloc-own p) 1) (hook-original cpu) 0)
        ((= size 0) +alloc-einval+)
        ((/= (ash size -63) 0) +alloc-enomem+)
        (t (let ((r (alloc-resize p size)))
             (declare (type (unsigned-byte 64) r))
             (ww64 out r)
             (if (= r 0) +alloc-enomem+ 0)))))

(defhook alloc-heap-realloc "_ZN2nn7nlibsdk4heap12TlsHeapCache16ReallocFuncMode0I*EEiPS2_PvmPS8_"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr) (size :u64) (out :addr))
  :pattern 1)

(defhook alloc-heap-realloc "_ZN2nn7nlibsdk4heap12TlsHeapCache17ReallocFunc_Mode0I*EEiPS2_PvmPS8_"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr) (size :u64) (out :addr))
  :pattern 1)

;; a shrink in place: 0 when SIZE fits in the block, EINVAL when not
(defhook alloc-heap-shrink "_ZN2nn7nlibsdk4heap11CentralHeap6ShrinkEPvm"
  :family alloc :ret :i32 :args ((heap :addr) (p :addr) (size :u64))
  (cond ((/= (alloc-own p) 1) (hook-original cpu) 0)
        ((/= (ash size -63) 0) +alloc-enomem+)
        ((<= size (alloc-usable p)) 0)
        (t +alloc-einval+)))

(defhook alloc-heap-shrink "_ZN2nn7nlibsdk4heap12TlsHeapCache15ShrinkFuncMode0EPS2_Pvm"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr) (size :u64)))

(defhook alloc-heap-shrink "_ZN2nn7nlibsdk4heap12TlsHeapCache15ShrinkFuncMode0I*EEiPS2_Pvm"
  :family alloc :ret :i32 :args ((cache :addr) (p :addr) (size :u64))
  :pattern 1)
