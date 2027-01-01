;;;; xml.lisp - streaming static-subset XML tokenizer for SVG over guest memory.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :lib.svg)

(defconstant +svg-tok-eof+ 0)
(defconstant +svg-tok-open+ 1)
(defconstant +svg-tok-close+ 2)
(defconstant +svg-tok-selfclose+ 3)
(defconstant +svg-tok-attr+ 4)
(defconstant +svg-tok-text+ 5)
(defconstant +svg-tok-err+ 6)

(defstruct svg-xml
  (base 0 :type u32)
  (len 0 :type u32)
  (pos 0 :type u32)
  (in-tag 0 :type u8)
  (tok 0 :type u8)
  (name-ea 0 :type u32)
  (name-len 0 :type u32)
  (val-ea 0 :type u32)
  (val-len 0 :type u32)
  (err 0 :type s32))

(defun svg-xml-init (st base len)
  "initialise XML tokenizer ST over guest buffer [BASE, BASE+LEN)"
  (declare (type svg-xml st) (type u32 base len))
  (setf (svg-xml-base st) base
        (svg-xml-len st) len
        (svg-xml-pos st) 0
        (svg-xml-in-tag st) 0
        (svg-xml-tok st) +svg-tok-eof+
        (svg-xml-name-ea st) 0
        (svg-xml-name-len st) 0
        (svg-xml-val-ea st) 0
        (svg-xml-val-len st) 0
        (svg-xml-err st) 0)
  nil)

(defun svg-ws-p (c)
  (declare (type u8 c))
  (b2i (or (= c 32) (= c 9) (= c 10) (= c 13))))

(defun svg-name-char-p (c)
  (declare (type u8 c))
  (b2i (or (and (>= c 65) (<= c 90))
           (and (>= c 97) (<= c 122))
           (and (>= c 48) (<= c 57))
           (= c 45) (= c 95) (= c 58) (= c 46))))

(defun svg-byte= (ea len s0 s1 s2 s3 s4 s5)
  "case-insensitive check for 6-byte literal (script)"
  (declare (type u32 ea len) (type u8 s0 s1 s2 s3 s4 s5))
  (if (/= len 6)
      0
      (let ((c0 (logior (mem-read 8 ea) 32))
            (c1 (logior (mem-read 8 (+ ea 1)) 32))
            (c2 (logior (mem-read 8 (+ ea 2)) 32))
            (c3 (logior (mem-read 8 (+ ea 3)) 32))
            (c4 (logior (mem-read 8 (+ ea 4)) 32))
            (c5 (logior (mem-read 8 (+ ea 5)) 32)))
        (declare (type u8 c0 c1 c2 c3 c4 c5))
        (b2i (and (= c0 s0) (= c1 s1) (= c2 s2) (= c3 s3) (= c4 s4) (= c5 s5))))))

(defun svg-uri-external-p (ea len)
  "1 if guest string [EA, EA+LEN) begins with http://, https:// or // [issue #5209]"
  (declare (type u32 ea len))
  (cond ((and (>= len 2) (= (mem-read 8 ea) 47) (= (mem-read 8 (+ ea 1)) 47)) 1)
        ((and (>= len 7)
              (= (logior (mem-read 8 ea) 32) 104)
              (= (logior (mem-read 8 (+ ea 1)) 32) 116)
              (= (logior (mem-read 8 (+ ea 2)) 32) 116)
              (= (logior (mem-read 8 (+ ea 3)) 32) 112))
         (cond ((and (= (mem-read 8 (+ ea 4)) 58)
                     (= (mem-read 8 (+ ea 5)) 47)
                     (= (mem-read 8 (+ ea 6)) 47))
                1)
               ((and (>= len 8)
                     (= (logior (mem-read 8 (+ ea 4)) 32) 115)
                     (= (mem-read 8 (+ ea 5)) 58)
                     (= (mem-read 8 (+ ea 6)) 47)
                     (= (mem-read 8 (+ ea 7)) 47))
                1)
               (t 0)))
        (t 0)))

(defun svg-xml-fail (st code)
  (declare (type svg-xml st) (type s32 code))
  (setf (svg-xml-tok st) +svg-tok-err+
        (svg-xml-err st) code)
  +svg-tok-err+)

(defun svg-xml-skip-ws (st)
  (declare (type svg-xml st))
  (let ((ea (svg-xml-base st))
        (len (svg-xml-len st))
        (pos (svg-xml-pos st)))
    (declare (type u32 ea len pos))
    (loop while (and (< pos len) (= (svg-ws-p (mem-read 8 (+ ea pos))) 1)) do
      (setq pos (+ pos 1)))
    (setf (svg-xml-pos st) pos))
  nil)

(defun svg-xml-read-name (st)
  (declare (type svg-xml st))
  (let* ((ea (svg-xml-base st))
         (len (svg-xml-len st))
         (start (svg-xml-pos st))
         (pos start))
    (declare (type u32 ea len start pos))
    (loop while (and (< pos len) (= (svg-name-char-p (mem-read 8 (+ ea pos))) 1)) do
      (setq pos (+ pos 1)))
    (setf (svg-xml-name-ea st) (+ ea start)
          (svg-xml-name-len st) (- pos start)
          (svg-xml-pos st) pos)
    (- pos start)))

(defun svg-xml-skip-comment (st)
  "skip from just after <!-- through --> -> 1 on success, 0 if unterminated"
  (declare (type svg-xml st))
  (let ((ea (svg-xml-base st))
        (len (svg-xml-len st))
        (pos (svg-xml-pos st)))
    (declare (type u32 ea len pos))
    (loop while (<= (+ pos 3) len) do
      (when (and (= (mem-read 8 (+ ea pos)) 45)
                 (= (mem-read 8 (+ ea pos 1)) 45)
                 (= (mem-read 8 (+ ea pos 2)) 62))
        (setf (svg-xml-pos st) (+ pos 3))
        (return-from svg-xml-skip-comment 1))
      (setq pos (+ pos 1)))
    0))

(defun svg-xml-skip-until (st c1 c2)
  "skip until byte sequence C1 C2 -> 1 on success, 0 if unterminated"
  (declare (type svg-xml st) (type u8 c1 c2))
  (let ((ea (svg-xml-base st))
        (len (svg-xml-len st))
        (pos (svg-xml-pos st)))
    (declare (type u32 ea len pos))
    (loop while (<= (+ pos 2) len) do
      (when (and (= (mem-read 8 (+ ea pos)) c1)
                 (= (mem-read 8 (+ ea pos 1)) c2))
        (setf (svg-xml-pos st) (+ pos 2))
        (return-from svg-xml-skip-until 1))
      (setq pos (+ pos 1)))
    0))

(defun svg-xml-next (st)
  "advance tokenizer ST and return the token kind (+svg-tok-*)"
  (declare (type svg-xml st))
  (let ((ea (svg-xml-base st))
        (len (svg-xml-len st)))
    (declare (type u32 ea len))
    (loop
      (let ((pos (svg-xml-pos st)))
        (declare (type u32 pos))
        (when (>= pos len)
          (setf (svg-xml-tok st) +svg-tok-eof+)
          (return-from svg-xml-next +svg-tok-eof+))
        (if (= (svg-xml-in-tag st) 1)
            (progn
              (svg-xml-skip-ws st)
              (setq pos (svg-xml-pos st))
              (when (>= pos len)
                (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
              (let ((c (mem-read 8 (+ ea pos))))
                (declare (type u8 c))
                (cond
                  ((= c 62) ; >
                   (setf (svg-xml-pos st) (+ pos 1)
                         (svg-xml-in-tag st) 0)
                   (return-from svg-xml-next (svg-xml-next st)))
                  ((and (= c 47) (< (+ pos 1) len) (= (mem-read 8 (+ ea pos 1)) 62)) ; />
                   (setf (svg-xml-pos st) (+ pos 2)
                         (svg-xml-in-tag st) 0
                         (svg-xml-tok st) +svg-tok-selfclose+)
                   (return-from svg-xml-next +svg-tok-selfclose+))
                  (t
                   (when (= (svg-xml-read-name st) 0)
                     (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                   (svg-xml-skip-ws st)
                   (setq pos (svg-xml-pos st))
                   (when (or (>= pos len) (/= (mem-read 8 (+ ea pos)) 61)) ; =
                     (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                   (setf (svg-xml-pos st) (+ pos 1))
                   (svg-xml-skip-ws st)
                   (setq pos (svg-xml-pos st))
                   (when (>= pos len)
                     (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                   (let ((q (mem-read 8 (+ ea pos))))
                     (declare (type u8 q))
                     (when (and (/= q 34) (/= q 39))
                       (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                     (let ((vs (+ pos 1))
                           (ve (+ pos 1)))
                       (declare (type u32 vs ve))
                       (loop while (and (< ve len) (/= (mem-read 8 (+ ea ve)) q)) do
                         (setq ve (+ ve 1)))
                       (when (>= ve len)
                         (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                       (let ((vl (- ve vs)))
                         (declare (type u32 vl))
                         ;; refuse external network URIs on href / xlink:href
                         (let ((nlen (svg-xml-name-len st))
                               (nea (svg-xml-name-ea st)))
                           (declare (type u32 nlen nea))
                           (when (and (>= nlen 4)
                                      (= (mem-read 8 (+ nea nlen -4)) 104)
                                      (= (mem-read 8 (+ nea nlen -3)) 114)
                                      (= (mem-read 8 (+ nea nlen -2)) 101)
                                      (= (mem-read 8 (+ nea nlen -1)) 102)
                                      (= (svg-uri-external-p (+ ea vs) vl) 1))
                             (say 1 "svg: external URI refused")
                             (return-from svg-xml-next (svg-xml-fail st fmt-e-unsupported))))
                         (setf (svg-xml-val-ea st) (+ ea vs)
                               (svg-xml-val-len st) vl
                               (svg-xml-pos st) (+ ve 1)
                               (svg-xml-tok st) +svg-tok-attr+)
                         (return-from svg-xml-next +svg-tok-attr+))))))))
            (let ((c (mem-read 8 (+ ea pos))))
              (declare (type u8 c))
              (if (= c 60) ; <
                  (cond
                    ((and (< (+ pos 1) len) (= (mem-read 8 (+ ea pos 1)) 47)) ; </
                     (setf (svg-xml-pos st) (+ pos 2))
                     (when (= (svg-xml-read-name st) 0)
                       (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                     (svg-xml-skip-ws st)
                     (setq pos (svg-xml-pos st))
                     (when (or (>= pos len) (/= (mem-read 8 (+ ea pos)) 62))
                       (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                     (setf (svg-xml-pos st) (+ pos 1)
                           (svg-xml-tok st) +svg-tok-close+)
                     (return-from svg-xml-next +svg-tok-close+))
                    ((and (<= (+ pos 4) len)
                          (= (mem-read 8 (+ ea pos 1)) 33)
                          (= (mem-read 8 (+ ea pos 2)) 45)
                          (= (mem-read 8 (+ ea pos 3)) 45)) ; <!--
                     (setf (svg-xml-pos st) (+ pos 4))
                     (when (= (svg-xml-skip-comment st) 0)
                       (return-from svg-xml-next (svg-xml-fail st fmt-e-format))))
                    ((and (< (+ pos 1) len) (= (mem-read 8 (+ ea pos 1)) 63)) ; <?...?>
                     (setf (svg-xml-pos st) (+ pos 2))
                     (when (= (svg-xml-skip-until st 63 62) 0)
                       (return-from svg-xml-next (svg-xml-fail st fmt-e-format))))
                    (t
                     (setf (svg-xml-pos st) (+ pos 1))
                     (when (= (svg-xml-read-name st) 0)
                       (return-from svg-xml-next (svg-xml-fail st fmt-e-format)))
                     (when (= (svg-byte= (svg-xml-name-ea st) (svg-xml-name-len st)
                                         115 99 114 105 112 116) 1) ; script
                       (say 1 "svg: <script> element refused")
                       (return-from svg-xml-next (svg-xml-fail st fmt-e-unsupported)))
                     (setf (svg-xml-in-tag st) 1
                           (svg-xml-tok st) +svg-tok-open+)
                     (return-from svg-xml-next +svg-tok-open+)))
                  (let ((ts pos) (te pos))
                    (declare (type u32 ts te))
                    (loop while (and (< te len) (/= (mem-read 8 (+ ea te)) 60)) do
                      (setq te (+ te 1)))
                    (setf (svg-xml-val-ea st) (+ ea ts)
                          (svg-xml-val-len st) (- te ts)
                          (svg-xml-pos st) te
                          (svg-xml-tok st) +svg-tok-text+)
                    (return-from svg-xml-next +svg-tok-text+)))))))))

(defun svg-xml-decode-entity (ea len)
  "decode an XML entity body [EA, EA+LEN) (without & and ;) -> Unicode code point, or -1"
  (declare (type u32 ea len))
  (cond
    ((= len 0) -1)
    ((= (mem-read 8 ea) 35) ; #
     (if (and (>= len 2) (= (logior (mem-read 8 (+ ea 1)) 32) 120)) ; #x
         (let ((v 0) (i 2))
           (declare (type s64 v) (type u32 i))
           (when (= len 2) (return-from svg-xml-decode-entity -1))
           (loop while (< i len) do
             (let ((c (mem-read 8 (+ ea i))))
               (declare (type u8 c))
               (cond ((and (>= c 48) (<= c 57)) (setq v (+ (* v 16) (- c 48))))
                     ((and (>= c 65) (<= c 70)) (setq v (+ (* v 16) (- c 55))))
                     ((and (>= c 97) (<= c 102)) (setq v (+ (* v 16) (- c 87))))
                     (t (return-from svg-xml-decode-entity -1))))
             (setq i (+ i 1)))
           v)
         (let ((v 0) (i 1))
           (declare (type s64 v) (type u32 i))
           (when (= len 1) (return-from svg-xml-decode-entity -1))
           (loop while (< i len) do
             (let ((c (mem-read 8 (+ ea i))))
               (declare (type u8 c))
               (if (and (>= c 48) (<= c 57))
                   (setq v (+ (* v 10) (- c 48)))
                   (return-from svg-xml-decode-entity -1)))
             (setq i (+ i 1)))
           v)))
    ((and (= len 2) (= (mem-read 8 ea) 108) (= (mem-read 8 (+ ea 1)) 116)) 60)       ; lt
    ((and (= len 2) (= (mem-read 8 ea) 103) (= (mem-read 8 (+ ea 1)) 116)) 62)       ; gt
    ((and (= len 3) (= (mem-read 8 ea) 97) (= (mem-read 8 (+ ea 1)) 109) (= (mem-read 8 (+ ea 2)) 112)) 38) ; amp
    ((and (= len 4) (= (mem-read 8 ea) 113) (= (mem-read 8 (+ ea 1)) 117)
          (= (mem-read 8 (+ ea 2)) 111) (= (mem-read 8 (+ ea 3)) 116)) 34)            ; quot
    ((and (= len 4) (= (mem-read 8 ea) 97) (= (mem-read 8 (+ ea 1)) 112)
          (= (mem-read 8 (+ ea 2)) 111) (= (mem-read 8 (+ ea 3)) 115)) 39)            ; apos
    (t -1)))
