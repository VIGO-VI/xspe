;;;; gc.lisp - when the AVM2 heap is collected, and what keeps an object alive.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The heap is src/lib/gcheap.lisp. A script runs in RT-SLICE, or in VM2-FINISH and
;;;; HLE-SWF-VM-EXEC when a native function calls it. Each of these asks RT-GC-POINT before it
;;;; goes on: no native function is at work above it. Those below it hold blocks in their
;;;; variables, for which they bracket the run with GCH-ENTER and GCH-LEAVE.
;;;;
;;;; The roots are the stacks and registers of the machine, the words that it caches in the
;;;; ABC indexes, the display list and every global variable.

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; large tables, or tables of another heap, that RT-MARK-GLOBALS leaves out
  (defparameter *gc-no-roots*
    '(*dl* *hle-swf-save-dl* *mv-obj*           ; RT-TRACE-CLIPS reads the entries in use
      *hle-swf-sv-ch-slot* *rt-sym-of*          ; numbers of characters and of symbols
      *se-next* *se-live* *se-cx* *se-step* *row-next* ; numbers of edges and slopes
      *vf-slot* *vf-num* *vf-ea* *vf-len*       ; video frame indices and guest addresses
      *ns-len* *ns-cur* *ns-ts* *ns-dur* *ns-acodec* *ns-vcodec* ; NetStream counters/codes
      *dr-fcol* *dr-lcol* *dr-fmat*             ; colours and matrices
      *avm1-tf-span-v*                          ; the text formats of AVM1's own heap
      *hle-swf-avm1-sv-vals* *hle-swf-avm1-sv-rvals*)) ; the nested AVM1 machines have their own heaps

  (defun gc-root-array-p (v)
    "true if the elements of the array V can be addresses"
    (and (arrayp v)
         (equal (array-dimensions v) (list (length v)))
         (member (array-element-type v) '((unsigned-byte 32) (unsigned-byte 64)) :test #'equal)))

  (defun gc-globals ()
    "the globals that this build has and that can hold addresses"
    (loop for s in *flash-globals*
          when (and (boundp s) (not (member s *gc-no-roots*))
                    (or (integerp (symbol-value s)) (gc-root-array-p (symbol-value s))))
            collect s)))

(defmacro gc-mark-all-globals ()
  "GCH-MARK the words of each global of *FLASH-GLOBALS*"
  (let ((large (loop for s in (gc-globals)
                     for v = (symbol-value s)
                     when (and (arrayp v) (> (length v) 262144)) collect (list s (length v)))))
    (when large
      (error "large tables: read the part in use, or add them to *GC-NO-ROOTS*: ~S" large)))
  `(progn
     ,@(loop for s in (gc-globals)
             for v = (symbol-value s)
             collect (if (integerp v)
                         `(gch-mark (wrap 32 ,s))
                         `(dotimes (i ,(length v)) (gch-mark (wrap 32 (aref ,s i))))))))

(defun rt-mark-globals ()
  (gc-mark-all-globals)
  nil)

(defun rt-mark-cpu (cpu)
  "the stacks and registers"
  (declare (type isa.avm2:avm2 cpu))
  ;; below a native function's call, the frames of its caller can lie above SP and SC
  (let ((n (if (= *gch-floor* 0) (+ (isa.avm2:avm2-sp cpu) isa.avm2:+link-slots+) 65536))
        (m (if (= *gch-floor* 0) (isa.avm2:avm2-sc cpu) 4096)))
    (declare (type u32 n m))
    (when (> n 65536) (setq n 65536))
    (dotimes (i n) (gch-mark (wrap 32 (aref (isa.avm2:avm2-vals cpu) i))))
    (dotimes (i m) (gch-mark (wrap 32 (aref (isa.avm2:avm2-svals cpu) i)))))
  (gch-mark (isa.avm2:avm2-abc cpu))
  (gch-mark (isa.avm2:avm2-cls cpu))
  (gch-mark (isa.avm2:avm2-chain cpu))
  (gch-mark (isa.avm2:avm2-globals cpu))
  (gch-mark (isa.avm2:avm2-array-class cpu))
  (gch-mark (isa.avm2:avm2-pc cpu))             ; the code of a loaded SWF is in the heap
  (gch-mark (isa.avm2:avm2-mth cpu))
  (gch-mark (isa.avm2:avm2-xarg cpu))
  (gch-mark (wrap 32 (isa.avm2:avm2-xval cpu)))
  nil)

(defmacro gc-mark-field (ix n tab size field)
  "the word FIELD of each of the entries that the ABC index IX has in its table TAB"
  `(let ((n (mem-read 32 (+ ,ix ,n))) (tab (mem-read 32 (+ ,ix ,tab))))
     (declare (type u32 n tab))
     (dotimes (i n) (gch-mark (mem-read 32 (+ tab (* i ,size) ,field))))))

(defun rt-mark-unit (ix)
  "what the machine cached in the ABC index IX, unless it is a block of the heap, which is read whole"
  (declare (type u32 ix))
  (when (and (>= ix +rt-abcix+) (< ix +rt-heap+))
    (gch-mark (mem-read 32 (+ ix abc-ix-dom)))
    (gc-mark-field ix abc-ix-nstr abc-ix-strs abc-str-size abc-s-run)
    (gc-mark-field ix abc-ix-nns abc-ix-nss abc-ns-size abc-ns-run)
    (gc-mark-field ix abc-ix-nmn abc-ix-mns abc-mn-size abc-mn-run)
    (gc-mark-field ix abc-ix-nscript abc-ix-scripts abc-scr-size abc-sc-run)
    (gc-mark-field ix abc-ix-nbody abc-ix-bodies abc-body-size abc-b-run))
  nil)

(defun rt-mark-main-units ()
  "the units of the movie itself, which stand in a row, also while a loaded SWF has *RT-ABCS*"
  (dotimes (u *rt-main-abc-n*)
    (rt-mark-unit (aref *rt-main-abcs* u)))
  nil)

(defmacro gc-mark-entries (table used count)
  "the display entries in TABLE of the timelines for which USED is 1"
  `(dotimes (mid +mv-max+)
     (when (= (aref ,used mid) 1)
       (let ((base (* mid +mv-dl-max+ +dl-size+)))
         (declare (type u32 base))
         (dotimes (i (* (aref ,count mid) +dl-size+))
           (gch-mark (aref ,table (+ base i))))))))

(declaim (type (simple-array u8 (2048)) *mv-kept*) (type u32 *mv-made* *mv-spare*))
(defparameter *mv-kept* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *mv-spare* (floor +mv-max+ 2)) ; the clips to make before a collection for their slots

(defun rt-trace-clips ()
  "GCH-TRACE, and mark the display entries of each clip whose object is kept: a clip that no script
   and no other clip holds goes, with its children"
  (dotimes (m +mv-max+) (setf (aref *mv-kept* m) 0))
  (loop
    (let ((more 0))
      (declare (type u32 more))
      (gch-trace)
      (dotimes (m +mv-max+)
        (when (and (= (aref *mv-used* m) 1) (= (aref *mv-kept* m) 0)
                   (or (= m 0) (= (aref *mv-obj* m) 0) (= (gch-live-p (aref *mv-obj* m)) 1)))
          (setf (aref *mv-kept* m) 1)
          (setq more 1)
          (gch-mark (aref *mv-obj* m))
          (dotimes (i (* (aref *mv-count* m) +dl-size+))
            (gch-mark (aref *dl* (+ (dl-base (wrap 16 m)) i))))))
      (when (= more 0) (return))))
  nil)

(defun rt-free-clips ()
  "after a collection: free the slots of the clips that it did not keep"
  (macrolet ((each-lost (&body body)
               `(dotimes (m +mv-max+)
                  (when (and (= (aref *mv-used* m) 1) (= (aref *mv-kept* m) 0)) ,@body))))
    ;; their objects are gone already
    (each-lost
      (setf (aref *mv-obj* m) 0)
      (dotimes (i +mv-dl-max+)
        (setf (aref *dl* (+ (dl-base (wrap 16 m)) (* i +dl-size+) +dl-obj+)) 0)))
    (each-lost (mv-free (wrap 16 m))))
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (m +mv-max+) (setq n (+ n (aref *mv-used* m))))
    (setq *mv-made* 0 *mv-spare* (max 16 (floor (- +mv-max+ n) 2))))
  nil)

(declaim (notinline hle-mark-saved-display hle-cast-sweep))
(defun hle-mark-saved-display ()
  nil)

(defun hle-cast-sweep ()
  nil)

(defun rt-collect (cpu)
  "free the blocks that nothing holds"
  (declare (type isa.avm2:avm2 cpu))
  (gch-begin)
  (rt-mark-cpu cpu)
  (rt-mark-main-units)
  (hle-mark-saved-display)
  (rt-mark-globals)
  (rt-trace-clips)
  (isa.avm2:avm2-atom-sweep)
  (hle-cast-sweep)
  (gch-end)
  (rt-free-clips)
  nil)

(defun rt-gc-point (cpu)
  "collect if it is worth its time"
  (declare (type isa.avm2:avm2 cpu))
  (when (or (= (gch-due-p) 1) (and (> *mv-made* *mv-spare*) (= *gch-floor* 0))) (rt-collect cpu))
  nil)
