;;;; dtc.lisp - xdtc: a devicetree compiler and decompiler, dts to dtb, dtb to dts, dtb to dtb, over LIB.FDT.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; xdtc [options] FILE takes dtc 1.7.1's options ([DTC171-MANUAL] I.3) that change the result:
;;;;   -I dts|dtb    the input's form (else: dtb when the file starts with the blob's magic, else dts)
;;;;   -O dts|dtb    the output's form (else: from -o's .dts or .dtb/.dtbo, else the other form than the input's)
;;;;   -o FILE       the output file (else stdout; - is stdout)
;;;;   -V 16|17      the blob's version          -p N   bytes of padding after the blob's blocks
;;;;   -S N          the blob's least size       -a N   the blob's size a multiple of N (a power of 2)
;;;;   -R N          N empty reservations more   -b N   boot_cpuid_phys
;;;;   -H epapr|legacy|both   the phandle properties a referenced node gets
;;;;   -@            __symbols__                 -L     __fixups__ and __local_fixups__ (on for /plugin/)
;;;;   -i DIR        a folder /include/ looks in -q     no warnings
;;;; and refuses the others by name. Messages go to stderr; the status is 0, 1 for an error, 2 for a usage error.

(in-package :fdt-tools)

(defun dtc-usage ()
  (host-write-string "usage: xdtc [-I dts|dtb] [-O dts|dtb] [-o FILE] [-V 16|17] [-p N] [-S N] [-a N] [-R N] [-b N]")
  (host-newline)
  (host-write-string "            [-H epapr|legacy|both] [-@] [-L] [-i DIR] [-q] FILE") (host-newline)
  2)

(defmacro dtc-bad (&rest say)
  `(progn (host-write-string "xdtc: ") ,@(mapcar (lambda (i) (if (stringp i) `(host-write-string ,i) i)) say)
          (host-newline) (return-from dtc-run 2)))

(defun name-ends (ea len s0 s1 s2 s3 n)
  "T when the LEN bytes at EA end with the N (at most 4) bytes S0.."
  (declare (type u32 ea len n) (type u8 s0 s1 s2 s3))
  (and (>= len n)
       (dotimes (k n t)
         (let ((want (case k (0 s0) (1 s1) (2 s2) (t s3))))
           (declare (type u8 want))
           (unless (= (mem-read 8 (+ ea (- len n) k)) want) (return nil))))))

(defun dtc-run ()
  "-> the process's status"
  (stage-reset)
  (unless (fdt-init #x4000000 #x4000000) (return-from dtc-run 1))
  (args-options-first "-I" "-O" "-o" "-V" "-p" "-S" "-a" "-R" "-b" "-H" "-i")
  (let ((in-form 0) (out-form 0) (out-ea 0) (out-len 0) (input 0) (have-input 0) (boot 0) (have-boot 0)
        (n (arg-count)) (i 0))
    (declare (type u8 in-form out-form have-input have-boot) (type u32 out-ea out-len input boot n i))
    (setq *fdt-version* 17 *fdt-pad* 0 *fdt-align* 0 *fdt-min-size* 0 *fdt-rsv-extra* 0)
    (loop while (< i n) do
      (let ((has-value (or (arg= i "-I") (arg= i "-O") (arg= i "-o") (arg= i "-V") (arg= i "-p") (arg= i "-S")
                           (arg= i "-a") (arg= i "-R") (arg= i "-b") (arg= i "-H") (arg= i "-i"))))
        (when (and has-value (>= (+ i 1) n))
          (dtc-bad "the option " (say-arg i) " needs a value"))
        (cond
          ((arg= i "-I")
           (setq in-form (cond ((arg= (+ i 1) "dts") 1) ((arg= (+ i 1) "dtb") 2) (t 0)))
           (when (= in-form 0) (dtc-bad "-I takes dts or dtb, not " (say-arg (+ i 1)))))
          ((arg= i "-O")
           (setq out-form (cond ((arg= (+ i 1) "dts") 1) ((arg= (+ i 1) "dtb") 2) (t 0)))
           (when (= out-form 0) (dtc-bad "-O takes dts or dtb, not " (say-arg (+ i 1)))))
          ((arg= i "-o") (setq out-ea (arg-copy (+ i 1)) out-len *arg-len*))
          ((arg= i "-H")
           (setq *fdt-phandle-style* (cond ((arg= (+ i 1) "epapr") 0) ((arg= (+ i 1) "legacy") 1)
                                           ((arg= (+ i 1) "both") 2) (t 9)))
           (when (= *fdt-phandle-style* 9) (dtc-bad "-H takes epapr, legacy or both")))
          ((arg= i "-i")
           (let ((d (arg-copy (+ i 1))))
             (declare (type u32 d))
             (fdt-dts-include-dir d *arg-len*)))
          (has-value
           (let ((v (arg-num (+ i 1))))
             (declare (type u64 v))
             (when (or (= *num-bad* 1) (> v #xFFFFFFFF))
               (dtc-bad "the option " (say-arg i) " takes a number of 32 bits, not " (say-arg (+ i 1))))
             (cond ((arg= i "-V")
                    (unless (or (= v 16) (= v 17)) (dtc-bad "-V: this compiler writes versions 16 and 17"))
                    (setq *fdt-version* v))
                   ((arg= i "-p") (setq *fdt-pad* v))
                   ((arg= i "-S") (setq *fdt-min-size* v))
                   ((arg= i "-a")
                    (unless (= (logand v (- v 1)) 0) (dtc-bad "-a takes a power of 2"))
                    (setq *fdt-align* v))
                   ((arg= i "-R") (setq *fdt-rsv-extra* (min v 65536)))
                   (t (setq boot v have-boot 1))))))
        (cond
          (has-value (setq i (+ i 2)))
          ((arg= i "-@") (setq *fdt-symbols* 1 i (+ i 1)))
          ((arg= i "-L") (setq *fdt-fixups* 1 i (+ i 1)))
          ((arg= i "-q") (setq *fdt-quiet* 1 i (+ i 1)))
          ((or (arg= i "-h") (arg= i "--help")) (dtc-usage) (return-from dtc-run 0))
          ((arg-dash-p i) (dtc-bad "the option " (say-arg i) " is not one this compiler takes"))
          (t (when (= have-input 1) (dtc-bad "one input file, not two"))
             (setq input i have-input 1 i (+ i 1))))))
    (when (and (> *fdt-pad* 0) (> *fdt-min-size* 0)) (dtc-bad "-p and -S do not go together (as in dtc)"))
    (when (= have-input 0) (return-from dtc-run (dtc-usage)))
    (let ((name (arg-copy input)) (len *arg-len*) (ea (file-load input)))
      (declare (type u32 name len ea))
      (when (= ea 0) (return-from dtc-run 1))
      (when (= in-form 0) (setq in-form (if (blob-p ea *file-size*) 2 1)))
      (when (= out-form 0)
        (setq out-form (cond ((name-ends out-ea out-len 46 100 116 115 4) 1)          ; .dts
                             ((name-ends out-ea out-len 46 100 116 98 4) 2)           ; .dtb
                             ((name-ends out-ea out-len 100 116 98 111 4) 2)          ; .dtbo
                             ((= in-form 1) 2)
                             (t 1))))
      (if (= in-form 2)
          (unless (and (fdt-dtb-parse ea *file-size*) (fdt-name-props)) (return-from dtc-run 1))
          (progn (fdt-reset)
                 (unless (and (fdt-dts-push-text ea *file-size* name len) (fdt-dts-parse)) (return-from dtc-run 1))))
      (when (= have-boot 1) (setq *fdt-boot-cpu* boot))
      (unless (if (= out-form 2) (fdt-dtb-build) (fdt-dts-print)) (return-from dtc-run 1))
      (if (out-put out-ea out-len) 0 1))))

(define-entry main "main" ()
  (run:host-console-error 1)
  (run:host-exit-status (dtc-run)))
