;;;; encchk.lisp - objdump's reading of the samples (encgen.lisp) against the table's names, for enc.cmake.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; *ENC-DUMP*: the objdump -D output of the samples. Each sample's line
;;;; must name the encoding's mnemonic or one of its other spellings; the
;;;; ones that do not are listed, then the counts.

(in-package :isa.ia64)

(defun dump-lines (path)
  (lib:ref-host-file-slurp path)
  (let* ((bytes (gethash path lib:*ref-host-files*))
         (s (map 'string #'code-char bytes)) (lines nil) (start 0))
    (loop for i = (position #\Newline s :start start)
          do (push (subseq s start (or i (length s))) lines)
             (if i (setq start (1+ i)) (return)))
    (nreverse lines)))

;; address -> the instruction text objdump printed there
(defvar *texts* (make-hash-table))
(dolist (l (dump-lines *enc-dump*))
  (let ((c (position #\: l)))
    (when (and c (> c 0) (every (lambda (ch) (or (digit-char-p ch 16) (char= ch #\Space))) (subseq l 0 c)))
      (let* ((addr (parse-integer l :end c :radix 16))
             (tabs (loop for i from 0 below (length l) when (char= (char l i) #\Tab) collect i)))
        (when (>= (length tabs) 2)
          (let ((txt (string-trim " " (subseq l (1+ (second tabs))))))
            (when (and (> (length txt) 0) (char= (char txt 0) #\[))
              (setq txt (string-trim " " (subseq txt (1+ (position #\] txt))))))
            (when (and (> (length txt) 0) (char= (char txt 0) #\())
              (setq txt (string-trim " " (subseq txt (1+ (position #\) txt))))))
            (setf (gethash addr *texts*) txt)))))))

(defun first-word (s) (subseq s 0 (or (position #\Space s) (length s))))

(let ((ok 0) (bad 0) (k 0))
  (dolist (s (ia64-samples))
    (let* ((e (ia64-encoding (first s)))
           (want (cons (first-word (seventh e)) (mapcar #'first-word (eighth e))))
           (got (first-word (or (gethash (+ (* 16 k) (* 6 (third s))) *texts*) "?"))))
      (if (member got want :test #'string=)
          (incf ok)
          (progn (incf bad) (format t "~A: objdump ~A~%" (first s) got))))
    (incf k))
  (format t "~D encodings: ~D as objdump reads them, ~D not~%" (+ ok bad) ok bad))
