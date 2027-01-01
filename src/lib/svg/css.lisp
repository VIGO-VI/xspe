;;;; css.lisp - zero-allocation inline CSS declaration iterator for LIB.SVG.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :lib.svg)

(defstruct svg-css
  (base 0 :type u32)
  (len 0 :type u32)
  (pos 0 :type u32)
  (name-ea 0 :type u32)
  (name-len 0 :type u32)
  (val-ea 0 :type u32)
  (val-len 0 :type u32))

(defun svg-css-init (st base len)
  "initialise inline CSS declaration iterator ST over [BASE, BASE+LEN)"
  (declare (type svg-css st) (type u32 base len))
  (setf (svg-css-base st) base
        (svg-css-len st) len
        (svg-css-pos st) 0
        (svg-css-name-ea st) 0
        (svg-css-name-len st) 0
        (svg-css-val-ea st) 0
        (svg-css-val-len st) 0)
  nil)

(defun svg-css-next (st)
  "advance ST to the next `property: value` declaration -> 1 if found, 0 at end"
  (declare (type svg-css st))
  (let ((ea (svg-css-base st))
        (len (svg-css-len st))
        (pos (svg-css-pos st)))
    (declare (type u32 ea len pos))
    (loop
      (loop while (and (< pos len)
                       (or (= (svg-ws-p (mem-read 8 (+ ea pos))) 1)
                           (= (mem-read 8 (+ ea pos)) 59))) ; ;
            do (setq pos (+ pos 1)))
      (when (>= pos len)
        (setf (svg-css-pos st) pos)
        (return-from svg-css-next 0))
      (let ((ns pos))
        (declare (type u32 ns))
        (loop while (and (< pos len)
                         (/= (mem-read 8 (+ ea pos)) 58) ; :
                         (/= (mem-read 8 (+ ea pos)) 59)) ; ;
              do (setq pos (+ pos 1)))
        (let ((ne pos))
          (declare (type u32 ne))
          (loop while (and (> ne ns) (= (svg-ws-p (mem-read 8 (+ ea (- ne 1)))) 1))
                do (setq ne (- ne 1)))
          (cond
            ((and (< pos len) (= (mem-read 8 (+ ea pos)) 58)) ; :
             (setq pos (+ pos 1))
             (loop while (and (< pos len) (= (svg-ws-p (mem-read 8 (+ ea pos))) 1))
                   do (setq pos (+ pos 1)))
             (let ((vs pos))
               (declare (type u32 vs))
               (loop while (and (< pos len) (/= (mem-read 8 (+ ea pos)) 59))
                     do (setq pos (+ pos 1)))
               (let ((ve pos))
                 (declare (type u32 ve))
                 (loop while (and (> ve vs) (= (svg-ws-p (mem-read 8 (+ ea (- ve 1)))) 1))
                       do (setq ve (- ve 1)))
                 (when (< pos len) (setq pos (+ pos 1)))
                 (setf (svg-css-pos st) pos
                       (svg-css-name-ea st) (+ ea ns)
                       (svg-css-name-len st) (- ne ns)
                       (svg-css-val-ea st) (+ ea vs)
                       (svg-css-val-len st) (- ve vs))
                 (return-from svg-css-next 1))))
            (t
             ;; malformed declaration without :, skip to next ;
             (when (< pos len) (setq pos (+ pos 1))))))))))

;;; ---- Stylesheet rule table (<style> blocks) ------------------------------

(defconstant +svg-max-rules+ 32)
(declaim (type (simple-array u32 (32)) *svg-rule-sel-ea* *svg-rule-sel-len*
               *svg-rule-dec-ea* *svg-rule-dec-len*)
         (type u32 *svg-rule-n*))
(defparameter *svg-rule-sel-ea* (make-array 32 :element-type 'u32 :initial-element 0))
(defparameter *svg-rule-sel-len* (make-array 32 :element-type 'u32 :initial-element 0))
(defparameter *svg-rule-dec-ea* (make-array 32 :element-type 'u32 :initial-element 0))
(defparameter *svg-rule-dec-len* (make-array 32 :element-type 'u32 :initial-element 0))
(defparameter *svg-rule-n* 0)

(defun svg-sheet-reset ()
  "clear parsed stylesheet rules"
  (setq *svg-rule-n* 0)
  nil)

(defun svg-bytes-eq (a alen b blen)
  (declare (type u32 a alen b blen))
  (when (/= alen blen) (return-from svg-bytes-eq 0))
  (dotimes (i alen)
    (when (/= (mem-read 8 (+ a i)) (mem-read 8 (+ b i)))
      (return-from svg-bytes-eq 0)))
  1)

(defun svg-class-has (cls-ea cls-len name-ea name-len)
  "1 if space-separated class list CLS contains NAME"
  (declare (type u32 cls-ea cls-len name-ea name-len))
  (when (or (= cls-len 0) (= name-len 0)) (return-from svg-class-has 0))
  (let ((i 0))
    (declare (type u32 i))
    (loop while (< i cls-len) do
      (loop while (and (< i cls-len) (= (svg-ws-p (mem-read 8 (+ cls-ea i))) 1))
            do (setq i (+ i 1)))
      (let ((s i))
        (declare (type u32 s))
        (loop while (and (< i cls-len) (= (svg-ws-p (mem-read 8 (+ cls-ea i))) 0))
              do (setq i (+ i 1)))
        (when (and (> i s) (= (svg-bytes-eq (+ cls-ea s) (- i s) name-ea name-len) 1))
          (return-from svg-class-has 1)))))
  0)

(defun svg-sel-match (sel-ea sel-len tag-ea tag-len id-ea id-len cls-ea cls-len)
  "1 if simple selector SEL (tag, .class, #id or *) matches the element"
  (declare (type u32 sel-ea sel-len tag-ea tag-len id-ea id-len cls-ea cls-len))
  (when (= sel-len 0) (return-from svg-sel-match 0))
  (let ((c0 (mem-read 8 sel-ea)))
    (declare (type u8 c0))
    (cond
      ((and (= sel-len 1) (= c0 42)) 1) ; *
      ((= c0 46) ; .class
       (svg-class-has cls-ea cls-len (+ sel-ea 1) (- sel-len 1)))
      ((= c0 35) ; #id
       (svg-bytes-eq (+ sel-ea 1) (- sel-len 1) id-ea id-len))
      (t (svg-bytes-eq sel-ea sel-len tag-ea tag-len)))))

(defun svg-sheet-parse (ea len)
  "append CSS rules from [EA, EA+LEN) into *SVG-RULE-* (comments and comma selectors supported)"
  (declare (type u32 ea len))
  (let ((pos 0))
    (declare (type u32 pos))
    (loop while (< pos len) do
      ;; skip whitespace and /* ... */ comments
      (loop while (< pos len) do
        (cond
          ((= (svg-ws-p (mem-read 8 (+ ea pos))) 1) (setq pos (+ pos 1)))
          ((and (< (+ pos 1) len)
                (= (mem-read 8 (+ ea pos)) 47)
                (= (mem-read 8 (+ ea (+ pos 1))) 42))
           (setq pos (+ pos 2))
           (loop while (and (< (+ pos 1) len)
                            (not (and (= (mem-read 8 (+ ea pos)) 42)
                                      (= (mem-read 8 (+ ea (+ pos 1))) 47))))
                 do (setq pos (+ pos 1)))
           (setq pos (if (< (+ pos 1) len) (+ pos 2) len)))
          (t (return))))
      (when (>= pos len) (return))
      (let ((ss pos))
        (declare (type u32 ss))
        (loop while (and (< pos len) (/= (mem-read 8 (+ ea pos)) 123)) ; {
              do (setq pos (+ pos 1)))
        (when (>= pos len) (return))
        (let ((se pos))
          (declare (type u32 se))
          (setq pos (+ pos 1)) ; skip {
          (let ((ds pos))
            (declare (type u32 ds))
            (loop while (and (< pos len) (/= (mem-read 8 (+ ea pos)) 125)) ; }
                  do (setq pos (+ pos 1)))
            (let ((de pos))
              (declare (type u32 de))
              (when (< pos len) (setq pos (+ pos 1))) ; skip }
              ;; split comma-separated selectors in [ss, se)
              (let ((sp ss))
                (declare (type u32 sp))
                (loop while (< sp se) do
                  (loop while (and (< sp se) (= (svg-ws-p (mem-read 8 (+ ea sp))) 1))
                        do (setq sp (+ sp 1)))
                  (let ((a sp))
                    (declare (type u32 a))
                    (loop while (and (< sp se) (/= (mem-read 8 (+ ea sp)) 44)) ; ,
                          do (setq sp (+ sp 1)))
                    (let ((b sp))
                      (declare (type u32 b))
                      (loop while (and (> b a) (= (svg-ws-p (mem-read 8 (+ ea (- b 1)))) 1))
                            do (setq b (- b 1)))
                      (when (< sp se) (setq sp (+ sp 1)))
                      (when (and (> b a) (< *svg-rule-n* +svg-max-rules+))
                        (let ((ri *svg-rule-n*))
                          (declare (type u32 ri))
                          (setf (aref *svg-rule-sel-ea* ri) (+ ea a)
                                (aref *svg-rule-sel-len* ri) (- b a)
                                (aref *svg-rule-dec-ea* ri) (+ ea ds)
                                (aref *svg-rule-dec-len* ri) (- de ds))
                          (setq *svg-rule-n* (+ ri 1))))))))))))))
  nil)
