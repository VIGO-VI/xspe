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
