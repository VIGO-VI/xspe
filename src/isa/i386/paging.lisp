;;;; paging.lisp - IA-32's paging: 32-bit paging with 4 MiB pages, PAE paging, the access rights, #PF, a TLB.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The system level's translation of a linear address to a physical one
;;;; ([SDM3] Vol. 3A, chapter 5), for the machine's memory map to call on
;;;; every access (I386-XLATE):
;;;;
;;;; - CR0.PG clear: the physical address is the linear one.
;;;; - 32-bit paging (5.3, CR4.PAE clear): CR3's page directory, a PDE per
;;;;   4 MiB; a PDE with PS set and CR4.PSE set maps a 4 MiB page (Table
;;;;   5-4; its bits 20:13 are physical bits 39:32, which the machine's 4 GiB
;;;;   below its top does not reach: they must be 0 here *(a named gap: the
;;;;   PSE-36 bits are taken as 0)*), else it gives a page table (Table 5-5),
;;;;   whose PTE maps a 4 KiB page (Table 5-6).
;;;; - PAE paging (5.4, CR4.PAE set): the four PDPTEs, loaded from CR3 when
;;;;   CR3 is written or paging turned on (5.4.1; a PDPTE with reserved bits
;;;;   set is #GP(0) there), a PDE per 2 MiB (2 MiB pages with PS), a PTE per
;;;;   4 KiB; entries of 64 bits. XD (bit 63) is not described: IA32_EFER's
;;;;   NXE cannot be set (sys.lisp keeps no EFER for IA-32's models), so
;;;;   bit 63 is reserved and #PF with RSVD set (5.7).
;;;; - Access rights (5.6.1): a user-mode access (CPL 3, not a system access
;;;;   of sys.lisp's SYSACC) needs U/S set at every level, its write R/W set
;;;;   at every level; a supervisor-mode write to a page R/W clear at some
;;;;   level is allowed when CR0.WP is clear.
;;;; - #PF (5.7): CR2 the linear address, the error code P (0), W/R (1),
;;;;   U/S (2), RSVD (3).
;;;; - The accessed and dirty flags (5.8): A set in each entry the walk uses,
;;;;   D in the entry that maps the page on a write.
;;;; - The TLB (5.10): 256 entries by the linear page's low bits, each the
;;;;   translation and its rights; flushed whole by a write of CR3 or CR4, a
;;;;   change of CR0.PG or PE, one entry by INVLPG. A global page (PGE) is
;;;;   flushed too: the SDM allows a processor to flush it ("may"), which
;;;;   keeps this one simple *(this description's choice)*.
;;;;
;;;; The paging structures are read and written in physical memory through
;;;; I386-PHYS-READ32/64 and I386-PHYS-WRITE32, which the machine defines
;;;; again (its memory map); these are the wide space's.

(in-package :isa.i386)

(defconstant +no-phys+ #xFFFFFFFFFFFFFFFF)

;; the access's kind (I386-XLATE's ACC): bit 0 a write, bit 2 an instruction fetch
(defconstant +acc-write+ 1)
(defconstant +acc-fetch+ 4)

(declaim (notinline i386-phys-read32 i386-phys-read64 i386-phys-write32))
(defun i386-phys-read32 (pa) (declare (type u64 pa)) (wmem-read 32 pa :le))
(defun i386-phys-read64 (pa) (declare (type u64 pa)) (wmem-read 64 pa :le))
(defun i386-phys-write32 (pa v) (declare (type u64 pa) (type u32 v)) (wmem-write 32 pa v :le) nil)

;;; ---- the TLB ---------------------------------------------------------------------------------

(defconstant +tlb-size+ 256)
(declaim (type (simple-array u32 (256)) *tlb-tag*)
         (type (simple-array u64 (256)) *tlb-frame*)
         (type (simple-array u8 (256)) *tlb-rights*)
         (type (simple-array u64 (4)) *pdpte*))
;; the tag: the linear page number + 1 (0: empty); the rights: bit 0 writable at every level, bit 1 user
;; at every level, bit 2 the page dirty already
(defparameter *tlb-tag* (make-array 256 :element-type 'u32 :initial-element 0))
(defparameter *tlb-frame* (make-array 256 :element-type 'u64 :initial-element 0))
(defparameter *tlb-rights* (make-array 256 :element-type 'u8 :initial-element 0))
;; PAE's PDPTE registers (5.4.1)
(defparameter *pdpte* (make-array 4 :element-type 'u64 :initial-element 0))

(defun i386-tlb-flush (cpu)
  "every translation forgotten; with PAE paging on, the PDPTEs loaded again from CR3"
  (declare (type i386 cpu))
  (dotimes (i +tlb-size+) (setf (aref *tlb-tag* i) 0))
  (when (and (logbitp 31 (i386-cr0 cpu)) (logbitp 5 (i386-cr4 cpu)))
    (let ((base (logand (i386-cr3 cpu) #xFFFFFFE0)))
      (declare (type u32 base))
      (dotimes (i 4)
        (let ((e (i386-phys-read64 (+ base (* 8 i)))))
          (declare (type u64 e))
          ;; a present PDPTE with a reserved bit set (2:1, 8:5, 63:36 of a 36-bit physical address
          ;; *(the width this description gives: MAXPHYADDR 36)*) is #GP(0)
          (when (and (logbitp 0 e) (/= (logand e #xFFFFFFF0000001E6) 0))
            (i386-raise cpu +v-gp+ 0))
          (setf (aref *pdpte* i) e)))))
  nil)

(defun i386-tlb-flush-page (cpu lin)
  "INVLPG: the translation of LIN's page forgotten"
  (declare (type i386 cpu) (type u32 lin) (ignorable cpu))
  (let ((i (logand (ash lin -12) (- +tlb-size+ 1))))
    (setf (aref *tlb-tag* i) 0))
  nil)

;;; ---- the walk ------------------------------------------------------------------------------

;; in I386-WALK: the entry E's R/W and U/S joined to those of the levels above (its locals RW and US)
(defmacro walk-rights (e)
  `(setq rw (logand rw (ldb (byte 1 1) ,e)) us (logand us (ldb (byte 1 2) ,e))))

(defun i386-page-fault (cpu lin bits)
  (declare (type i386 cpu) (type u32 lin bits))
  (when (= (i386-fault cpu) 0)
    (setf (i386-cr2 cpu) lin)
    (i386-raise cpu +v-pf+ bits))
  +no-phys+)

(defun i386-walk (cpu lin acc user)
  "the translation of LIN for an access ACC (USER 1 for a user-mode one), with the A and D flags set and the
   TLB filled -> the physical address, or +NO-PHYS+ with #PF raised"
  (declare (type i386 cpu) (type u32 lin acc user))
  (let* ((write (logand acc +acc-write+)) (wp (logbitp 16 (i386-cr0 cpu)))
         (code (logior write (ash user 2)))        ; the error code's W/R and U/S
         (rw 1) (us 1) (frame 0) (dirty 0))
    (declare (type u32 write code rw us dirty) (type u64 frame))
    (progn
      (if (logbitp 5 (i386-cr4 cpu))
          ;; PAE paging: PDPTE, PDE, PTE of 64 bits
          (let ((pdpte (aref *pdpte* (ldb (byte 2 30) lin))))
            (declare (type u64 pdpte))
            (unless (logbitp 0 pdpte) (return-from i386-walk (i386-page-fault cpu lin code)))
            (let* ((pdea (+ (logand pdpte #xFFFFFF000) (* 8 (ldb (byte 9 21) lin)))) (pde (i386-phys-read64 pdea)))
              (declare (type u64 pdea pde))
              (unless (logbitp 0 pde) (return-from i386-walk (i386-page-fault cpu lin code)))
              (when (/= (logand pde #xFFFFFFF000000000) 0)
                (return-from i386-walk (i386-page-fault cpu lin (logior code 9))))
              (walk-rights pde)
              (unless (logbitp 5 pde) (i386-phys-write32 pdea (logior (wrap 32 pde) #x20)))
              (if (logbitp 7 pde)
                  ;; a 2 MiB page: bits 20:13 reserved
                  (progn
                    (when (/= (logand pde #x1FE000) 0)
                      (return-from i386-walk (i386-page-fault cpu lin (logior code 9))))
                    (setq frame (+ (logand pde #xFFFE00000) (logand lin #x1FF000)))
                    (when (= write 1)
                      (unless (logbitp 6 pde) (i386-phys-write32 pdea (logior (wrap 32 pde) #x60))))
                    (setq dirty (logior write (ldb (byte 1 6) pde))))
                  (let* ((ptea (+ (logand pde #xFFFFFF000) (* 8 (ldb (byte 9 12) lin)))) (pte (i386-phys-read64 ptea)))
                    (declare (type u64 ptea pte))
                    (unless (logbitp 0 pte) (return-from i386-walk (i386-page-fault cpu lin code)))
                    (when (/= (logand pte #xFFFFFFF000000000) 0)
                      (return-from i386-walk (i386-page-fault cpu lin (logior code 9))))
                    (walk-rights pte)
                    (setq frame (logand pte #xFFFFFF000))
                    (unless (and (logbitp 5 pte) (or (= write 0) (logbitp 6 pte)))
                      (i386-phys-write32 ptea (logior (wrap 32 pte) #x20 (if (= write 1) #x40 0))))
                    (setq dirty (logior write (ldb (byte 1 6) pte)))))))
          ;; 32-bit paging: PDE, PTE of 32 bits
          (let* ((pdea (+ (logand (i386-cr3 cpu) #xFFFFF000) (* 4 (ldb (byte 10 22) lin)))) (pde (i386-phys-read32 pdea)))
            (declare (type u64 pdea) (type u32 pde))
            (unless (logbitp 0 pde) (return-from i386-walk (i386-page-fault cpu lin code)))
            (walk-rights pde)
            (unless (logbitp 5 pde) (i386-phys-write32 pdea (logior pde #x20)))
            (if (and (logbitp 7 pde) (logbitp 4 (i386-cr4 cpu)))
                ;; a 4 MiB page: bit 21 reserved; 20:13 the PSE-36 bits, taken as 0 (the header)
                (progn
                  (when (logbitp 21 pde)
                    (return-from i386-walk (i386-page-fault cpu lin (logior code 9))))
                  (setq frame (+ (logand pde #xFFC00000) (logand lin #x3FF000)))
                  (when (and (= write 1) (not (logbitp 6 pde))) (i386-phys-write32 pdea (logior pde #x60)))
                  (setq dirty (logior write (ldb (byte 1 6) pde))))
                (let* ((ptea (+ (logand pde #xFFFFF000) (* 4 (ldb (byte 10 12) lin)))) (pte (i386-phys-read32 ptea)))
                  (declare (type u64 ptea) (type u32 pte))
                  (unless (logbitp 0 pte) (return-from i386-walk (i386-page-fault cpu lin code)))
                  (walk-rights pte)
                  (setq frame (logand pte #xFFFFF000))
                  (unless (and (logbitp 5 pte) (or (= write 0) (logbitp 6 pte)))
                    (i386-phys-write32 ptea (logior pte #x20 (if (= write 1) #x40 0))))
                  (setq dirty (logior write (ldb (byte 1 6) pte))))))))
    ;; the access rights (5.6.1); a fault here is a protection one (P set)
    (when (or (and (= user 1) (= us 0))
              (and (= write 1) (= rw 0) (or (= user 1) wp)))
      (return-from i386-walk (i386-page-fault cpu lin (logior code 1))))
    (let ((i (logand (ash lin -12) (- +tlb-size+ 1))))
      (setf (aref *tlb-tag* i) (+ (ash lin -12) 1) (aref *tlb-frame* i) frame
            (aref *tlb-rights* i) (logior rw (ash us 1) (ash dirty 2))))
    (+ frame (logand lin #xFFF))))

(defun i386-xlate (cpu lin acc)
  "linear address LIN for an access ACC (+ACC-WRITE+, +ACC-FETCH+) -> its physical address, or +NO-PHYS+
   with #PF raised"
  (declare (type i386 cpu) (type u32 lin acc))
  (if (not (logbitp 31 (i386-cr0 cpu)))
      lin
      (let* ((i (logand (ash lin -12) (- +tlb-size+ 1)))
             (user (if (and (= (i386-sysacc cpu) 0) (= (i386-cpl cpu) 3)) 1 0))
             (r (aref *tlb-rights* i)))
        (declare (type u32 i user r))
        (if (and (= (aref *tlb-tag* i) (+ (ash lin -12) 1))
                 (or (= user 0) (logbitp 1 r))
                 (or (= (logand acc +acc-write+) 0)
                     (and (logbitp 2 r) (or (logbitp 0 r) (and (= user 0) (not (logbitp 16 (i386-cr0 cpu))))))))
            (+ (aref *tlb-frame* i) (logand lin #xFFF))
            (i386-walk cpu lin acc user)))))
