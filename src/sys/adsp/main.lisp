;;;; main.lisp - a Snapdragon DSP (aDSP or cDSP): Hexagon threads from reset, an ELF32 image, semihosting.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The machines XSPE_MACHINE=adsp and cdsp share this file; each one's
;;;; params.lisp (loaded before it, after pkg.lisp) gives its facts.
;;;; kit [options] IMAGE. The SoC is the
;;;; QCS6490 (README.md): Linux's device tree [DTS-QCS6490] places the aDSP's
;;;; firmware at 0x86100000 (40 MiB, qcs6490-rb3gen2.dts) and its control at
;;;; 0x03700000; QEMU [QEMUHEX] models the same SoC's cDSP (qcs6490-cdsp: a
;;;; V68, six threads, a JTLB of 128 entries, the DDR from 0x80000000), not
;;;; its aDSP. Here: the build's first Hexagon model (v68), thread 0 in
;;;; system mode from reset (Monitor, SSR.EX; sys.lisp reset-sys), pc the
;;;; image's entry, every address plain memory.
;;;;
;;;; IMAGE is an ELF32 file for EM_QDSP6 (164), little-endian: each PT_LOAD
;;;; segment at its physical address (QEMU's -kernel does the same). A
;;;; trap0(#0) is a semihosting call ([QEMUHEX] hexswi.c, the ARM-compatible
;;;; numbers of semihosting/arm-compat-semi.c): r0 the call, r1 its
;;;; argument; SYS_WRITEC (3), SYS_WRITE0 (4) and SYS_WRITE (5, to
;;;; descriptors 1 and 2) to the console, SYS_EXIT_EXTENDED (0x20) and
;;;; Hexagon's EXCEPTION (0x18, the status in r2) end the run. As in QEMU,
;;;; the trap is delivered after the call (pc EVB + 0x20, SSR.CAUSE 0).
;;;;
;;;; Refused, said and stopped as a fault: another semihosting call, start(),
;;;; resume() or nmi() of another thread (one thread only), an instruction
;;;; the description refuses (hex-refused). The run ends without a fault when
;;;; the thread waits with nothing to wake it (no interrupt source yet),
;;;; stops, or jumps to itself.

(in-package :sys.qdsp.main)

(declaim (type u32 *opt-regs*))
(defparameter *opt-regs* 0)

(define-machine-options "IMAGE: an ELF32 program for Hexagon (EM_QDSP6)"
  (:flag "--regs" *opt-regs* "at the end: R0-R31, the pc, SSR and ELR"))

(defconstant +stage+ #x10000000)          ; the image's bytes, below the DDR
(defconstant +stage-room+ #x08000000)
(defconstant +path+ #x1000)
(defconstant +path-room+ #xF000)
(defconstant +slice+ 100000)              ; packets of a "frame"
(defconstant +em-qdsp6+ 164)

;; the build's model: the first of XSPE_HEXAGON_MODELS
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun model-fn (suffix) (isa.hexagon::hex-sym (first (hexagon-models)) suffix)))
(defmacro hx (name &rest args) `(,(model-fn name) ,@args))

(defvar *cpu* (make-hexagon))
(declaim (type hexagon *cpu*) (type u64 *dsp-packets* *dsp-slices*) (type u32 *dsp-status*))
(defparameter *dsp-packets* 0)
(defparameter *dsp-slices* 0)
(defparameter *dsp-status* 0)             ; the exit status a semihosting exit gives

(define-state :packages (:sys.qdsp.main))

(defun apply-options ()
  (setq *fmt-verbose* (min *opt-log* 3) *opt-no-gpu* 1))

;; the virtual clock: 1000 packets a microsecond (nominal)
(define-machine-counters :frames *dsp-slices* :insns *dsp-packets* :clock (floor *dsp-packets* 1000)
                         :loaded ((apply-options)))
(defun machine-peek (address) (declare (type u32 address)) (mem-read 32 address :le))

;; le16, le32: lib's little-endian reads (src/lib/util.lisp)

;;; ---- loading ---------------------------------------------------------------------------

(defun load-elf (size)
  "the ELF32 image of SIZE bytes at +stage+, its segments at their physical addresses -> a fmt- status"
  (declare (type u32 size))
  (cond
    ((or (< size 52) (/= (le32 +stage+) #x464C457F)) (say 0 "dsp: the image is no ELF") fmt-e-format)
    ((or (/= (mem-read 8 (+ +stage+ 4)) 1) (/= (mem-read 8 (+ +stage+ 5)) 1) (/= (le16 (+ +stage+ 18)) +em-qdsp6+))
     (say 0 "dsp: the image is not a little-endian ELF32 for Hexagon (EM_QDSP6)") fmt-e-unsupported)
    (t
     (let ((phoff (le32 (+ +stage+ 28))) (phent (le16 (+ +stage+ 42))) (phnum (le16 (+ +stage+ 44))) (r fmt-ok))
       (declare (type u32 phoff phent phnum) (type s32 r))
       (dotimes (i phnum)
         (let ((ph (+ +stage+ phoff (* i phent))))
           (when (and (= r fmt-ok) (= (le32 ph) 1) (/= (le32 (+ ph 20)) 0))
             (let ((off (le32 (+ ph 4))) (pa (le32 (+ ph 12))) (filesz (le32 (+ ph 16))) (memsz (le32 (+ ph 20))))
               (declare (type u32 off pa filesz memsz))
               (if (or (> (+ off filesz) size) (> filesz memsz) (> (+ pa memsz) #x100000000)
                       (and (< pa (+ +stage+ +stage-room+)) (> (+ pa memsz) +stage+)))
                   (progn (say 0 "dsp: segment " (udec i) " is outside the image or over its staging area")
                          (setq r fmt-e-format))
                   (progn
                     (guest-move pa (+ +stage+ off) filesz)
                     (guest-zero (+ pa filesz) (- memsz filesz))
                     (say 1 "dsp: segment at " (hex pa 8) " size " (hex memsz 8))))))))
       r))))

(defun machine-boot ()
  (apply-options)
  (let* ((n (host-arg *opt-image* +path+ +path-room+))
         (h (if (or (<= n 0) (>= n +path-room+)) -1 (host-file-open +path+ (wrap 32 n)))))
    (declare (type s32 h))
    (if (< h 0)
        (progn (say 0 "dsp: the image does not open") fmt-e-io)
        (let ((size (host-file-size h)))
          (if (or (< size 0) (> size +stage-room+) (/= (host-file-read h 0 +stage+ (wrap 32 size)) size))
              (progn (host-file-close h) (say 0 "dsp: the image does not read whole") fmt-e-io)
              (progn
                (host-file-close h)
                (let ((r (load-elf (wrap 32 size))))
                  (when (= r fmt-ok)
                    (let ((cpu *cpu*) (entry (le32 (+ +stage+ 24))))
                      (hx reset-sys cpu 0 entry)
                      (setf (hex-semi cpu) 1)
                      (say 1 "dsp: thread 0 from " (hex entry 8))))
                  r)))))))

;;; ---- semihosting -------------------------------------------------------------------------

(defun va-byte (cpu va)
  "the byte at VA through the TLB (sys.lisp xlate); a fault stops the run"
  (declare (type hexagon cpu) (type u32 va))
  (let ((pa (hx xlate cpu va 0)))
    (mem-read 8 pa)))

(defun va-word (cpu va)
  (declare (type hexagon cpu) (type u32 va))
  (logior (va-byte cpu va) (ash (va-byte cpu (+ va 1)) 8) (ash (va-byte cpu (+ va 2)) 16) (ash (va-byte cpu (+ va 3)) 24)))

(defun semihost (cpu)
  "the semihosting call of trap0(#0) -> +run-go+, +run-exit+ or +run-fault+"
  (declare (type hexagon cpu))
  (let ((op (aref (hex-r cpu) 0)) (arg (aref (hex-r cpu) 1)))
    (setf (hex-exc cpu) 0)
    (cond
      ((= op 3) (host-write-char (va-byte cpu arg)) +run-go+)
      ((= op 4)
       (let ((a arg))
         (declare (type u32 a))
         (loop (let ((c (va-byte cpu a))) (when (= c 0) (return)) (host-write-char c)) (setq a (wrap 32 (+ a 1)))))
       +run-go+)
      ((= op 5)
       (let ((fd (va-word cpu arg)) (buf (va-word cpu (+ arg 4))) (len (va-word cpu (+ arg 8))))
         (declare (type u32 fd buf len))
         (if (or (= fd 1) (= fd 2))
             (progn (dotimes (i len) (host-write-char (va-byte cpu (wrap 32 (+ buf i)))))
                    (setf (aref (hex-r cpu) 0) 0)
                    +run-go+)
             (progn (say 0 "dsp: SYS_WRITE to descriptor " (udec fd) ": only 1 and 2 are described") +run-fault+))))
      ((= op #x18) (setq *dsp-status* (aref (hex-r cpu) 2)) +run-exit+)
      ((= op #x20) (setq *dsp-status* (va-word cpu (+ arg 4))) +run-exit+)
      (t (say 0 "dsp: semihosting call " (hex op 8) " at pc " (hex (hex-pc cpu) 8) " is not described") +run-fault+))))

;;; ---- the run ------------------------------------------------------------------------------

(defun machine-run (until)
  (declare (type u64 until) (ignorable until))
  (let* ((cpu *cpu*) (k (hx run cpu +slice+)) (st (hex-stop cpu)))
    (setq *dsp-packets* (+ *dsp-packets* k) *dsp-slices* (+ *dsp-slices* 1))
    (cond
      ((/= (logior (logandc2 (hex-startmask cpu) 1) (logandc2 (hex-resumemask cpu) 1) (hex-nmimask cpu)) 0)
       (say 0 "dsp: start, resume or nmi of another thread (start " (hex (hex-startmask cpu) 2) " resume "
            (hex (hex-resumemask cpu) 2) " nmi " (hex (hex-nmimask cpu) 2) "): one thread only yet")
       +run-fault+)
      ((= st 0) +run-go+)
      ;; trap0 with SSR.EX set is a double exception: no call (QEMU's order)
      ((and (= st 6) (logbitp 17 (aref (hex-s cpu) 6)))
       (setf (hex-stop cpu) 0)
       (hx deliver cpu)
       +run-go+)
      ((= st 6)
       (let ((r (semihost cpu)))
         (when (= r +run-go+)
           ;; then the trap as QEMU delivers it: cause 0, ELR the next packet
           (setf (hex-exc cpu) +exc-trap0+ (hex-trapno cpu) 0 (hex-stop cpu) 0)
           (hx deliver cpu))
         r))
      ((= st 1) (say 1 "dsp: thread 0 jumps to itself at " (hex (hex-pc cpu) 8)) +run-exit+)
      ((= st 4) (say 1 "dsp: thread 0 waits, and no interrupt source is modelled yet") +run-exit+)
      ((= st 5) (say 1 "dsp: thread 0 stopped") +run-exit+)
      ((= st 3)
       (say 0 "dsp: refused at pc " (hex (hex-pc cpu) 8) ": what " (udec (hex-refused cpu))
            " (src/isa/hexagon/state.lisp, +refused-...+)")
       +run-fault+)
      (t (say 0 "dsp: stop " (udec st) " exc " (hex (hex-exc cpu) 4) " at pc " (hex (hex-pc cpu) 8)) +run-fault+))))

(defun machine-exit-status () *dsp-status*)

(defun machine-state-check (r)
  (declare (type (signed-byte 32) r))
  r)

(defun machine-status ()
  (say 0 "ok frame " (udec *dsp-slices*) " packets " (udec *dsp-packets*) " pc " (hex (hex-pc *cpu*) 8)))

(defun machine-summary (real-us)
  (declare (type u64 real-us) (ignorable real-us))
  (say 1 "run: packets " (udec *dsp-packets*))
  (when (= *opt-regs* 1)
    (let ((cpu *cpu*))
      (dotimes (i 32)
        (host-write-string "r") (host-write-udec i) (host-write-string " ")
        (host-write-udec (aref (hex-r cpu) i)) (host-newline))
      (host-write-string "pc ") (host-write-udec (hex-pc cpu)) (host-newline)
      (host-write-string "ssr ") (host-write-udec (aref (hex-s cpu) 6)) (host-newline)
      (host-write-string "elr ") (host-write-udec (aref (hex-s cpu) 3)) (host-newline))))

(define-machine-entry)
