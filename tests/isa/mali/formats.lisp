;;;; formats.lisp - Mali pixel formats (src/isa/mali/formats.lisp) against the tables Mesa's compiler makes of pan_format.c.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. For each architecture Mesa compiled (formats-mesa.lisp: v6, v7, v9 to v14), every entry of pan_pipe_format
;;;;    (hw, bind) and of pan_blendable_formats (internal, writeback, pu, au) expanded here must be Mesa's, and
;;;;    no entry may be missing on either side (an alias, R8G8_R8B8_UNORM, by its entry's name, as Mesa's enum
;;;;    numbers it).
;;;; 2. The model's texel formats: how many, a few by name, and the formats left out with why.

(in-package :isa.mali)

(defvar *bad* 0)

(dolist (a *mali-mesa-formats*)
  (let* ((arch (first a))
         (mf (mapcar #'rest (remove :b (rest a) :key #'first)))
         (mb (mapcar #'rest (remove :f (rest a) :key #'first)))
         (lf (mapcar (lambda (l) (cons (mali-pipe-canonical (first l)) (rest l))) (mali-pixel-formats-ct arch)))
         (lb (mapcar (lambda (l) (cons (mali-pipe-canonical (first l)) (rest l))) (mali-blendable-formats-ct arch)))
         (same 0))
    (dolist (m mf)
      (let ((l (assoc (first m) lf :test #'string=)))
        (cond ((null l) (incf *bad*) (format t "v~D ~A: Mesa's pixel format ~X is not here~%" arch (first m) (second m)))
              ((equal l m) (incf same))
              (t (incf *bad*) (format t "v~D ~A: ~X ~X here, Mesa's ~X ~X~%" arch (first m) (second l) (third l)
                                      (second m) (third m))))))
    (dolist (l lf)
      (unless (assoc (first l) mf :test #'string=)
        (incf *bad*) (format t "v~D ~A: not in Mesa's table~%" arch (first l))))
    (dolist (m mb)
      (let ((l (assoc (first m) lb :test #'string=)))
        (cond ((null l) (incf *bad*) (format t "v~D ~A: Mesa's blendable format is not here~%" arch (first m)))
              ((equal l m) (incf same))
              (t (incf *bad*) (format t "v~D ~A: blendable ~{~X~^ ~} here, Mesa's ~{~X~^ ~}~%" arch (first m)
                                      (rest l) (rest m))))))
    (dolist (l lb)
      (unless (assoc (first l) mb :test #'string=)
        (incf *bad*) (format t "v~D ~A: blendable, not in Mesa's table~%" arch (first l))))
    (format t "v~D: ~D pixel formats, ~D blendable, ~D entries as Mesa's~%" arch (length lf) (length lb) same)))

(format t "model ~(~A~) v~D: R8G8B8A8_UNORM ~X, B5G6R5_UNORM ~X~%" (mali-model) (mali-arch)
        (mali-pixel-format "R8G8B8A8_UNORM") (mali-pixel-format "B5G6R5_UNORM"))

(multiple-value-bind (rows none) (mali-format-rows)
  (format t "~D texel formats (~D codecs), ~D left out~%" (length rows)
          (count :codec rows :key (lambda (r) (first (third r)))) (length none))
  (dolist (p '("R8G8B8A8_SRGB" "B5G6R5_UNORM" "Z24_UNORM_S8_UINT" "Z32_FLOAT_S8X24_UINT" "R11G11B10_FLOAT"
               "A8_UNORM" "L8A8_UNORM" "R16G16B16A16_FLOAT" "DXT1_SRGB" "ETC2_RG11_SNORM" "ASTC_6x5"))
    (let ((r (find p rows :key #'first :test #'string=)))
      (if r (format t "  ~A ~X ~S ~S~%" p (second r) (third r) (fourth r))
          (format t "  ~A: none~%" p))))
  (let ((why nil))
    (dolist (n none)
      (let ((w (assoc (cdr n) why :test #'string=)))
        (if w (incf (cdr w)) (push (cons (cdr n) 1) why))))
    (dolist (w (reverse why)) (format t "  left out ~D: ~A~%" (cdr w) (car w)))))

(format t "code of MALI-R8G8B8A8-UNORM ~X, texfmt ~S~%" (mali-format-code "R8G8B8A8_UNORM")
        (core::tf-name (texfmt-find (mali-format-code "R8G8B8A8_UNORM"))))

(format t "~:[FAIL ~D~;ok~*~]~%" (zerop *bad*) *bad*)
