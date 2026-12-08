;;;; mesa.lisp - the Valhall decoder judged by Mesa's own disassembly: assembler-cases.txt's words and names.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; *MESA-CASES* (made by tests.cmake from Mesa's src/panfrost/compiler/bifrost/valhall/test/
;;;; assembler-cases.txt [MESAPAN]: each line's 8 bytes as a little-endian word, and the first token of the
;;;; assembly Mesa's Valhall disassembler prints for it). That disassembler reads Mesa's older description,
;;;; bifrost/valhall/ISA.xml (Collabora's, written for v9); the decoder here is made from Arm's
;;;; kraid/isa-v9-v14.xml. A case agrees when one of the names the word has here (its instruction's and its
;;;; aliases', VA-NAMES-OF) is the token or its start before a ".": Mesa appends the modifiers
;;;; (FADD.f32.wait0126, CSEL.u32.eq). Four instructions have another name in the two XMLs, the same
;;;; encodings (each read in both files: the opcode fields and their values agree): *RENAMED*. What still
;;;; differs is printed: a word no instruction of the architecture has, a name neither file shares.

(in-package :isa.mali)

(defparameter *renamed*
  '(("SHADDX" "SHADD")            ; ISA.xml's SHADDX.u64 is Arm's SHADD.u64 (the 64-bit shift-add)
    ("FMA_RSCALE_LEFT" "FMA_RSCALE")
    ("BRANCHZ" "BRANCH")          ; the compare-to-zero branch: Arm names it BRANCH, its condition a field
    ("BRANCHZI" "JUMP")))         ; the indirect one: Arm's JUMP

(defun mesa-base (token)
  (let ((d (position #\. token))) (if d (subseq token 0 d) token)))

(defun agrees-p (names token)
  (let* ((base (mesa-base token))
         (r (find base *renamed* :key #'first :test #'string=))
         (tok (if r (concatenate 'string (second r) (subseq token (length base))) token)))
    (some (lambda (n) (and (<= (length n) (length tok)) (string= n (subseq tok 0 (length n)))
                           (or (= (length n) (length tok)) (char= (char tok (length n)) #\.))))
          names)))

(let ((ok 0) (renamed 0) (none nil) (other nil))
  (dolist (c *mesa-cases*)
    (let ((names (va-names-of (first c))))
      (cond ((null names) (push c none))
            ((agrees-p names (second c))
             (incf ok)
             (when (find (mesa-base (second c)) *renamed* :key #'first :test #'string=) (incf renamed)))
            (t (push (list (first c) (second c) names) other)))))
  (format t "model ~(~A~) (v~D): ~D of Mesa's ~D words agree (~D under another name in Arm's XML)~%"
          (mali-model) (va-arch) ok (length *mesa-cases*) renamed)
  (format t "~D no instruction of v~D has:~%" (length none) (va-arch))
  (dolist (c (reverse none)) (format t "  ~16,'0X ~A~%" (first c) (second c)))
  (format t "~D with another name:~%" (length other))
  (dolist (c (reverse other)) (format t "  ~16,'0X ~A: ~{~A~^ ~}~%" (first c) (second c) (third c))))
