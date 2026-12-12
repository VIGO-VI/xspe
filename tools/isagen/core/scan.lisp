;;;; scan.lisp - a cursor over a text: the C and table sources that isagen reads
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isagen)

(defstruct (scan (:constructor make-scan (text &optional (pos 0))))
  (text "" :type string)
  (pos 0 :type fixnum))

(defun scan-space-p (c) (member c '(#\Space #\Tab #\Newline #\Return #\Page #.(code-char 11))))

(defun scan-skip-space (s)
  (let ((text (scan-text s)))
    (loop while (and (< (scan-pos s) (length text)) (scan-space-p (char text (scan-pos s))))
          do (incf (scan-pos s)))))

(defun scan-peek (s)
  "the character at the cursor, or NIL at the end"
  (and (< (scan-pos s) (length (scan-text s))) (char (scan-text s) (scan-pos s))))

(defun scan-near (s &optional (n 20))
  "the text at the cursor, N characters at most: for a message"
  (subseq (scan-text s) (scan-pos s) (min (length (scan-text s)) (+ (scan-pos s) n))))

(defun scan-expect (s c what)
  "C after spaces, else stop the run naming WHAT"
  (scan-skip-space s)
  (unless (eql (scan-peek s) c)
    (die "~A: '~C' expected at \"~A\"" what c (scan-near s)))
  (incf (scan-pos s)))

(defun scan-find (s key what)
  "the cursor past the next KEY, else stop the run naming WHAT"
  (let ((at (search key (scan-text s) :start2 (scan-pos s))))
    (unless at (die "no ~A" what))
    (setf (scan-pos s) (+ at (length key)))))

(defun scan-c-integer (s what)
  "the integer at the cursor after spaces, as strtol in base 0 reads it (a sign, 0x hexadecimal, 0 octal, else
   decimal), the cursor past it"
  (scan-skip-space s)
  (let* ((text (scan-text s)) (n (length text)) (p (scan-pos s)) (neg nil) (radix 10))
    (when (and (< p n) (find (char text p) "+-"))
      (setq neg (char= (char text p) #\-))
      (incf p))
    (cond ((and (< (1+ p) n) (char= (char text p) #\0) (char-equal (char text (1+ p)) #\x)
                (< (+ p 2) n) (digit-char-p (char text (+ p 2)) 16))
           (setq radix 16 p (+ p 2)))
          ((and (< p n) (char= (char text p) #\0))
           (setq radix 8)))
    (let ((start p))
      (loop while (and (< p n) (digit-char-p (char text p) radix)) do (incf p))
      (when (= p start)
        (die "~A: no integer at \"~A\"" what (scan-near s)))
      (setf (scan-pos s) p)
      (let ((v (parse-integer text :start start :end p :radix radix)))
        (if neg (- v) v)))))
