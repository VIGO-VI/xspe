;;;; gcheap.lisp - a guest heap whose unreachable blocks are used again.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; For a virtual machine whose program never frees a block. The heap is cut into pages of
;;;; 16 KiB. A page holds blocks of one size and one kind, or a large block takes whole pages.
;;;; A block never moves, so its address can be a hash key or a cached word.
;;;;
;;;; The marker is conservative: any aligned word of a root or of a block that lies in the
;;;; heap keeps the block that it points into, also when it points inside. The kind says
;;;; which words of a block can be addresses:
;;;;   GCH-WORDS  all of them, in little-endian order
;;;;   GCH-BYTES  none (bytes, pixels, samples)
;;;;   GCH-LINK   the third one, little-endian (a string: its length, its hash, a link, its text).
;;;;              A hash is a random number, which would keep a block by chance
;;;;   GCH-WORDS-BE  all of them, in big-endian order
;;;; A block holds words of one order: a small number that is read in the other one looks like
;;;; an address, and 10 would keep whatever lies at #x0A000000.
;;;;
;;;; The heap never collects on its own, because code that runs may hold an address in a local
;;;; variable. The machine asks at a place where that is not so:
;;;;   (when (= (gch-due-p) 1)
;;;;     (gch-begin)
;;;;     (gch-mark WORD) ...           each root
;;;;     (gch-trace)
;;;;     ...                           (gch-live-p EA) tells a weak table what it may keep
;;;;     (gch-end))
;;;;
;;;; A machine that runs the program from inside a native function brackets that run with
;;;; GCH-ENTER and GCH-LEAVE. The native can hold any block that was there when it called, so
;;;; a collection inside the bracket keeps every page that was in use at GCH-ENTER, with all
;;;; that its blocks point to, and frees only what came later. Such a collection happens only
;;;; when the heap runs short (*GCH-WANT*), as it leaves the older garbage.

(in-package :lib)

(defconstant gch-words 0)
(defconstant gch-bytes 1)
(defconstant gch-link 2)
(defconstant gch-words-be 3)
(defconstant +gch-kinds+ 4)

(defconstant +gch-page+ 16384)
(defconstant +gch-max-pages+ 49152)     ; 768 MiB
(defconstant +gch-page-words+ 32)       ; words of one page's block bits: a block has 16 bytes at least
(defconstant +gch-bits+ (* +gch-max-pages+ +gch-page-words+))
(defconstant +gch-small+ 8192)          ; the largest block that shares a page
(defconstant +gch-stack+ 65536)
(defconstant +gch-none+ #xFFFFFFFF)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *gch-size-list*
    ;; 16 bytes apart, then four to a doubling, then the largest that fit 6, 5, 4, 3 and 2 times
    '(16 32 48 64 80 96 112 128 160 192 224 256 320 384 448 512 640 768 896 1024 1360 1632 2048
      2720 3264 4096 5456 8192))
  (defun gch-u32-table (list)
    (make-array (length list) :element-type '(unsigned-byte 32) :initial-contents list)))

(defconstant +gch-sizes+ (length *gch-size-list*))
;; what a page is: 0 free, a size class plus 1, the first page of a large block or a later one
(defconstant +gch-large+ 254)
(defconstant +gch-tail+ 255)

(defparameter *gch-size* (gch-u32-table *gch-size-list*))
(defparameter *gch-count* (gch-u32-table (mapcar (lambda (s) (floor +gch-page+ s)) *gch-size-list*)))
;; exact reciprocal ceil(2^32 / s) for every offset in [0, +gch-page+)
(defparameter *gch-recip*
  (gch-u32-table (mapcar (lambda (s) (ceiling (ash 1 32) s)) *gch-size-list*)))
;; the size class of N bytes, at (N+15)/16
(defparameter *gch-class-of*
  (make-array 513 :element-type '(unsigned-byte 8)
                  :initial-contents (loop for i from 0 to 512
                                          collect (position-if (lambda (s) (>= s (* 16 i))) *gch-size-list*))))

(defparameter *gch-what* (make-array +gch-max-pages+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *gch-kind* (make-array +gch-max-pages+ :element-type '(unsigned-byte 8) :initial-element 0))
;; the pages of a large block at its first page, the distance to that page at a later one
(defparameter *gch-span* (make-array +gch-max-pages+ :element-type '(unsigned-byte 32) :initial-element 0))
;; the epoch in which a page came into use
(defparameter *gch-born* (make-array +gch-max-pages+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *gch-used-bits* (make-array +gch-bits+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *gch-mark-bits* (make-array +gch-bits+ :element-type '(unsigned-byte 32) :initial-element 0))
;; for each size class and kind: the page that gives blocks now, its next block, and the page
;; from which the search for another one goes on
(defparameter *gch-cur* (make-array (* +gch-kinds+ +gch-sizes+) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *gch-next* (make-array (* +gch-kinds+ +gch-sizes+) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *gch-walk* (make-array (* +gch-kinds+ +gch-sizes+) :element-type '(unsigned-byte 32) :initial-element 0))
;; blocks that are marked and not read yet: the page times 1024, plus the block's number
(defparameter *gch-todo* (make-array +gch-stack+ :element-type '(unsigned-byte 32) :initial-element 0))

(declaim (type u32 *gch-lo* *gch-room* *gch-pages* *gch-free* *gch-rover* *gch-epoch* *gch-floor*
               *gch-todo-n* *gch-lost* *gch-want* *gch-runs* *gch-least*)
         (type u64 *gch-fresh* *gch-limit* *gch-live*))
(defparameter *gch-lo* 0)
(defparameter *gch-room* 0)             ; bytes
(defparameter *gch-pages* 0)
(defparameter *gch-free* 0)             ; pages
(defparameter *gch-rover* 0)            ; where the search for a free page goes on
(defparameter *gch-epoch* 0)
(defparameter *gch-floor* 0)            ; the epoch of the innermost GCH-ENTER, 0 outside all of them
(defparameter *gch-todo-n* 0)
(defparameter *gch-lost* 0)             ; 1 when *GCH-TODO* had no room for a block
(defparameter *gch-want* 0)             ; 1 when a run of the program must stop for a collection
(defparameter *gch-runs* 0)             ; collections since GCH-INIT
(defparameter *gch-fresh* 0)            ; bytes given out since the last collection
(defparameter *gch-limit* 0)            ; the FRESH at which a collection is due
(defparameter *gch-live* 0)             ; bytes that the last collection found reachable
(defparameter *gch-least* #x2000000)    ; the least limit that a roomy heap has: 32 MiB

(defun gch-set-limit ()
  "a collection is due after as many new bytes as there are reachable ones, but before half of
   the free room is gone"
  (let ((free (* (wrap 64 *gch-free*) (floor +gch-page+ 2)))
        (n (if (> *gch-live* *gch-least*) *gch-live* (wrap 64 *gch-least*))))
    (declare (type u64 free n))
    (setq *gch-limit* (if (> n free) free n))
    nil))

(defun gch-rewind ()
  "let every size class search its pages from the first one again"
  (dotimes (k (* +gch-kinds+ +gch-sizes+))
    (setf (aref *gch-cur* k) +gch-none+ (aref *gch-next* k) 0 (aref *gch-walk* k) 0))
  nil)

(defun gch-init (lo hi)
  "an empty heap in [LO, HI), LO being 16-aligned"
  (declare (type u32 lo hi))
  (let ((n (floor (- hi lo) +gch-page+)))
    (declare (type u32 n))
    (when (> n +gch-max-pages+) (setq n +gch-max-pages+))
    (dotimes (p (if (> *gch-pages* n) *gch-pages* n))
      ;; a free page has no block bits
      (when (/= (aref *gch-what* p) 0)
        (setf (aref *gch-what* p) 0)
        (dotimes (i +gch-page-words+)
          (setf (aref *gch-used-bits* (+ (* p +gch-page-words+) i)) 0))))
    (setq *gch-lo* lo *gch-room* (wrap 32 (* n +gch-page+)) *gch-pages* n *gch-free* n
          *gch-rover* 0 *gch-epoch* 0 *gch-floor* 0 *gch-todo-n* 0 *gch-lost* 0 *gch-want* 0
          *gch-runs* 0 *gch-fresh* 0 *gch-live* 0)
    (gch-rewind)
    (gch-set-limit)
    nil))

;;; ---- allocation -------------------------------------------------------------------

(defun gch-find-pages (n)
  "the first of N free pages in a row, or +GCH-NONE+"
  (declare (type u32 n))
  (when (> n *gch-free*) (return-from gch-find-pages +gch-none+))
  (let ((p *gch-rover*) (run 0) (left (+ *gch-pages* n)))
    (declare (type u32 p run left))
    (loop
      (when (= left 0) (return +gch-none+))
      (setq left (- left 1))
      (when (>= p *gch-pages*) (setq p 0 run 0))
      (setq run (if (= (aref *gch-what* p) 0) (+ run 1) 0)
            p (+ p 1))
      (when (= run n)
        (setq *gch-rover* p)
        (return (- p n))))))

(defun gch-clear (ea n)
  "write zeros in the N bytes at EA, both multiples of 16"
  (declare (type u32 ea n))
  (dotimes (i (ash n -3))
    (mem-write 64 (wrap 32 (+ ea (* 8 i))) 0))
  nil)

(defun gch-count-bytes (n)
  "N more bytes are in use"
  (declare (type u32 n))
  (setq *gch-fresh* (+ *gch-fresh* n))
  ;; past the limit the machine collects where nothing is held, and only a heap that goes on
  ;; to grow stops the program inside a native function
  (when (> *gch-fresh* (+ *gch-limit* (ash *gch-limit* -1))) (setq *gch-want* 1))
  nil)

(defun gch-alloc-large (bytes kind)
  "whole pages for BYTES -> their address, or 0"
  (declare (type u32 bytes) (type u8 kind))
  (when (> bytes *gch-room*) (return-from gch-alloc-large 0))
  (let* ((n (floor (+ bytes (- +gch-page+ 1)) +gch-page+))
         (p (gch-find-pages n)))
    (declare (type u32 n p))
    (when (= p +gch-none+) (return-from gch-alloc-large 0))
    (setf (aref *gch-what* p) +gch-large+
          (aref *gch-kind* p) kind
          (aref *gch-span* p) n
          (aref *gch-born* p) *gch-epoch*
          (aref *gch-used-bits* (* p +gch-page-words+)) 1)
    (loop for i of-type u32 from 1 below n do
      (setf (aref *gch-what* (+ p i)) +gch-tail+
            (aref *gch-span* (+ p i)) i))
    (setq *gch-free* (- *gch-free* n))
    (let ((ea (wrap 32 (+ *gch-lo* (* p +gch-page+)))))
      (declare (type u32 ea))
      (gch-clear ea (wrap 32 (* n +gch-page+)))
      (gch-count-bytes (wrap 32 (* n +gch-page+)))
      ea)))

(defun gch-alloc-bytes-uninit (bytes)
  "BYTES of raw gch-bytes (caller must overwrite [0, BYTES)) -> address, or 0"
  (declare (type u32 bytes))
  (when (<= bytes +gch-small+)
    (return-from gch-alloc-bytes-uninit (gch-alloc bytes gch-bytes)))
  (when (> bytes *gch-room*) (return-from gch-alloc-bytes-uninit 0))
  (let* ((n (floor (+ bytes (- +gch-page+ 1)) +gch-page+))
         (p (gch-find-pages n)))
    (declare (type u32 n p))
    (when (= p +gch-none+) (return-from gch-alloc-bytes-uninit 0))
    (setf (aref *gch-what* p) +gch-large+
          (aref *gch-kind* p) gch-bytes
          (aref *gch-span* p) n
          (aref *gch-born* p) *gch-epoch*
          (aref *gch-used-bits* (* p +gch-page-words+)) 1)
    (loop for i of-type u32 from 1 below n do
      (setf (aref *gch-what* (+ p i)) +gch-tail+
            (aref *gch-span* (+ p i)) i))
    (setq *gch-free* (- *gch-free* n))
    (let* ((total (wrap 32 (* n +gch-page+)))
           (ea (wrap 32 (+ *gch-lo* (* p +gch-page+))))
           (tail-start (logand (+ bytes 7) #xFFFFFFF8)))
      (declare (type u32 total ea tail-start))
      (when (< tail-start total)
        (gch-clear (wrap 32 (+ ea tail-start)) (wrap 32 (- total tail-start))))
      (gch-count-bytes total)
      ea)))

(defun gch-next-page (k class kind)
  "another page for the blocks of CLASS and KIND, whose place in the tables is K -> 1, or 0"
  (declare (type u32 k class) (type u8 kind))
  (let ((w (aref *gch-walk* k)) (what (+ class 1)))
    (declare (type u32 w what))
    (loop while (and (< w *gch-pages*)
                     (not (and (= (aref *gch-what* w) what) (= (aref *gch-kind* w) kind)))) do
      (setq w (+ w 1)))
    (when (>= w *gch-pages*)
      (setf (aref *gch-walk* k) w)
      (setq w (gch-find-pages 1))
      (when (= w +gch-none+) (return-from gch-next-page 0))
      (setf (aref *gch-what* w) (wrap 8 what)
            (aref *gch-kind* w) kind
            (aref *gch-born* w) *gch-epoch*)
      (setq *gch-free* (- *gch-free* 1))
      (setf (aref *gch-cur* k) w (aref *gch-next* k) 0)
      (return-from gch-next-page 1))
    (setf (aref *gch-walk* k) (+ w 1) (aref *gch-cur* k) w (aref *gch-next* k) 0)
    1))

(defun gch-in-use ()
  "the bytes of the pages that hold blocks"
  (wrap 32 (* (- *gch-pages* *gch-free*) +gch-page+)))

(defun gch-alloc (bytes kind)
  "BYTES of zeros, 16-aligned, that hold what KIND says -> their address, or 0"
  (declare (type u32 bytes) (type u8 kind))
  (when (> bytes +gch-small+) (return-from gch-alloc (gch-alloc-large bytes kind)))
  (let* ((class (aref *gch-class-of* (ash (+ bytes 15) -4)))
         (k (+ (* +gch-kinds+ class) kind))
         (count (aref *gch-count* class))
         (size (aref *gch-size* class)))
    (declare (type u32 class k count size))
    (loop
      (let ((p (aref *gch-cur* k)) (i (aref *gch-next* k)))
        (declare (type u32 p i))
        (when (/= p +gch-none+)
          (loop while (< i count) do
            (let* ((at (+ (* p +gch-page-words+) (ash i -5)))
                   (w (aref *gch-used-bits* at)))
              (declare (type u32 at w))
              (cond ((= w #xFFFFFFFF) (setq i (* 32 (+ (ash i -5) 1))))
                    ((= (logand (ash w (- (logand i 31))) 1) 1) (setq i (+ i 1)))
                    (t
                     (setf (aref *gch-used-bits* at) (logior w (wrap 32 (ash 1 (logand i 31))))
                           (aref *gch-next* k) (+ i 1))
                     (let ((ea (wrap 32 (+ *gch-lo* (* p +gch-page+) (* i size)))))
                       (declare (type u32 ea))
                       (gch-clear ea size)
                       (gch-count-bytes size)
                       (return-from gch-alloc ea)))))))
        (when (= (gch-next-page k class kind) 0) (return 0))))))

;;; ---- runs of the program inside a native function -----------------------------------

(defun gch-enter ()
  "a native function starts to run the program -> what GCH-LEAVE takes"
  (let ((old *gch-floor*))
    (declare (type u32 old))
    (setq *gch-epoch* (wrap 32 (+ *gch-epoch* 1))
          *gch-floor* *gch-epoch*)
    old))

(defun gch-leave (old)
  "that run ended"
  (declare (type u32 old))
  (setq *gch-floor* old)
  nil)

(defun gch-due-p ()
  "1 if a collection is worth its time here"
  (if (= *gch-floor* 0)
      (b2i (or (= *gch-want* 1) (> *gch-fresh* *gch-limit*)))
      *gch-want*))

;;; ---- collection --------------------------------------------------------------------

(defun gch-mark-block (p i)
  "block I of page P is reachable"
  (declare (type u32 p i))
  (let* ((at (+ (* p +gch-page-words+) (ash i -5)))
         (bit (wrap 32 (ash 1 (logand i 31))))
         (w (aref *gch-mark-bits* at)))
    (declare (type u32 at bit w))
    (when (and (= (logand w bit) 0) (/= (logand (aref *gch-used-bits* at) bit) 0))
      (setf (aref *gch-mark-bits* at) (logior w bit))
      (when (/= (aref *gch-kind* p) gch-bytes)
        (if (= *gch-todo-n* +gch-stack+)
            (setq *gch-lost* 1)
            (progn (setf (aref *gch-todo* *gch-todo-n*) (+ (* p 1024) i))
                   (setq *gch-todo-n* (+ *gch-todo-n* 1)))))))
  nil)

(defun gch-mark (word)
  "keep the block that WORD points into, if it does"
  (declare (type u32 word))
  (let ((off (wrap 32 (- word *gch-lo*))))
    (declare (type u32 off))
    (when (< off *gch-room*)
      (let* ((p (ash off -14)) (what (aref *gch-what* p)))
        (declare (type u32 p what))
        (cond ((= what 0) nil)
              ((= what +gch-large+) (gch-mark-block p 0))
              ((= what +gch-tail+) (gch-mark-block (- p (aref *gch-span* p)) 0))
              (t
               (let* ((cls (- what 1))
                      (in-page (logand off (- +gch-page+ 1)))
                      (i (wrap 32 (ash (* (wrap 64 in-page) (wrap 64 (aref *gch-recip* cls))) -32))))
                 (declare (type u32 cls in-page i))
                 (when (< i (aref *gch-count* cls)) (gch-mark-block p i))))))))
  nil)

(defun gch-mark-range (ea bytes)
  "GCH-MARK each little-endian word of the BYTES at EA, both multiples of 4"
  (declare (type u32 ea bytes))
  (let ((lo *gch-lo*)
        (room *gch-room*)
        (i 0))
    (declare (type u32 lo room i))
    (loop while (<= (+ i 8) bytes) do
      (let* ((q (mem-read 64 (wrap 32 (+ ea i)) :le))
             (w0 (wrap 32 q))
             (w1 (wrap 32 (ash q -32))))
        (declare (type u64 q) (type u32 w0 w1))
        (when (< (wrap 32 (- w0 lo)) room) (gch-mark w0))
        (when (< (wrap 32 (- w1 lo)) room) (gch-mark w1)))
      (setq i (+ i 8)))
    (when (< i bytes)
      (let ((w (le32 (wrap 32 (+ ea i)))))
        (declare (type u32 w))
        (when (< (wrap 32 (- w lo)) room) (gch-mark w)))))
  nil)

(defun gch-mark-range-be (ea bytes)
  "GCH-MARK-RANGE for big-endian words"
  (declare (type u32 ea bytes))
  (dotimes (i (ash bytes -2))
    (let ((w (mem-read 32 (wrap 32 (+ ea (* 4 i))))))
      (declare (type u32 w))
      (when (< (wrap 32 (- w *gch-lo*)) *gch-room*) (gch-mark w))))
  nil)

(defun gch-read-block (p i)
  "mark what block I of page P points to"
  (declare (type u32 p i))
  (let* ((what (aref *gch-what* p))
         (large (b2i (= what +gch-large+)))
         (size (if (= large 1) (wrap 32 (* (aref *gch-span* p) +gch-page+)) (aref *gch-size* (- what 1))))
         (ea (wrap 32 (+ *gch-lo* (* p +gch-page+) (if (= large 1) 0 (* i size))))))
    (declare (type u32 what large size ea))
    (case (aref *gch-kind* p)
      (0 (gch-mark-range ea size))
      (2 (gch-mark-range (wrap 32 (+ ea 8)) 4))
      (3 (gch-mark-range-be ea size))
      (t nil)))
  nil)

(defun gch-drain ()
  "read the marked blocks until none is left"
  (loop while (> *gch-todo-n* 0) do
    (setq *gch-todo-n* (- *gch-todo-n* 1))
    (let ((e (aref *gch-todo* *gch-todo-n*)))
      (declare (type u32 e))
      (gch-read-block (ash e -10) (logand e 1023))))
  nil)

(defun gch-begin ()
  "start a collection, in which nothing is marked"
  (dotimes (p *gch-pages*)
    (when (/= (aref *gch-what* p) 0)
      (dotimes (i +gch-page-words+)
        (setf (aref *gch-mark-bits* (+ (* p +gch-page-words+) i)) 0))))
  (setq *gch-todo-n* 0 *gch-lost* 0)
  nil)

(defmacro gch-do-blocks ((p i table &optional (when-page t)) &body body)
  "BODY for each block I whose bit is set in TABLE, of each page P in use for which WHEN-PAGE holds"
  (let ((k (gensym "K")) (b (gensym "B")) (w (gensym "W")))
    `(dotimes (,p *gch-pages*)
       (when (and (/= (aref *gch-what* ,p) 0) (/= (aref *gch-what* ,p) +gch-tail+) ,when-page)
         (dotimes (,k +gch-page-words+)
           (let ((,w (aref ,table (+ (* ,p +gch-page-words+) ,k))))
             (declare (type u32 ,w))
             (when (/= ,w 0)
               (dotimes (,b 32)
                 (when (= (logand (ash ,w (- ,b)) 1) 1)
                   (let ((,i (+ (* 32 ,k) ,b)))
                     (declare (type u32 ,i))
                     ,@body))))))))))

(defun gch-trace ()
  "mark all that the marked blocks reach, and in GCH-ENTER all that an older page holds"
  (gch-drain)
  (when (/= *gch-floor* 0)
    (gch-do-blocks (p i *gch-used-bits* (< (aref *gch-born* p) *gch-floor*))
      (gch-mark-block p i)
      (gch-drain)))
  ;; a block that found no room in *GCH-TODO* is marked but not read
  (loop while (= *gch-lost* 1) do
    (setq *gch-lost* 0)
    (gch-do-blocks (p i *gch-mark-bits*)
      (gch-read-block p i)
      (gch-drain)))
  nil)

(defun gch-live-p (ea)
  "after GCH-TRACE: 1 if the block at EA is kept"
  (declare (type u32 ea))
  (let ((off (wrap 32 (- ea *gch-lo*))))
    (declare (type u32 off))
    (when (>= off *gch-room*) (return-from gch-live-p 1))
    (let* ((p (ash off -14)) (what (aref *gch-what* p)) (i 0))
      (declare (type u32 p what i))
      (when (= what 0) (return-from gch-live-p 0))
      (cond ((= what +gch-tail+) (setq p (- p (aref *gch-span* p))))
            ((/= what +gch-large+)
             (setq i (floor (logand off (- +gch-page+ 1)) (aref *gch-size* (- what 1))))))
      (logand (ash (aref *gch-mark-bits* (+ (* p +gch-page-words+) (ash i -5))) (- (logand i 31))) 1))))

(defun gch-end ()
  "free every block that is not marked"
  (setq *gch-live* 0)
  (dotimes (p *gch-pages*)
    (let ((what (aref *gch-what* p)) (n 0) (base (* p +gch-page-words+)))
      (declare (type u32 what n base))
      (when (and (/= what 0) (/= what +gch-tail+))
        (dotimes (k +gch-page-words+)
          (let ((w (aref *gch-mark-bits* (+ base k))))
            (declare (type u32 w))
            (setf (aref *gch-used-bits* (+ base k)) w)
            (setq n (+ n (logcount w)))))
        (let ((span (if (= what +gch-large+) (aref *gch-span* p) 1)))
          (declare (type u32 span))
          (if (= n 0)
              (progn
                (dotimes (i span) (setf (aref *gch-what* (+ p i)) 0))
                (setq *gch-free* (+ *gch-free* span)))
              (setq *gch-live* (+ *gch-live*
                                  (if (= what +gch-large+)
                                      (* (wrap 64 span) +gch-page+)
                                      (* (wrap 64 n) (aref *gch-size* (- what 1)))))))))
      ;; nothing is held outside GCH-ENTER, so all pages are of one age again
      (when (= *gch-floor* 0) (setf (aref *gch-born* p) 0))))
  (when (= *gch-floor* 0) (setq *gch-epoch* 0))
  (setq *gch-want* 0 *gch-fresh* 0 *gch-rover* 0 *gch-runs* (+ *gch-runs* 1))
  (gch-rewind)
  (gch-set-limit)
  nil)
