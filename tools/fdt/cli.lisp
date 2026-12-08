;;;; cli.lisp - what the devicetree tools share: arguments, numbers, input files, the output.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A tool's main sets the console to its error stream (run:host-console-error), so that what HOST-WRITE-STRING
;;;; says goes to stderr, and writes its result with HOST-WRITE-BYTES (stdout) or HOST-FILE-PUT (a file).

(in-package :fdt-tools)

(declaim (type u32 *arg-len* *file-size* *num-bad*))
(defparameter *arg-len* 0)
(defparameter *file-size* 0)
(defparameter *num-bad* 0)

(defun arg-count ()
  "how many arguments the command line has after the program's name"
  (let ((n 0))
    (declare (type u32 n))
    (loop while (/= (run:host-arg-byte n 0) -2) do (setq n (+ n 1)))
    n))

;; The arguments in the order a tool reads them: its options first, then the rest, each in its own order, as
;; fdtget and fdtput take options after the file too (getopt's permutation). ARGS-OPTIONS-FIRST fills the map;
;; until then argument I is the command line's I.
(declaim (type (simple-array u32 (1024)) *arg-map*))
(defparameter *arg-map* (make-array 1024 :element-type 'u32 :initial-element 0))
(defparameter *arg-map-n* 0)
(declaim (type u32 *arg-map-n*))

(defun arg-host (i)
  "the command line's index of argument I"
  (declare (type u32 i))
  (if (< i *arg-map-n*) (aref *arg-map* i) i))

(defun arg-option-p (i)
  "T when the command line's argument I is an option: a - and something that does not start a number"
  (declare (type u32 i))
  (let ((c (run:host-arg-byte i 1)))
    (declare (type (signed-byte 32) c))
    (and (= (run:host-arg-byte i 0) 45) (/= c -1) (not (and (>= c 48) (<= c 57))))))

;; (args-options-first "-t" ...): the map made, the options named taking the argument after them as their value
(defmacro args-options-first (&rest valued)
  (let ((i (gensym "I")) (k (gensym "K")) (n (gensym "N")) (pass (gensym "PASS")))
    `(let ((,n (min (arg-count) 1024)) (,k 0))
       (declare (type u32 ,n ,k))
       (setq *arg-map-n* 0)
       (dotimes (,pass 2)
         (let ((,i 0))
           (declare (type u32 ,i))
           (loop while (< ,i ,n) do
             (if (arg-option-p ,i)
                 (let ((with (if (or ,@(mapcar (lambda (o) `(arg= ,i ,o)) valued)) 1 0)))
                   (declare (type u32 with))
                   (when (= ,pass 0)
                     (setf (aref *arg-map* ,k) ,i) (setq ,k (+ ,k 1))
                     (when (and (= with 1) (< (+ ,i 1) ,n)) (setf (aref *arg-map* ,k) (+ ,i 1)) (setq ,k (+ ,k 1))))
                   (setq ,i (+ ,i 1 with)))
                 (progn
                   (when (= ,pass 1) (setf (aref *arg-map* ,k) ,i) (setq ,k (+ ,k 1)))
                   (setq ,i (+ ,i 1)))))))
       (setq *arg-map-n* ,k))))

(defun arg-copy (i)
  "argument I copied to a fresh staging buffer -> its address (its length in *ARG-LEN*), 0 when there is none"
  (declare (type u32 i))
  (let ((ea (stage-alloc 4096)))
    (declare (type u32 ea))
    (when (= ea 0) (return-from arg-copy 0))
    (let ((n (host-arg (arg-host i) ea 4000)))
      (declare (type (signed-byte 32) n))
      (when (< n 0) (return-from arg-copy 0))
      (setq *arg-len* (wrap 32 n))
      ea)))

;; (arg= i "text"): T when argument I is TEXT
(defmacro arg= (i s)
  (let ((v (gensym "I")))
    `(let ((,v ,i))
       (and ,@(loop for c across s for k from 0 collect `(= (run:host-arg-byte (arg-host ,v) ,k) ,(char-code c)))
            (= (run:host-arg-byte (arg-host ,v) ,(length s)) -1)))))

(defun arg-dash-p (i)
  "T when argument I starts with - and is not - alone"
  (declare (type u32 i))
  (and (= (run:host-arg-byte (arg-host i) 0) 45) (/= (run:host-arg-byte (arg-host i) 1) -1)))

(defun say-arg (i)
  "argument I on the console"
  (declare (type u32 i))
  (let ((k 0))
    (declare (type u32 k))
    (loop
      (let ((c (run:host-arg-byte (arg-host i) k)))
        (declare (type (signed-byte 32) c))
        (when (< c 0) (return))
        (host-write-char (wrap 8 c))
        (setq k (+ k 1)))))
  nil)

(defun text-num (ea len)
  "the LEN bytes at EA as a number, C's way (0x hex, 0 octal, else decimal; a - before it negates, modulo 2^64)
   -> its value; *NUM-BAD* 1 when they are not one"
  (declare (type u32 ea len))
  (setq *num-bad* 0)
  (let ((i 0) (neg 0) (base 10) (v 0))
    (declare (type u32 i) (type u8 neg base) (type u64 v))
    (when (and (> len 0) (= (mem-read 8 ea) 45)) (setq neg 1 i 1))
    (cond ((and (> len (+ i 1)) (= (mem-read 8 (+ ea i)) 48)
                (or (= (mem-read 8 (+ ea i 1)) 120) (= (mem-read 8 (+ ea i 1)) 88)))
           (setq base 16 i (+ i 2)))
          ((and (> len (+ i 1)) (= (mem-read 8 (+ ea i)) 48)) (setq base 8 i (+ i 1))))
    (when (>= i len) (setq *num-bad* 1) (return-from text-num 0))
    (loop while (< i len) do
      (let* ((c (mem-read 8 (+ ea i)))
             (d (cond ((and (>= c 48) (<= c 57)) (- c 48)) ((and (>= c 97) (<= c 102)) (- c 87))
                      ((and (>= c 65) (<= c 70)) (- c 55)) (t 99))))
        (declare (type u8 c d))
        (when (or (>= d base) (> (+ (* v base) d) #xFFFFFFFFFFFFFFFF))
          (setq *num-bad* 1)
          (return-from text-num 0))
        (setq v (+ (* v base) d) i (+ i 1))))
    (if (= neg 1) (wrap 64 (- 0 v)) v)))

(defun text-hex (ea len)
  "the LEN bytes at EA as hex digits (fdtput's x) -> the value; *NUM-BAD* 1 when they are not"
  (declare (type u32 ea len))
  (setq *num-bad* 0)
  (let ((i 0) (v 0))
    (declare (type u32 i) (type u64 v))
    (when (and (> len 2) (= (mem-read 8 ea) 48) (or (= (mem-read 8 (+ ea 1)) 120) (= (mem-read 8 (+ ea 1)) 88)))
      (setq i 2))
    (when (>= i len) (setq *num-bad* 1) (return-from text-hex 0))
    (loop while (< i len) do
      (let* ((c (mem-read 8 (+ ea i)))
             (d (cond ((and (>= c 48) (<= c 57)) (- c 48)) ((and (>= c 97) (<= c 102)) (- c 87))
                      ((and (>= c 65) (<= c 70)) (- c 55)) (t 99))))
        (declare (type u8 c d))
        (when (or (> d 15) (> (+ (* v 16) d) #xFFFFFFFFFFFFFFFF))
          (setq *num-bad* 1)
          (return-from text-hex 0))
        (setq v (+ (* v 16) d) i (+ i 1))))
    v))

(defun arg-num (i)
  "argument I as a number (TEXT-NUM) -> its value, *NUM-BAD* 1 when it is not one"
  (declare (type u32 i))
  (let ((ea (arg-copy i)))
    (declare (type u32 ea))
    (when (= ea 0) (setq *num-bad* 1) (return-from arg-num 0))
    (text-num ea *arg-len*)))

(defun file-load (i)
  "the host file argument I names, read whole into the staging area -> its address (its size in *FILE-SIZE*),
   0 when it cannot be read (said)"
  (declare (type u32 i))
  (let ((name (arg-copy i)))
    (declare (type u32 name))
    (when (= name 0) (return-from file-load 0))
    (let ((len *arg-len*) (h 0))
      (declare (type u32 len) (type (signed-byte 32) h))
      (setq h (host-file-open name len))
      (when (< h 0)
        (host-write-string "cannot open ") (fdt-say-bytes name len) (host-newline)
        (return-from file-load 0))
      (let ((size (host-file-size (wrap 32 h))))
        (declare (type (signed-byte 64) size))
        (when (or (< size 0) (> size #x10000000))
          (host-file-close (wrap 32 h))
          (host-write-string "cannot take the size of ") (fdt-say-bytes name len)
          (host-write-string " (at most 256 MiB)") (host-newline)
          (return-from file-load 0))
        (let ((ea (stage-alloc (+ size 1))))
          (declare (type u32 ea))
          (when (or (= ea 0) (< (host-file-read (wrap 32 h) 0 ea size) size))
            (host-file-close (wrap 32 h))
            (host-write-string "cannot read ") (fdt-say-bytes name len) (host-newline)
            (return-from file-load 0))
          (host-file-close (wrap 32 h))
          (setq *file-size* size)
          ea)))))

(defun out-put (path len)
  "the *FDT-OUT-LEN* bytes at *FDT-OUT* to the file named by the LEN bytes at PATH, or to stdout when LEN is 0 or
   the name is - -> T, NIL when the file cannot be written (said)"
  (declare (type u32 path len))
  (if (or (= len 0) (and (= len 1) (= (mem-read 8 path) 45)))
      (progn (host-write-bytes *fdt-out* *fdt-out-len*) t)
      (let ((h (host-file-create path len)))
        (declare (type (signed-byte 32) h))
        (if (and (>= h 0)
                 (let ((put (host-file-write (wrap 32 h) 0 *fdt-out* *fdt-out-len*)))
                   (declare (type (signed-byte 64) put))
                   (host-file-close (wrap 32 h))
                   (= put *fdt-out-len*)))
            t
            (progn (host-write-string "cannot write ") (fdt-say-bytes path len) (host-newline) nil)))))

(defun blob-p (ea size)
  "T when the SIZE bytes at EA start with the blob's magic"
  (declare (type u32 ea size))
  (and (>= size 4) (= (mem-read 32 ea) #xD00DFEED)))

;;; ---- what xfdtget and xfdtput share: -t's type, a node named on the command line

(declaim (type u8 *get-type* *get-size*))
(defparameter *get-type* 0)     ; 0 guessed, else the letter
(defparameter *get-size* 4)

(defun get-parse-type (i)
  "argument I as -t's TYPE -> T, NIL when it is not one; *GET-SIZE* 0 when it names no size"
  (declare (type u32 i))
  (let ((k 0) (size 0))
    (declare (type u32 k) (type u8 size))
    (cond ((and (= (run:host-arg-byte (arg-host i) 0) 104) (= (run:host-arg-byte (arg-host i) 1) 104)) (setq size 1 k 2))
          ((= (run:host-arg-byte (arg-host i) 0) 98) (setq size 1 k 1))
          ((and (= (run:host-arg-byte (arg-host i) 0) 104) (/= (run:host-arg-byte (arg-host i) 1) -1)) (setq size 2 k 1))
          ((and (= (run:host-arg-byte (arg-host i) 0) 108) (/= (run:host-arg-byte (arg-host i) 1) -1)) (setq size 4 k 1)))
    (let ((c (run:host-arg-byte (arg-host i) k)))
      (declare (type (signed-byte 32) c))
      (unless (and (= (run:host-arg-byte (arg-host i) (+ k 1)) -1) (or (= c 115) (= c 105) (= c 117) (= c 120) (= c 114)))
        (return-from get-parse-type nil))
      (setq *get-type* (wrap 8 c) *get-size* size)
      t)))

(defun node-from-arg (i)
  "the live node argument I names (a path, or an alias of /aliases then a path) -> 0 when none"
  (declare (type u32 i))
  (let ((ea (arg-copy i)) (len *arg-len*))
    (declare (type u32 ea len))
    (when (= ea 0) (return-from node-from-arg 0))
    (if (and (> len 0) (= (mem-read 8 ea) 47))
        (fdt-path-lookup-loose ea len)
        ;; an alias: the name up to the first /, its value a path, then the rest
        (let ((cut 0) (aliases (fdt-child +fdt-root+ (fdt-scratch-lit "aliases") 7)))
          (declare (type u32 cut aliases))
          (loop while (and (< cut len) (/= (mem-read 8 (+ ea cut)) 47)) do (setq cut (+ cut 1)))
          (when (= aliases 0) (return-from node-from-arg 0))
          (let* ((name (fdt-name-intern ea cut)) (p (fdt-prop-find aliases name)))
            (declare (type u32 name p))
            (when (or (= p 0) (< (prop-len p) 2)) (return-from node-from-arg 0))
            (let* ((plen (- (prop-len p) 1)) (buf (stage-alloc (+ plen len))))
              (declare (type u32 plen buf))
              (guest-move buf (prop-val p) plen)
              (guest-move (+ buf plen) (+ ea cut) (- len cut))
              (fdt-path-lookup-loose buf (+ plen (- len cut)))))))))
