;;;; framet.lisp - src/lib/cfi.lisp and src/isa/x86/frame.lisp on a module of ours, or on the ELF an argument names.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Evaluated (x86_frame) and lowered (lower_x86_frame); both print the same. With no argument: the module
;;;; tests/isa/x86/frame.s, assembled and linked by FreeBSD clang and ld.lld 19.1.7 (cc -c frame.s; ld.lld
;;;; --eh-frame-hdr -e leaf_push frame.o), its first 892 bytes (its headers and both PT_LOAD segments). Its
;;;; functions, each with the CFI the assembler wrote from its directives:
;;;;   leaf_push    push rbx, push r12 ... pop r12, pop rbx: a private leaf; both saves restored unchanged
;;;;   leaf_spill   sub rsp, 24; two spills and their reloads; add rsp, 24: a private leaf
;;;;   leaf_fp      push rbp, mov rbp, rsp, a slot at [rbp - 8], pop rbp: a private leaf, its CFA on RBP
;;;;   leaf_red     two slots of the red zone: a private leaf with no frame in its rows
;;;;   leaf_escape  a local's address (lea rax, [rsp + 8]) stored through rdx: it keeps its frame (escape)
;;;;   nonleaf      calls leaf_push: not a leaf (call)
;;;;   with_eh      a call site whose landing pad (a cleanup) is cold: 7 instructions, 18 bytes only it reaches
;;;; Each value printed was checked against llvm-dwarfdump 19.1.7 --eh-frame and llvm-objdump -d of the same
;;;; file (rows, saved registers, ranges, the LSDA's call site and pad).
;;;;
;;;; With an argument (lower_x86_frame's binary, by hand: docs/rec.md, "Frames from .eh_frame"): that ELF64
;;;; little-endian file's PT_LOAD segments at their addresses (at +16 MiB when its first is at 0, the PS4's and
;;;; the PS5's executables), its PT_GNU_EH_FRAME read, and only the totals printed: no address and nothing of
;;;; the module's own.

(in-package :isa.x86)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun ft-hex (s)
    (loop for i from 0 below (length s) by 2 collect (parse-integer s :start i :end (+ i 2) :radix 16))))

(defmacro ft-bytes (&rest parts)
  (let ((hex (apply #'concatenate 'string parts)))
    `(make-array ,(floor (length hex) 2) :element-type '(unsigned-byte 8) :initial-contents ',(ft-hex hex))))

(declaim (type (simple-array (unsigned-byte 8) (892)) *ft-module*))
(defparameter *ft-module* (ft-bytes
    "7f454c4602010109000000000000000002003e0001000000b012200000000000400000000000000088050000000000000000000040003800"
    "0500400009000700060000000400000040000000000000004000200000000000400020000000000018010000000000001801000000000000"
    "08000000000000000100000004000000000000000000000000002000000000000000200000000000ac02000000000000ac02000000000000"
    "00100000000000000100000005000000b002000000000000b012200000000000b012200000000000cc00000000000000cc00000000000000"
    "001000000000000050e574640400000060010000000000006001200000000000600120000000000044000000000000004400000000000000"
    "040000000000000051e574640600000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
    "0000000000000000ffff010401050800011b033b440000000700000050110000600000007011000084000000901100009c000000b0110000"
    "bc000000d0110000d0000000f0110000e80000000012000024010000000000001400000000000000017a5200017810011b0c070890010000"
    "200000001c000000e81000001500000000410e108302420e188c03500e10410e080000001400000040000000e41000001d00000000440e20"
    "580e08001c00000058000000ec1000001200000000410e108602430d064d0c07080000001000000078000000ec1000001500000000000000"
    "140000008c000000f81000001b00000000440e20560e080018000000a4000000001100000e00000000410e1083024c0e080000001c000000"
    "00000000017a504c520001781007037a1320001b1b0c0708900100002000000024000000d41000001a00000004c3feffff410e108302460e"
    "08410e10510e080000000000000000005341544889fb4c8d243e4889d8490fafc4415c5bc3662e0f1f840000000000904883ec1848897c24"
    "084889742410488b44240848034424104883c418c30f1f00554889e548897df8488b45f84883c0015dc3662e0f1f8400000000000f1f4000"
    "48897c24f848897424f0488b4424f8482b4424f0c3662e0f1f840000000000904883ec1848897c2408488d442408488902488b4424084883"
    "c418c30f1f440000534889fbe857ffffff4801d85bc3669053e84affffff5bc34889c3b8ffffffff4885db740383c0025bc30f0b"))

(defconstant +ft-file+ #x64000000 "the file, in the staging area past what it allocates")
(defconstant +pt-gnu-eh-frame+ #x6474E550)

(declaim (type u32 *ft-hdr*) (type u8 *ft-verbose*))
(defparameter *ft-hdr* 0 "the .eh_frame_hdr's address once loaded")
(defparameter *ft-verbose* 1 "1: a line a function (our module); 0: the totals only (an argument's)")

(defun ft-le64 (ea)
  (declare (type u32 ea))
  (logior (lib:le32 ea) (ash (lib:le32 (wrap 32 (+ ea 4))) 32)))

(defun ft-load (size)
  "the ELF64 file of SIZE bytes at +FT-FILE+: its PT_LOAD segments copied to their addresses -> T when it
   has a PT_GNU_EH_FRAME (*FT-HDR*)"
  (declare (type u32 size))
  (let* ((f +ft-file+) (phoff (wrap 32 (ft-le64 (+ f 32)))) (phnum (lib:le16 (+ f 56))) (base 0) (first 1))
    (declare (type u32 phoff base) (type u16 phnum) (type u8 first))
    (setq *ft-hdr* 0)
    (dotimes (i phnum)
      (let* ((ph (wrap 32 (+ f phoff (* i 56)))) (type (lib:le32 ph)) (off (wrap 32 (ft-le64 (+ ph 8))))
             (va (wrap 32 (ft-le64 (+ ph 16)))) (fsz (wrap 32 (ft-le64 (+ ph 32)))) (msz (wrap 32 (ft-le64 (+ ph 40)))))
        (declare (type u32 ph type off va fsz msz))
        (when (and (= type 1) (= first 1)) (setq first 0 base (if (< va #x100000) #x1000000 0)))
        (when (and (= type 1) (<= (+ off fsz) size))
          (dotimes (k msz)
            (mem-write 8 (wrap 32 (+ base va k)) (if (< k fsz) (mem-read 8 (wrap 32 (+ f off k))) 0))))
        (when (= type +pt-gnu-eh-frame+) (setq *ft-hdr* (wrap 32 (+ base va))))))
    (/= *ft-hdr* 0)))

(defmacro ft-say (&rest items)
  `(progn ,@(mapcar (lambda (i) (cond ((stringp i) `(host-write-string ,i))
                                      ((eq (car i) :hex) `(host-write-hex ,(second i) ,(third i)))
                                      (t `(host-write-dec ,(second i)))))
                    items)
          (host-newline)))

(defun ft-why-name (w)
  (declare (type u8 w))
  (case w
    (0 (host-write-string "private leaf")) (1 (host-write-string "call")) (2 (host-write-string "jump out"))
    (3 (host-write-string "escape")) (4 (host-write-string "slot not known")) (5 (host-write-string "return address"))
    (6 (host-write-string "stack switch")) (7 (host-write-string "undecoded")) (8 (host-write-string "too big"))
    (9 (host-write-string "CFA expression")) (otherwise (host-write-string "?")))
  nil)

(declaim (type (simple-array u32 (#.+fr-whys+)) *ft-why-n*)
         (type u32 *ft-fdes* *ft-bad* *ft-order* *ft-start* *ft-odd* *ft-q-insns* *ft-q-bytes* *ft-nil* *ft-nil-bytes*
               *ft-moves* *ft-stores* *ft-loads* *ft-frameless* *ft-with-nil* *ft-all-insns* *ft-all-bytes* *ft-lsda*
               *ft-pads* *ft-cold-insns* *ft-cold-bytes* *ft-unsplit* *ft-cold-fns* *ft-lsda-bytes*
               *ft-mem* *ft-sp* *ft-fp*))
(defparameter *ft-why-n* (make-array +fr-whys+ :element-type 'u32 :initial-element 0))
(defparameter *ft-fdes* 0)
(defparameter *ft-bad* 0)
(defparameter *ft-order* 0)
(defparameter *ft-start* 0)
(defparameter *ft-odd* 0)
(defparameter *ft-q-insns* 0)
(defparameter *ft-q-bytes* 0)
(defparameter *ft-nil* 0)
(defparameter *ft-nil-bytes* 0)
(defparameter *ft-moves* 0)
(defparameter *ft-stores* 0)
(defparameter *ft-loads* 0)
(defparameter *ft-frameless* 0)
(defparameter *ft-with-nil* 0)
(defparameter *ft-all-insns* 0)
(defparameter *ft-all-bytes* 0)
(defparameter *ft-lsda* 0)
(defparameter *ft-lsda-bytes* 0)
(defparameter *ft-pads* 0)
(defparameter *ft-cold-insns* 0)
(defparameter *ft-cold-bytes* 0)
(defparameter *ft-unsplit* 0)
(defparameter *ft-cold-fns* 0)
(defparameter *ft-mem* 0)
(defparameter *ft-sp* 0)
(defparameter *ft-fp* 0)

(defun ft-function (i)
  "FDE I of the header's table: read, its rows, scanned; its LSDA's cold code"
  (declare (type u32 i))
  (let* ((fde (lib:cfi-hdr-fde i)) (start lib:*cfi-fn*) (r (lib:cfi-fde fde)))
    (declare (type u32 fde start) (type s32 r))
    (cond
      ((/= r lib:fmt-ok) (setq *ft-bad* (+ *ft-bad* 1)))
      ((/= (lib:cfi-rows) lib:fmt-ok) (setq *ft-bad* (+ *ft-bad* 1)))
      (t
       (when (/= start lib:*cfi-lo*) (setq *ft-start* (+ *ft-start* 1)))
       (when (/= lib:*cfi-odd* 0) (setq *ft-odd* (+ *ft-odd* 1)))
       (let ((w (x86-frame-scan)))
         (declare (type u8 w))
         (setf (aref *ft-why-n* w) (+ (aref *ft-why-n* w) 1))
         (setq *ft-all-insns* (+ *ft-all-insns* *fr-insns*) *ft-all-bytes* (+ *ft-all-bytes* *fr-bytes*)
               *ft-mem* (+ *ft-mem* *fr-mem*) *ft-sp* (+ *ft-sp* *fr-sp-acc*) *ft-fp* (+ *ft-fp* *fr-fp-acc*))
         (when (= w 0)
           (setq *ft-q-insns* (+ *ft-q-insns* *fr-insns*) *ft-q-bytes* (+ *ft-q-bytes* *fr-bytes*)
                 *ft-nil* (+ *ft-nil* *fr-nil*) *ft-nil-bytes* (+ *ft-nil-bytes* *fr-nil-bytes*)
                 *ft-moves* (+ *ft-moves* *fr-moves*) *ft-stores* (+ *ft-stores* *fr-stores*)
                 *ft-loads* (+ *ft-loads* *fr-loads*))
           (if (and (= *fr-stores* 0) (= *fr-loads* 0) (= *fr-nil* 0))
               (setq *ft-frameless* (+ *ft-frameless* 1))
               (when (> *fr-nil* 0) (setq *ft-with-nil* (+ *ft-with-nil* 1)))))
         (when (= *ft-verbose* 1)
           (host-write-string "fn ") (host-write-dec i) (host-write-string ": ")
           (host-write-hex lib:*cfi-lo* 8) (host-write-string "-") (host-write-hex lib:*cfi-hi* 8)
           (host-write-string " rows ") (host-write-dec lib:*cfi-nrows*)
           (host-write-string " frame ") (host-write-dec lib:*cfi-max-off*)
           (host-write-string " saved")
           (dotimes (k 32)
             (when (logbitp k lib:*cfi-saved*)
               (host-write-string " r") (host-write-dec k) (host-write-string "@") (host-write-dec (aref lib:*cfi-save-off* k))))
           (host-newline)
           (host-write-string "  ") (ft-why-name w)
           (host-write-string ": ") (host-write-dec *fr-insns*) (host-write-string " insns ")
           (host-write-dec *fr-bytes*) (host-write-string " bytes, stores ") (host-write-dec *fr-stores*)
           (host-write-string " loads ") (host-write-dec *fr-loads*) (host-write-string ", no effect ")
           (host-write-dec *fr-nil*) (host-write-string " (") (host-write-dec *fr-nil-bytes*)
           (host-write-string " bytes), moves ") (host-write-dec *fr-moves*)
           (host-write-string ", traps ") (host-write-dec *fr-traps*)
           (host-newline)))
       (when (/= lib:*cfi-lsda* 0)
         (setq *ft-lsda* (+ *ft-lsda* 1) *ft-lsda-bytes* (+ *ft-lsda-bytes* *fr-bytes*))
         (if (x86-frame-cold)
             (progn
               (setq *ft-pads* (+ *ft-pads* *fr-pads*) *ft-cold-insns* (+ *ft-cold-insns* *fr-cold-insns*)
                     *ft-cold-bytes* (+ *ft-cold-bytes* *fr-cold-bytes*))
               (when (> *fr-cold-bytes* 0) (setq *ft-cold-fns* (+ *ft-cold-fns* 1))))
             (setq *ft-unsplit* (+ *ft-unsplit* 1)))
         (when (= *ft-verbose* 1)
           (lib:cfi-lsda-open lib:*cfi-lsda*)
           (let ((a lib:*lsda-cs*))
             (declare (type u32 a))
             (loop while (< a lib:*lsda-cs-end*) do
               (setq a (lib:cfi-call-site a))
               (host-write-string "  call site ") (host-write-hex lib:*lsda-start* 8) (host-write-string "-")
               (host-write-hex lib:*lsda-end* 8) (host-write-string " pad ") (host-write-hex lib:*lsda-pad* 8)
               (host-write-string " action ") (host-write-dec lib:*lsda-action*) (host-newline)))
           (host-write-string "  pads ") (host-write-dec *fr-pads*) (host-write-string ", cold ")
           (host-write-dec *fr-cold-insns*) (host-write-string " insns ") (host-write-dec *fr-cold-bytes*)
           (host-write-string " bytes") (host-newline)))))))

(defun ft-run ()
  (let ((r (lib:cfi-hdr-open *ft-hdr*)) (prev 0))
    (declare (type s32 r) (type u32 prev))
    (dotimes (w +fr-whys+) (setf (aref *ft-why-n* w) 0))
    (setq *ft-bad* 0 *ft-order* 0 *ft-start* 0 *ft-odd* 0 *ft-q-insns* 0 *ft-q-bytes* 0 *ft-nil* 0 *ft-nil-bytes* 0
          *ft-moves* 0 *ft-stores* 0 *ft-loads* 0 *ft-frameless* 0 *ft-with-nil* 0 *ft-all-insns* 0 *ft-all-bytes* 0
          *ft-lsda* 0 *ft-lsda-bytes* 0 *ft-pads* 0 *ft-cold-insns* 0 *ft-cold-bytes* 0 *ft-unsplit* 0 *ft-cold-fns* 0
          *ft-mem* 0 *ft-sp* 0 *ft-fp* 0)
    (if (/= r lib:fmt-ok)
        (ft-say "eh_frame_hdr refused: " (:dec r))
        (progn
          (setq *ft-fdes* lib:*cfi-fde-count*)
          (dotimes (i lib:*cfi-fde-count*)
            (lib:cfi-hdr-fde i)
            (when (and (> i 0) (<= lib:*cfi-fn* prev)) (setq *ft-order* (+ *ft-order* 1)))
            (setq prev lib:*cfi-fn*)
            (ft-function i))
          (ft-say "functions with an FDE: " (:dec *ft-fdes*) ", refused " (:dec *ft-bad*) ", table out of order "
                  (:dec *ft-order*) ", start not the FDE's " (:dec *ft-start*) ", rules past the summary " (:dec *ft-odd*))
          (ft-say "instructions: " (:dec *ft-all-insns*) " (" (:dec *ft-all-bytes*) " bytes)")
          (ft-say "memory accesses: " (:dec *ft-mem*) ", at a fixed offset from RSP " (:dec *ft-sp*)
                  ", from the frame register " (:dec *ft-fp*))
          (dotimes (w +fr-whys+)
            (host-write-string "  ") (ft-why-name w) (host-write-string ": ") (host-write-dec (aref *ft-why-n* w))
            (host-newline))
          (ft-say "private leaves: " (:dec (aref *ft-why-n* 0)) ", " (:dec *ft-q-insns*) " insns (" (:dec *ft-q-bytes*)
                  " bytes); with nothing in a frame " (:dec *ft-frameless*) ", with an effect to drop " (:dec *ft-with-nil*))
          (ft-say "  frame stores " (:dec *ft-stores*) ", loads " (:dec *ft-loads*) "; no net effect "
                  (:dec *ft-nil*) " insns (" (:dec *ft-nil-bytes*) " bytes), loads that become moves " (:dec *ft-moves*))
          (ft-say "with an LSDA: " (:dec *ft-lsda*) " (" (:dec *ft-lsda-bytes*) " bytes), landing pads " (:dec *ft-pads*)
                  ", with cold code " (:dec *ft-cold-fns*) ", cold " (:dec *ft-cold-insns*) " insns ("
                  (:dec *ft-cold-bytes*) " bytes), not split " (:dec *ft-unsplit*))))))

(define-entry main "main" ()
  (lib:stage-reset)
  (let ((name (lib:stage-alloc 4096)))
    (declare (type u32 name))
    (if (< (lib:host-arg 0 name 4000) 0)
        (progn
          (dotimes (i 892) (mem-write 8 (+ +ft-file+ i) (aref *ft-module* i)))
          (if (ft-load 892) (ft-run) (ft-say "no PT_GNU_EH_FRAME")))
        (progn
          (setq *ft-verbose* 0)
          (lib:stage-reset)
          (lib:arg-file-load (size 0 +ft-file+ 64 #xB000000) "framet" "the ELF file"
            (if (ft-load (wrap 32 size)) (ft-run) (ft-say "no PT_GNU_EH_FRAME")))))
    nil))

#+ctil (main)
