;;;; enc.lisp - Hexagon encodings against llvm-mc: every instruction of the model, decoded by the packet decoder and its text compared.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; encref.lisp (encref.py: LLVM's llvm-mc [LLVMMC-HEX] on encgen.lisp's
;;;; packets, two per instruction) gives each sample packet and llvm-mc's
;;;; text of it. For each: the packet is put at address 0 and run through
;;;; the packet decoder's steps 1-5 (packet.lisp: fetch and decode,
;;;; endloop, slots, .new producers); the sample instruction must be the
;;;; packet's last entry (a duplex: its slot 0 one), the round trip of the
;;;; encoding; then the text of every entry (hex-render, asm.lisp), sorted,
;;;; must be llvm-mc's. A packet llvm-mc refuses ("(invalid)") is counted.
;;;; Printed: the counts, then each difference.

(in-package :isa.hexagon)

(defun enc-entry-name (m cpu k)
  "the name of entry K of the packet CPU decoded"
  (let ((isa (if (= (aref (hex-pk-kind cpu) k) 1) (hexagon-model-sub-isa m) (hexagon-model-isa m))))
    (insn-name (nth (aref (hex-pk-idx cpu) k) (isa-insn-list isa)))))

(defun enc-split (s)
  "S's parts between ;"
  (let ((out nil) (start 0))
    (loop for k = (position #\; s :start start)
          do (push (subseq s start (or k (length s))) out)
             (if k (setq start (1+ k)) (return)))
    (nreverse out)))

(defun enc-join (strings)
  "STRINGS' parts (enc-split) sorted, joined by ;"
  (let ((out ""))
    (dolist (s (sort (loop for x in strings append (enc-split x)) #'string<) out)
      (setq out (if (string= out "") s (concatenate 'string out ";" s))))))

(defun enc-check (m)
  (let ((n 0) (decoded 0) (same 0) (refused 0) (diffs nil))
    (dolist (e *enc-ref*)
      (destructuring-bind (words name text) e
        (incf n)
        (poke-words 0 words)
        (let ((cpu (make-hexagon)))
          (funcall (mfn m "START") cpu 0 #x8000)
          (funcall (mfn m "DECODE-PACKET") cpu)
          (when (= (hex-exc cpu) 0) (funcall (mfn m "ASSIGN-SLOTS") cpu))
          (when (= (hex-exc cpu) 0) (funcall (mfn m "FILL-NEWVALUE") cpu))
          (let* ((k (1- (hex-pk-n cpu)))
                 (ok (and (= (hex-exc cpu) 0) (>= k 0) (eq (enc-entry-name m cpu k) name))))
            (if (not ok)
                (push (format nil "~A: decoded ~A, exc ~D" name
                              (if (>= k 0) (enc-entry-name m cpu k) "nothing") (hex-exc cpu))
                      diffs)
                (progn
                  (incf decoded)
                  (if (string= text "(invalid)")
                      (incf refused)
                      (let ((ours (enc-join
                                   (loop for j below (hex-pk-n cpu)
                                         collect (hex-render (enc-entry-name m cpu j) (aref (hex-pk-word cpu) j) 0
                                                             (if (= (aref (hex-pk-extv cpu) j) 1) (aref (hex-pk-ext cpu) j) nil)
                                                             (aref (hex-pk-nreg cpu) j))))))
                        (if (string= ours text)
                            (incf same)
                            (push (format nil "~A: ours ~A, llvm-mc ~A" name ours text) diffs))))))))))
    (format t "~(~A~): ~D packets, ~D decoded to their instruction, ~D texts as llvm-mc's, ~D refused by llvm-mc~%"
            m n decoded same refused)
    (dolist (d (reverse diffs)) (format t "  ~A~%" d))))

(enc-check (first (hexagon-models)))
