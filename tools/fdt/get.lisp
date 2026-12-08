;;;; get.lisp - xfdtget: values, properties and child nodes of a blob, as fdtget 1.7.1 prints them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; xfdtget [-t TYPE] [-d DEFAULT] FILE NODE PROP [NODE PROP]...    each value on a line
;;;; xfdtget -p FILE NODE...                                         each node's properties' names
;;;; xfdtget -l FILE NODE...                                         each node's children's names
;;;; A NODE is a path, its names exact or without their unit address (libfdt's lookup), or starts with an alias
;;;; of /aliases. With no -t a value is written as fdtget guesses it ([DTC171], seen by running it): strings
;;;; (FDT-GUESS-DUMP's rule) joined by spaces, else signed decimal cells when the length is a multiple of 4, else
;;;; decimal bytes. -t is [hh|b|h|l]TYPE: s strings, i decimal (signed for 4-byte items), u unsigned, x hex, r the
;;;; raw bytes; the prefix the item's size (1, 2, 4; 4 when none). A node or a property that is not there is an
;;;; error (status 1) unless -d gives the text to print for a missing property.

(in-package :fdt-tools)

(defun get-not-found (i)
  (declare (type u32 i))
  (host-write-string "Error at '") (say-arg i) (host-write-string "': FDT_ERR_NOTFOUND") (host-newline)
  1)

(defun get-item (val size)
  (declare (type u32 val) (type u8 size))
  (case size (1 (mem-read 8 val)) (2 (mem-read 16 val)) (t (mem-read 32 val))))

(defun get-value (val len)
  "the value of LEN bytes at VAL on a line, as -t says -> T, NIL when the type does not fit it (said)"
  (declare (type u32 val len))
  (let ((type *get-type*) (size *get-size*))
    (declare (type u8 type size))
    (when (= type 0)
      (let ((kind (fdt-guess-dump val len)))
        (declare (type u8 kind))
        (setq type (if (= kind 1) 115 105) size (if (= (logand len 3) 0) 4 1))))
    (case type
      (115 (when (and (> len 0) (/= (mem-read 8 (+ val (- len 1))) 0))
             (host-write-string "Unterminated string") (host-newline)
             (return-from get-value nil))
           (dotimes (k (if (= len 0) 0 (- len 1)))
             (let ((c (mem-read 8 (+ val k))))
               (declare (type u8 c))
               (out-byte (if (= c 0) 32 c)))))
      (114 (out-bytes val len))
      ;; no size named: cells, or bytes when the length is not a number of cells (as fdtget)
      (t (when (= size 0) (setq size (if (= (logand len 3) 0) 4 1)))
         (unless (= (mod len size) 0)
           (host-write-string "Property length must be a multiple of selected data size") (host-newline)
           (return-from get-value nil))
         (dotimes (k (floor len size))
           (when (> k 0) (out-byte 32))
           (let ((v (get-item (+ val (* k size)) size)))
             (declare (type u32 v))
             (case type
               (105 (if (= size 4) (out-dec (if (logbitp 31 v) (- v #x100000000) v)) (out-udec v)))
               (117 (out-udec v))
               (t (out-hex v 1)))))))
    (out-byte 10)
    t))

(defun get-run ()
  (stage-reset)
  (unless (fdt-init #x4000000 #x4000000) (return-from get-run 1))
  (args-options-first "-t" "-d")
  (let ((n (arg-count)) (i 0) (mode 0) (dflt 0) (dflt-len 0) (have-dflt 0))
    (declare (type u32 n i dflt dflt-len) (type u8 mode have-dflt))
    (setq *get-type* 0 *get-size* 0)
    (loop while (and (< i n) (arg-dash-p i)) do
      (cond ((arg= i "-t")
             (unless (and (< (+ i 1) n) (get-parse-type (+ i 1)))
               (host-write-string "xfdtget: -t takes [hh|b|h|l]s, i, u, x or r") (host-newline)
               (return-from get-run 2))
             (setq i (+ i 2)))
            ((arg= i "-d")
             (when (>= (+ i 1) n) (host-write-string "xfdtget: -d needs a value") (host-newline)
                   (return-from get-run 2))
             (setq dflt (arg-copy (+ i 1)) dflt-len *arg-len* have-dflt 1 i (+ i 2)))
            ((arg= i "-p") (setq mode 1 i (+ i 1)))
            ((arg= i "-l") (setq mode 2 i (+ i 1)))
            (t (host-write-string "xfdtget: the option ") (say-arg i) (host-write-string " is not one it takes")
               (host-newline)
               (return-from get-run 2))))
    (when (or (>= i n) (and (= mode 0) (or (= (logand (- n i) 1) 0) (< (- n i) 3))))
      (host-write-string "usage: xfdtget [-t TYPE] [-d DEFAULT] FILE NODE PROP [NODE PROP]..., or -p|-l FILE NODE...")
      (host-newline)
      (return-from get-run 2))
    (let ((ea (file-load i)))
      (declare (type u32 ea))
      (when (= ea 0) (return-from get-run 1))
      (unless (fdt-dtb-parse ea *file-size*) (return-from get-run 1))
      (out-reset)
      (setq i (+ i 1))
      (loop while (< i n) do
        (let ((node (node-from-arg i)))
          (declare (type u32 node))
          (when (= node 0)
            (host-write-bytes *fdt-out* *fdt-out-len*)
            (return-from get-run (get-not-found i)))
          (case mode
            (0 (let* ((name-ea (arg-copy (+ i 1))) (name (fdt-name-intern name-ea *arg-len*))
                      (p (fdt-prop-find node name)))
                 (declare (type u32 name-ea name p))
                 (cond ((/= p 0)
                        (unless (get-value (prop-val p) (prop-len p))
                          (host-write-bytes *fdt-out* *fdt-out-len*)
                          (return-from get-run 1)))
                       ((= have-dflt 1) (out-bytes dflt dflt-len) (out-byte 10))
                       (t (host-write-bytes *fdt-out* *fdt-out-len*)
                          (return-from get-run (get-not-found (+ i 1))))))
               (setq i (+ i 2)))
            (1 (let ((p (node-prop node)))
                 (declare (type u32 p))
                 (loop while (/= p 0) do
                   (when (fdt-prop-live-p p)
                     (out-bytes (fdt-name-ea (prop-name p)) (fdt-name-len (prop-name p)))
                     (out-byte 10))
                   (setq p (prop-next p))))
               (setq i (+ i 1)))
            (t (let ((c (node-child node)))
                 (declare (type u32 c))
                 (loop while (/= c 0) do
                   (when (fdt-node-live-p c)
                     (out-bytes (node-name-ea c) (node-name-len c))
                     (out-byte 10))
                   (setq c (node-next c))))
               (setq i (+ i 1))))))
      (host-write-bytes *fdt-out* *fdt-out-len*)
      (if (fdt-failed) 1 0))))

(define-entry main "main" ()
  (run:host-console-error 1)
  (run:host-exit-status (get-run)))
