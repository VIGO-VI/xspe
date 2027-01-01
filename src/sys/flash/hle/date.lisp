;;;; date.lisp - the AVM2 Date: fields, setters, texts and the parser.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [RUFFLE core/src/avm2/globals/date.rs]. The local time zone is UTC and the clock is the clock of
;;;; the movie, so that a run gives the same dates each time.

(in-package :sys.flash)

(defconstant +date-nan+ #x7FF8000000000000)
(defconstant +date-set+ 16)
(defconstant +date-none+ 255)

(defun date-time (o)
  "the f64 milliseconds of the Date O"
  (declare (type u32 o))
  (hle-mtx-getf o *hle-time-str* +date-nan+))

(defun date-arg (cpu base nargs k def)
  "argument K of a call at BASE as a Number, or DEF without one"
  (declare (type isa.avm2:avm2 cpu) (type u16 base) (type u32 nargs k) (type u64 def) (ignorable cpu))
  (if (< k nargs) (isa.avm2:avm2-to-f64 (tag-at (+ base 1 k)) (val-at (+ base 1 k))) def))

(defun date-fields (cpu base nargs first tv)
  "TV with the fields from FIRST on set from the arguments; fields 0 1 2 are the year, the month and
   the day, 4 5 6 7 the hour, the minute, the second and the millisecond"
  (declare (type isa.avm2:avm2 cpu) (type u16 base) (type u32 nargs first) (type u64 tv))
  (macrolet ((pick (i last)
               `(if (and (<= first ,i) (<= first ,last) (or (>= first 4) (< ,i 4)))
                    (date-arg cpu base nargs (- ,i first) (hle-avm1-date-get-field tv ,i))
                    (hle-avm1-date-get-field tv ,i))))
    (hle-date-clip
     (if (< first 4)
         (hle-date-make-date (hle-date-make-day (pick 0 2) (pick 1 2) (pick 2 2)) (hle-date-time-within-day tv 9))
         (hle-date-make-date (hle-date-day-f64 tv)
                             (hle-date-make-time (pick 4 7) (pick 5 7) (pick 6 7) (pick 7 7)))))))

(defun date-of-args (cpu base nargs)
  "the time of (year, month, day, hour, minute, second, millisecond) at BASE; a year below 100 is
   in the 20th century"
  (declare (type isa.avm2:avm2 cpu) (type u16 base) (type u32 nargs))
  (let ((y (date-arg cpu base nargs 0 +date-nan+)) (one (fconst :f64 1.0)))
    (declare (type u64 y one))
    (when (= (flt :f64 y (fconst :f64 100.0)) 1) (setq y (fadd :f64 :rne y (fconst :f64 1900.0))))
    (hle-date-clip
     (hle-date-make-date
      (hle-date-make-day y (date-arg cpu base nargs 1 0) (date-arg cpu base nargs 2 one))
      (hle-date-make-time (date-arg cpu base nargs 3 0) (date-arg cpu base nargs 4 0)
                          (date-arg cpu base nargs 5 0) (date-arg cpu base nargs 6 0))))))

;;; ---- the parser ----------------------------------------------------------------------------

(declaim (type s32 *dp-y* *dp-mo* *dp-d* *dp-h* *dp-mi* *dp-s* *dp-zone*))
(defparameter *dp-y* -1)
(defparameter *dp-mo* -1)
(defparameter *dp-d* -1)
(defparameter *dp-h* -1)
(defparameter *dp-mi* -1)
(defparameter *dp-s* -1)
(defparameter *dp-zone* 0)

(defun date-num (ea n)
  "the N decimal digits at EA -> the number, or -1"
  (declare (type u32 ea n))
  (let ((r 0))
    (declare (type s32 r))
    (when (or (= n 0) (> n 8)) (return-from date-num -1))
    (dotimes (i n)
      (let ((c (mem-read 8 (+ ea i))))
        (declare (type u32 c))
        (when (or (< c 48) (> c 57)) (return-from date-num -1))
        (setq r (+ (* r 10) (- (sext 32 c) 48)))))
    r))

(defmacro date-names (ea names)
  "the index of the three letters at EA in NAMES, or -1"
  `(cond ,@(loop for n in names for i from 0 collect `((bytes= ,ea ,n) ,i)) (t -1)))
(defun date-month-at (ea)
  (declare (type u32 ea))
  (date-names ea ("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec")))
(defun date-day-at (ea)
  (declare (type u32 ea))
  (date-names ea ("Sun" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat")))

(defun date-word (ea n)
  "take the word of N bytes at EA into the fields -> 1, or 0 if a date does not have it"
  (declare (type u32 ea n))
  (let ((num (date-num ea n)) (c2 (if (> n 2) (mem-read 8 (+ ea 2)) 0)) (c3 (if (> n 3) (mem-read 8 (+ ea 3)) 0)))
    (declare (type s32 num) (type u32 c2 c3))
    (cond
      ;; YYYY/MM/DD, MM/DD/YYYY and Mon/DD/YYYY
      ((and (>= n 10) (or (= c2 47) (= c3 47) (= (mem-read 8 (+ ea 4)) 47)))
       (when (or (>= *dp-y* 0) (>= *dp-mo* 0) (>= *dp-d* 0)) (return-from date-word 0))
       (cond
         ((and (= n 10) (= c2 47) (= (mem-read 8 (+ ea 5)) 47))
          (setq *dp-mo* (- (date-num ea 2) 1) *dp-d* (date-num (+ ea 3) 2) *dp-y* (date-num (+ ea 6) 4)))
         ((and (= n 10) (= (mem-read 8 (+ ea 4)) 47) (= (mem-read 8 (+ ea 7)) 47))
          (setq *dp-y* (date-num ea 4) *dp-mo* (- (date-num (+ ea 5) 2) 1) *dp-d* (date-num (+ ea 8) 2)))
         ((and (= n 11) (= c3 47) (= (mem-read 8 (+ ea 6)) 47))
          (setq *dp-mo* (date-month-at ea) *dp-d* (date-num (+ ea 4) 2) *dp-y* (date-num (+ ea 7) 4)))
         (t (return-from date-word 0)))
       (b2i (and (>= *dp-y* 0) (>= *dp-mo* 0) (>= *dp-d* 0))))
      ((and (= n 8) (= c2 58) (= (mem-read 8 (+ ea 5)) 58))
       (when (>= *dp-h* 0) (return-from date-word 0))
       (setq *dp-h* (date-num ea 2) *dp-mi* (date-num (+ ea 3) 2) *dp-s* (date-num (+ ea 6) 2))
       (b2i (and (>= *dp-h* 0) (>= *dp-mi* 0) (>= *dp-s* 0))))
      ((and (= n 3) (>= (date-day-at ea) 0)) 1)
      ((and (= n 3) (>= (date-month-at ea) 0)) (setq *dp-mo* (date-month-at ea)) 1)
      ((and (>= n 3) (or (bytes= ea "GMT") (bytes= ea "UTC")))
       (cond
         ((= n 3) 1)
         ((/= n 8) 0)
         (t (let ((h (date-num (+ ea 4) 2)) (m (date-num (+ ea 6) 2)))
              (declare (type s32 h m))
              (when (or (< h 0) (< m 0) (and (/= c3 43) (/= c3 45))) (return-from date-word 0))
              (setq *dp-zone* (if (= c3 45) (- (+ (* h 60) m)) (+ (* h 60) m)))
              1))))
      ((< num 0) 0)
      ((>= num 70)
       (when (>= *dp-y* 0) (return-from date-word 0))
       (setq *dp-y* (if (< num 100) (+ num 1900) num))
       1)
      ((>= *dp-d* 0) 0)
      (t (setq *dp-d* num) 1))))

(defun date-parse (s)
  "the time that the string record S names, or NaN"
  (declare (type u32 s))
  (let ((ea (+ s isa.avm2:+avm2-str-data+)) (n (hle-str-len s)) (i 0))
    (declare (type u32 ea n i))
    (setq *dp-y* -1 *dp-mo* -1 *dp-d* -1 *dp-h* -1 *dp-mi* -1 *dp-s* -1 *dp-zone* 0)
    (loop while (< i n) do
      (if (<= (mem-read 8 (+ ea i)) 32)
          (setq i (+ i 1))
          (let ((k i))
            (declare (type u32 k))
            (loop while (and (< i n) (> (mem-read 8 (+ ea i)) 32)) do (setq i (+ i 1)))
            (when (= (date-word (+ ea k) (- i k)) 0) (return-from date-parse +date-nan+)))))
    (when (or (< *dp-y* 0) (< *dp-mo* 0) (< *dp-d* 0)) (return-from date-parse +date-nan+))
    (macrolet ((num (x) `(int-to-f :f64 :rne (if (< ,x 0) 0 ,x))))
      (hle-date-clip
       (hle-date-make-date (hle-date-make-day (num *dp-y*) (num *dp-mo*) (num *dp-d*))
                           (hle-date-make-time (num *dp-h*)
                                               (fsub :f64 :rne (num *dp-mi*) (int-to-f :f64 :rne *dp-zone*))
                                               (num *dp-s*) 0))))))

;;; ---- the texts -----------------------------------------------------------------------------

(defun date-pad2 (cpu n)
  (declare (type isa.avm2:avm2 cpu) (type s32 n))
  (let ((s (isa.avm2:avm2-index-str cpu (wrap 32 n))))
    (declare (type u32 s))
    (if (< n 10) (vm2-cat cpu (lit "0") s) s)))

(defmacro date-pick-name (i names)
  `(case ,i ,@(loop for n in (butlast names) for k from 0 collect `(,k (lit ,n))) (t (lit ,(first (last names))))))

(defun date-text (cpu tv kind)
  "the text KIND of the time TV: 0 toString, 1 toUTCString, 2 toLocaleString, 3 toTimeString,
   4 toLocaleTimeString, 5 toDateString"
  (declare (type isa.avm2:avm2 cpu) (type u64 tv) (type u32 kind))
  (when (= (hle-date-nonfinite-p tv) 1) (return-from date-text (lit "Invalid Date")))
  (let* ((day (vm2-cat cpu (date-pick-name (hle-date-week-day tv) ("Sun" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat"))
                       (lit " ")))
         (year (vm2-cat cpu (if (< (hle-date-year-i32 tv) 0) (lit "-") (lit ""))
                        (isa.avm2:avm2-index-str cpu (wrap 32 (abs (hle-date-year-i32 tv))))))
         (clock (date-pad2 cpu (hle-date-hours tv))) (half (if (< (hle-date-hours tv) 12) (lit " AM") (lit " PM"))))
    (declare (type u32 day year clock half))
    (setq day (vm2-cat cpu day (date-pick-name (hle-date-month-i32 tv)
                                               ("Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec")))
          day (vm2-cat cpu (vm2-cat cpu day (lit " ")) (isa.avm2:avm2-index-str cpu (wrap 32 (hle-date-date-i32 tv))))
          day (vm2-cat cpu day (lit " "))
          clock (vm2-cat cpu (vm2-cat cpu clock (lit ":")) (date-pad2 cpu (hle-date-minutes tv)))
          clock (vm2-cat cpu (vm2-cat cpu clock (lit ":")) (date-pad2 cpu (hle-date-seconds tv))))
    (case kind
      (0 (vm2-cat cpu (vm2-cat cpu day clock) (vm2-cat cpu (lit " GMT+0000 ") year)))
      (1 (vm2-cat cpu (vm2-cat cpu day clock) (vm2-cat cpu (vm2-cat cpu (lit " ") year) (lit " UTC"))))
      (2 (vm2-cat cpu (vm2-cat cpu day year) (vm2-cat cpu (lit " ") (vm2-cat cpu clock half))))
      (3 (vm2-cat cpu clock (lit " GMT+0000")))
      (4 (vm2-cat cpu clock half))
      (t (vm2-cat cpu day year)))))

;;; ---- the names -----------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *date-names*
    '(("FullYear" 0) ("Month" 1) ("Date" 2) ("Day" 3) ("Hours" 4) ("Minutes" 5) ("Seconds" 6) ("Milliseconds" 7)))
  (defun date-name-cases (a method)
    (loop for (n i) in *date-names*
          for low = (concatenate 'string (string-downcase (subseq n 0 1)) (subseq n 1))
          collect `((or ,@(loop for s in (if method
                                             (list (concatenate 'string "get" n) (concatenate 'string "getUTC" n))
                                             (list low (concatenate 'string low "UTC")))
                                collect `(= ,a (lit ,s))))
                    ,i)
          when (and method (/= i 3))
            collect `((or (= ,a (lit ,(concatenate 'string "set" n))) (= ,a (lit ,(concatenate 'string "setUTC" n))))
                      ,(+ i 16)))))

(defun date-method (cpu a)
  "the field that the method named A reads, or the field and +DATE-SET+ that it sets, or +DATE-NONE+"
  (declare (type isa.avm2:avm2 cpu) (type u32 a))
  (macrolet ((cases () `(cond ,@(date-name-cases 'a t) (t +date-none+)))) (cases)))

(defun date-property (cpu a)
  "the field of the property named A, or +DATE-NONE+"
  (declare (type isa.avm2:avm2 cpu) (type u32 a))
  (macrolet ((cases () `(cond ,@(date-name-cases 'a nil) (t +date-none+)))) (cases)))

(defun date-store (cpu o tv)
  (declare (type isa.avm2:avm2 cpu) (type u32 o) (type u64 tv))
  (hle-mtx-setf cpu o *hle-time-str* (hle-date-clip tv))
  nil)

(defun date-construct (cpu o ridx nargs)
  "the constructor of Date"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u16 ridx))
  (date-store cpu o
              (cond
                ((or (= nargs 0) (= (tag-at (+ ridx 1)) isa.avm2:+t-undef+)) (int-to-f :f64 :rne *timer-clock*))
                ((> nargs 1) (date-of-args cpu ridx nargs))
                ((= (tag-at (+ ridx 1)) isa.avm2:+t-str+) (date-parse (wrap 32 (val-at (+ ridx 1)))))
                (t (date-arg cpu ridx nargs 0 +date-nan+))))
  nil)

(defun date-get (cpu o a)
  "the property named A of the Date O -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a))
  (let ((f (date-property cpu a)))
    (declare (type u32 f))
    (cond ((/= f +date-none+) (hle-avm2-get-ret cpu isa.avm2:+t-num+ (hle-avm1-date-get-field (date-time o) f)))
          ((= a (lit "time")) (hle-avm2-get-ret cpu isa.avm2:+t-num+ (date-time o)))
          ((= a (lit "timezoneOffset")) (hle-avm2-get-ret cpu isa.avm2:+t-num+ 0))
          (t 0))))

(defun date-set (cpu o a tag val)
  "a script gave the property A of the Date O the value (TAG, VAL)"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a) (type u8 tag) (type u64 val))
  (let ((f (date-property cpu a)) (sp (isa.avm2:avm2-sp cpu)))
    (declare (type u32 f) (type u16 sp))
    (when (or (/= f +date-none+) (= a (lit "time")))
      ;; the store left a property over the native one
      (avm2-obj-del-raw o (+ a isa.avm2:+avm2-str-data+) (hle-str-len a))
      (if (= f +date-none+)
          (date-store cpu o (isa.avm2:avm2-to-f64 tag val))
          (progn (avm2-push-rt cpu tag val)
                 (date-store cpu o (date-fields cpu (wrap 16 (- sp 1)) 1 f (date-time o)))
                 (setf (isa.avm2:avm2-sp cpu) sp)))))
  nil)

(declaim (type u8 *date-rt*) (type u64 *date-rv*))
(defparameter *date-rt* 0)
(defparameter *date-rv* 0)

(defun date-call (cpu o a base nargs)
  "the method named A of the Date O, or of the class if O is 0 -> 1 with the result in *DATE-RT*
   and *DATE-RV*, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a nargs) (type u16 base))
  (setq *date-rt* isa.avm2:+t-num+ *date-rv* 0)
  (when (= o 0)
    (cond ((= a (lit "UTC")) (setq *date-rv* (date-of-args cpu base nargs)))
          ((and (= a (lit "parse")) (> nargs 0))
           (let ((s (hle-avm2-val-to-str cpu (tag-at (+ base 1)) (val-at (+ base 1)))))
             (declare (type u32 s))
             (setq *date-rv* (if (= s 0) +date-nan+ (date-parse s)))))
          (t (return-from date-call 0)))
    (return-from date-call 1))
  (let ((f (date-method cpu a)) (tv (date-time o)) (text 255))
    (declare (type u32 f text) (type u64 tv))
    (cond
      ((< f +date-set+) (setq *date-rv* (hle-avm1-date-get-field tv f)))
      ((/= f +date-none+)
       (date-store cpu o (date-fields cpu base nargs (- f +date-set+) tv))
       (setq *date-rv* (date-time o)))
      ((or (= a (lit "getTime")) (= a (lit "valueOf"))) (setq *date-rv* tv))
      ((= a (lit "setTime"))
       (date-store cpu o (date-arg cpu base nargs 0 0))
       (setq *date-rv* (date-time o)))
      ((= a (lit "getTimezoneOffset")) nil)
      (t
       (setq text (cond ((or (= a (lit "toString")) (= a (lit "toJSON"))) 0)
                        ((= a (lit "toUTCString")) 1)
                        ((= a (lit "toLocaleString")) 2)
                        ((= a (lit "toTimeString")) 3)
                        ((= a (lit "toLocaleTimeString")) 4)
                        ((or (= a (lit "toDateString")) (= a (lit "toLocaleDateString"))) 5)
                        (t (return-from date-call 0))))
       (setq *date-rt* isa.avm2:+t-str+ *date-rv* (wrap 64 (date-text cpu tv text)))))
    1))
