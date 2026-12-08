;;;; acpiasm.lisp - acpiasm FILE [--file tables|rsdp|loader|SIG] > OUT: tables from their Lisp form or ASL.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; FILE holds tables' forms (src/lib/acpi/form.lisp; what acpidis --lisp prints), or ASL DefinitionBlocks
;;;; (src/lib/acpi/aslread.lisp; what acpidis prints of a DSDT or an SSDT): each is written with its
;;;; length and checksum, one after another, to stdout. A FILE whose form is (acpi-tables ...) is a set
;;;; (src/lib/acpi/loader.lisp): stdout gets its etc/acpi/tables, or with --file its etc/acpi/rsdp or its
;;;; etc/table-loader. With --file SIG, only the first table of that signature (as the set has it: its pointers
;;;; are offsets in etc/acpi/tables). The ACPI options of every machine (src/lib/acpi/option.lisp: --acpi-oem-id,
;;;; --acpi-oem-table-id, --acpi-oem-revision, --acpi-creator-id, --acpi-creator-revision, and for a set
;;;; --acpi-tables FILE or --acpi-merge FILE) are taken too. What is wrong is said on stderr, and nothing is written (exit status 1).

(in-package :lib.acpi)

(defun asm-main ()
  (run:host-console-error 1)
  (tool-memory)
  (let ((which 0) (ea 0) (len 0) (i 0) (named 0) (want 0))
    (declare (type u8 which) (type u32 ea len i named want))
    (loop while (arg-get i) do
      (let ((used (arg-acpi-option i)))
        (declare (type s32 used))
        (cond ((< used 0) (setq which 9 i (+ i 1)))
              ((> used 0) (setq i (+ i 2)))
              (t
               (arg-get i)
               (cond ((arg= "--file")
                      (setq i (+ i 1))
                      (arg-get i)
                      (cond ((arg= "tables") (setq which 0)) ((arg= "rsdp") (setq which 1))
                            ((arg= "loader") (setq which 2))
                            ((= *arg-len* 4) (setq which 3 want (le-read *arg-buf* 4)))
                            (t (host-write-string "acpiasm: --file takes tables, rsdp, loader or a signature")
                               (host-newline) (setq which 9))))
                     (t (setq named 1 ea (acpi-load-file *arg-buf* *arg-len*) len *file-size*)))
               (setq i (+ i 1))))))
    (cond ((= named 0)
           (host-write-string "usage: acpiasm FILE [--file tables|rsdp|loader|SIG] [--acpi-... OPTION] > OUT") (host-newline) 2)
          ((or (= ea 0) (= which 9)) 1)
          (t
           (let* ((asl (if (asl-text-p ea len) 1 0))
                  (pool (stage-alloc (if (= asl 1) (+ (* 4 len) #x20000) (+ len 1))))
                  (top (if (= asl 1) (asl-read ea len pool) (sx-read ea len pool))) (out (stage-alloc #x1000000)))
             (declare (type u8 asl) (type u32 pool top out))
             (unless (= top 0) (setq *form-bad* 0))
             (cond ((= top 0) 1)
                   ((sx-sym= (sx-head (sx-first top)) "ACPI-TABLES")
                    (if (< (form-set top #x1000000) 0)
                        1
                        (progn (run:host-console-error 0)
                               (case which
                                 (0 (host-write-bytes *set-tables* *set-tables-size*))
                                 (1 (host-write-bytes *set-rsdp* *set-rsdp-size*))
                                 (2 (host-write-bytes *set-loader* *set-loader-size*))
                                 (t (let ((t1 (set-find want)))
                                      (declare (type u32 t1))
                                      (unless (= t1 0) (host-write-bytes t1 (le-read (+ t1 4) 4))))))
                               0)))
                   (t
                    (ao-begin out #x1000000)
                    (let ((e (sx-first top)))
                      (declare (type u32 e))
                      (loop while (and (/= e 0) (= *form-bad* 0)) do (form-table e) (setq e (sx-next e))))
                    (cond ((= *ao-full* 1) (host-write-string "acpiasm: the tables do not fit") (host-newline) 1)
                          ((or (= *form-bad* 1) (= *aml-bad* 1)) 1)
                          ((= which 3)
                           (run:host-console-error 0)
                           (let ((p out))
                             (declare (type u32 p))
                             (loop while (< p *ao-pos*) do
                               (let ((n (if (= (le-read p 8) (sig "RSD PTR ")) (rsdp-length p) (le-read (+ p 4) 4))))
                                 (declare (type u32 n))
                                 (when (= (le-read p 4) want) (host-write-bytes p n) (setq want 0))
                                 (setq p (+ p (max n 1))))))
                           0)
                          (t (run:host-console-error 0) (host-write-bytes out (- *ao-pos* out)) 0)))))))))

(define-entry main "main" ()
  (run:host-exit-status (asm-main)))
