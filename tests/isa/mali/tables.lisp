;;;; tables.lisp - the Mali tables (gen/genxml.lisp, gen/valhall.lisp) as the model loaded reads them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. genxml: how many forms the model's architecture has, and a few structs packed and unpacked: a
;;;;    command stream instruction (CSF models), a job header (job-manager models), a sampler with a
;;;;    modifier (minus) and an enum default, a field given a name of its enum. The words agree with Mesa's
;;;;    pack (gen_pack.py, read for the rules: defxml.lisp's header).
;;;; 2. Valhall: the instructions and aliases on the architecture, and per execution unit.

(in-package :isa.mali)

(format t "model ~(~A~): v~D, frontend ~(~A~)~%" (mali-model) (mali-arch) (mali-frontend))
(format t "genxml: ~D enums, ~D structs, ~D aggregates on v~D (common.xml's: ~D, ~D)~%"
        (length (mali-forms-on :enum)) (length (mali-forms-on :struct)) (length (mali-forms-on :aggregate)) (mali-arch)
        (length (mali-forms-on :enum 0)) (length (mali-forms-on :struct 0)))

(defun show (name values)
  (let ((w (mali-pack name values)))
    (format t "~A ~S:~%  words~{ ~8,'0X~}~%  read back ~S~%" name values w
            (remove-if (lambda (fv) (and (integerp (second fv)) (= 0 (second fv)))) (mali-unpack name w)))))

(case (mali-frontend)
  (:csf
   (show "CS MOVE48" '(("Destination" 4) ("Immediate" #x123456789A)))
   (show "CS RUN_COMPUTE" '(("Task Increment" 1) ("Task Axis" "Z") ("SPD Select" 1)))
   (show "CS SYNC_ADD32" '(("Address" 2) ("Data" 3)))
   (format t "word 1 of CS MOVE32 to r7: ~8,'0X~%" (mali-word "CS MOVE32" 1 ("Destination" 7))))
  (:jm
   (show "Job Header" '(("Type" "Compute") ("Index" 1) ("Dependency 1" 2) ("Next" #x8000000000)))))

(show "Sampler" (quote (("Minimum LOD" 128) ("Maximum LOD" 3840) ("Wrap Mode S" "Mirrored Repeat"))))
(format t "the enum Job Type's Fragment: ~D; its value 1: ~A~%"
        (mali-enum-value-of "Job Type" "Fragment" (if (eq (mali-frontend) :jm) (mali-arch) 9))
        (mali-enum-name-of "Job Type" 1 (if (eq (mali-frontend) :jm) (mali-arch) 9)))

(when (va-model-p)
  (let ((units nil))
    (dolist (i (va-instructions))
      (let ((u (assoc (getf (cddr i) :unit) units :test #'string=)))
        (if u (incf (cdr u)) (push (cons (getf (cddr i) :unit) 1) units))))
    (format t "Valhall on v~D: ~D instructions, ~D aliases; per unit~{ ~A~}~%" (va-arch) (length (va-instructions))
            (length (va-aliases))
            (mapcar (lambda (u) (format nil "~A ~D" (car u) (cdr u))) (sort units #'string< :key #'car)))
    (dolist (n '("FADD.f32" "IADD.u32" "MOV.i32" "FMA.f32" "BRANCH" "LD_ATTR_IMM"))
      (let ((i (find n (append (va-instructions) (va-aliases)) :key #'va-ins-name :test #'string=)))
        (if i
            (format t "~A: fixed ~16,'0X match ~16,'0X~@[, an alias of ~{~A~^.~}~], fields~{ ~A~}~%" n
                    (va-ins-fixed i) (va-ins-match i) (getf (cddr i) :alias)
                    (mapcar #'first (remove-if (lambda (f) (getf (nthcdr 4 f) :exact)) (va-ins-fields i))))
            (format t "~A: not on v~D~%" n (va-arch)))))))
