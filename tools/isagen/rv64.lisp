;;;; rv64.lisp - riscv-opcodes as src/isa/rv64/gen/opcodes.lisp (was tools/rvgen)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: dir (a riscv-opcodes checkout), version (its commit), exts (the extension files to read, in order,
;;;; apart by commas). It reads dir/arg_lut.csv (each operand field: its name, its most and least significant
;;;; bit) and dir/extensions/<ext> for each ext, and writes one (defrvenc NAME "ENCODING" :ext :EXT) for each
;;;; instruction. ENCODING is the instruction word MSB first in the notation of definsn (src/core/isa.lisp): runs
;;;; of 0 and 1 for fixed bits, as the source line groups them, and name:width for an operand field.
;;;;
;;;; An extension file's lines are "name arg... hi..lo=value bit=value ...". It skips "$pseudo_op" lines (aliases
;;;; of a real instruction), "$import" lines and comments. Each bit of the 32-bit word must be set exactly once.
;;;; The output depends only on the input, so a rerun gives identical bytes.

(in-package :isagen)

(defun rv-args (dir)
  "the operand fields of arg_lut.csv: a hash table of name -> (msb . lsb)"
  (let ((tab (make-hash-table :test #'equal)))
    (dolist (line (file-lines (format nil "~A/arg_lut.csv" dir)) tab)
      ;; "name", msb, lsb
      (let ((parts (split line ",")))
        (when (= (length parts) 3)
          (let ((name (trim (first parts))))
            (when (and (> (length name) 1) (char= (char name 0) #\") (char= (char name (1- (length name))) #\"))
              (let ((name (subseq name 1 (1- (length name))))
                    (msb (parse-integer (trim (second parts)) :junk-allowed t))
                    (lsb (parse-integer (trim (third parts)) :junk-allowed t)))
                (when (and msb lsb)
                  (when (or (< msb lsb) (> msb 31) (< lsb 0))
                    (die "arg_lut.csv: bad field ~A ~D ~D" name msb lsb))
                  (setf (gethash name tab) (cons msb lsb)))))))))))

(defun rv-insn (args ext line ctx seen)
  "the defrvenc of the instruction LINE"
  ;; each bit: (:fixed value token) or (:field name), NIL unset
  (let* ((toks (split line (coerce '(#\Space #\Tab) 'string)))
         (name (first toks))
         (bits (make-array 32 :initial-element nil)))
    (loop for tok in (rest toks) for k from 0
          do (let ((eq (position #\= tok)))
               (if eq
                   (let* ((range (subseq tok 0 eq))
                          (dots (search ".." range))
                          (hi (c-integer (if dots (subseq range 0 dots) range) ctx))
                          (lo (if dots (c-integer (subseq range (+ dots 2)) ctx) hi))
                          (v (c-integer (subseq tok (1+ eq)) ctx)))
                     (when (or (< hi lo) (> hi 31) (< lo 0) (and (< (- hi lo) 31) (/= 0 (ash v (- (1+ (- hi lo)))))))
                       (die "~A: ~A: bad range ~D..~D=~D" ctx name hi lo v))
                     (loop for i from lo to hi
                           do (when (aref bits i) (die "~A: ~A: bit ~D set twice" ctx name i))
                              (setf (aref bits i) (list :fixed (ldb (byte 1 (- i lo)) v) k))))
                   (let ((f (gethash tok args)))
                     (unless f (die "~A: ~A: unknown field ~A" ctx name tok))
                     (loop for i from (cdr f) to (car f)
                           do (when (aref bits i) (die "~A: ~A: bit ~D set twice" ctx name i))
                              (setf (aref bits i) (list :field tok)))))))
    (dotimes (i 32)
      (unless (aref bits i) (die "~A: ~A: bit ~D is not set" ctx name i)))
    (when (gethash name seen) (die "~A: ~A: defined twice" ctx name))
    (setf (gethash name seen) t)
    (emit "(defrvenc ~A \"" (string-downcase name))
    (let ((i 31))
      (loop while (>= i 0)
            do (unless (= i 31) (emit " "))
               (let ((b (aref bits i)))
                 (if (eq (first b) :field)
                     (let ((f (gethash (second b) args)))
                       (emit "~A:~D" (second b) (1+ (- (car f) (cdr f))))
                       (setq i (1- (cdr f))))
                     (let ((tk (third b)))
                       (loop while (and (>= i 0) (eq (first (aref bits i)) :fixed) (= (third (aref bits i)) tk))
                             do (emit "~D" (second (aref bits i)))
                                (decf i)))))))
    (emit "\" :ext :~A)~%" (substitute #\- #\_ (string-downcase ext)))))

(defun rv-extension (args dir ext seen)
  (let ((path (format nil "~A/extensions/~A" dir ext)) (n 0))
    (emit "~%;;; ~A~%~%" ext)
    (dolist (line (file-lines path))
      (incf n)
      (let ((p (string-left-trim '(#\Space #\Tab) line)))
        (unless (or (zerop (length p)) (find (char p 0) "#$"))
          (rv-insn args ext p (format nil "~A:~D" path n) seen))))))

(defun rv64 ()
  (let* ((dir (need-setting "dir"))
         (version (need-setting "version"))
         (exts (split (need-setting "exts") ","))
         (args (rv-args dir))
         (seen (make-hash-table :test #'equal)))
    (emit-line ";;;; opcodes.lisp - RISC-V instruction encodings (generated, do not edit).")
    (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
    (emit-line ";;;;")
    (emit-line ";;;; GENERATED by tools/isagen (rv64.lisp) from riscv-opcodes (github.com/riscv/riscv-opcodes,")
    (emit ";;;; BSD-3-Clause) commit ~A:~%" version)
    (emit ";;;; arg_lut.csv and, in this order, extensions/~{~A~^ ~}.~%" exts)
    (emit-line ";;;; Do not edit: build with -DXSPE_REGEN=ON and run the target rv64-regen")
    (emit-line ";;;; (src/isa/rv64/README.md). Pseudo-instructions are left out.")
    (emit-line)
    (emit-line "(in-package :isa.rv64)")
    (dolist (ext exts)
      (rv-extension args dir ext seen))))

(rv64)
