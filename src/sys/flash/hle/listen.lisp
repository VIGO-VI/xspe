;;;; listen.lisp - the event listeners of AVM2 objects.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A dispatcher holds its own listeners in a hidden property, so they go with it, and a dispatch
;;;; reads no others. The property is the address of a block of big-endian words: the number of
;;;; listeners, then for each its event type, its function, 1 for the capture phase, and its
;;;; priority. The listeners stand in the order in which they are called. A block never changes:
;;;; an added or removed listener makes a new one, so DO-LISTENERS sees those that were there when
;;;; it started.
;;;;
;;;; A broadcast event (enterFrame and the like) goes to each display object that ever listened to
;;;; it, on the stage or not, in the order of their first listeners [RUFFLE core/src/avm2.rs,
;;;; register_broadcast_listener]. That list keeps no object alive.

(in-package :sys.flash)

(defconstant +listen-size+ 16)
(defconstant +cast-size+ 8)

(declaim (type u32 *listen-any* *cast-tab* *cast-n* *cast-cap*))
(defparameter *listen-any* 0)           ; 1 once a script added a listener
(defparameter *cast-tab* 0)             ; the block of the broadcast list: pairs of a type's number and an object
(defparameter *cast-n* 0)
(defparameter *cast-cap* 0)

(defun listen-block (o)
  "the block of the listeners of O, or 0"
  (declare (type u32 o))
  (let ((cpu *rt-avm2*))
    (declare (type isa.avm2:avm2 cpu))
    (if (or (= o 0) (= *listen-any* 0)) 0 (hle-obj-get-int o (lit "listeners of")))))

(defun hle-listener-same-key (a b)
  "1 if two event type string objects have the same bytes"
  (declare (type u32 a b))
  (if (or (= a 0) (= b 0)) 0 (isa.avm2:avm2-str-eq a b)))

(defmacro do-listeners ((fn cap o typ) &body body)
  "BODY for each listener that O has for the event type TYP, with its function in FN and 1 in CAP
   if it is one for the capture phase"
  (let ((b (gensym "B")) (i (gensym "I")) (e (gensym "E")))
    `(let ((,b (listen-block ,o)))
       (declare (type u32 ,b))
       (when (/= ,b 0)
         (dotimes (,i (mem-read 32 ,b))
           (let ((,e (wrap 32 (+ ,b 4 (* ,i +listen-size+)))))
             (declare (type u32 ,e))
             (when (= (hle-listener-same-key (mem-read 32 ,e) ,typ) 1)
               (let ((,fn (wrap 64 (mem-read 32 (+ ,e 4)))) (,cap (mem-read 32 (+ ,e 8))))
                 (declare (type u64 ,fn) (type u32 ,cap) (ignorable ,fn ,cap))
                 ,@body))))))))

(defun listen-new (n)
  "a block for N listeners, or 0 after a stop"
  (declare (type u32 n))
  (let ((b (isa.avm2:avm2-alloc *rt-avm2* (+ 4 (* n +listen-size+)))))
    (declare (type u32 b))
    (if (= b 0)
        (stop +rt-no-heap+ 0)
        (mem-write 32 b n))
    b))

(defun listen-copy (to i from j n)
  "copy N listeners from the place J of the block FROM to the place I of TO"
  (declare (type u32 to i from j n))
  (dotimes (k (* n 4))
    (mem-write 32 (+ to 4 (* i +listen-size+) (* k 4)) (mem-read 32 (+ from 4 (* j +listen-size+) (* k 4)))))
  nil)

(defun cast-number (cpu typ)
  "the number of the broadcast event type TYP, or 0 for another type"
  (declare (type isa.avm2:avm2 cpu) (type u32 typ))
  (macrolet ((numbers (&rest names)
               `(cond ,@(loop for n in names for i from 1
                              collect `((= (hle-listener-same-key typ (lit ,n)) 1) ,i))
                      (t 0))))
    (numbers "enterFrame" "exitFrame" "frameConstructed" "render" "activate" "deactivate")))

(defun cast-add (cpu o typ)
  "O listens to the type TYP: put it on the broadcast list, if TYP is a broadcast"
  (declare (type isa.avm2:avm2 cpu) (type u32 o typ))
  (let ((k (cast-number cpu typ)))
    (declare (type u32 k))
    (when (or (= k 0) (/= (sys-child-of (avm2-obj-cls o) (api-class "DisplayObject")) 1))
      (return-from cast-add nil))
    (dotimes (i *cast-n*)
      (let ((e (+ *cast-tab* (* i +cast-size+))))
        (declare (type u32 e))
        (when (and (= (mem-read 32 (+ e 4)) o) (= (mem-read 32 e) k)) (return-from cast-add nil))))
    (when (= *cast-n* *cast-cap*)
      (let* ((cap (max 64 (* 2 *cast-cap*))) (b (isa.avm2:avm2-alloc-bytes cpu (* cap +cast-size+))))
        (declare (type u32 cap b))
        (when (= b 0)
          (stop +rt-no-heap+ 0)
          (return-from cast-add nil))
        (dotimes (i (* 2 *cast-n*)) (mem-write 32 (+ b (* 4 i)) (mem-read 32 (+ *cast-tab* (* 4 i)))))
        (setq *cast-tab* b *cast-cap* cap)))
    (let ((e (+ *cast-tab* (* *cast-n* +cast-size+))))
      (declare (type u32 e))
      (mem-write 32 e k)
      (mem-write 32 (+ e 4) o))
    (setq *cast-n* (+ *cast-n* 1)))
  nil)

(defun hle-cast-sweep ()
  "in a collection, after GCH-TRACE: take the dead objects off the broadcast list"
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (i *cast-n*)
      (let* ((e (+ *cast-tab* (* i +cast-size+))) (o (mem-read 32 (+ e 4))) (to (+ *cast-tab* (* n +cast-size+))))
        (declare (type u32 e o to))
        (when (= (gch-live-p o) 1)
          (mem-write 32 to (mem-read 32 e))
          (mem-write 32 (+ to 4) o)
          (setq n (+ n 1)))))
    (setq *cast-n* n))
  nil)

(defun hle-listener-add (cpu o typ fn cap pri)
  "the function FN listens to the event type TYP of O, in the capture phase if CAP is 1, with the
   priority PRI"
  (declare (type isa.avm2:avm2 cpu) (type u32 o typ cap) (type u64 fn) (type s32 pri))
  (when (or (= o 0) (= typ 0) (= fn 0)) (return-from hle-listener-add nil))
  (setq *listen-any* 1)
  (let* ((old (listen-block o)) (n (if (= old 0) 0 (mem-read 32 old))) (at n))
    (declare (type u32 old n at))
    (dotimes (i n)
      (let ((e (+ old 4 (* i +listen-size+))))
        (declare (type u32 e))
        (when (= (hle-listener-same-key (mem-read 32 e) typ) 1)
          (when (and (= (mem-read 32 (+ e 4)) (wrap 32 fn)) (= (mem-read 32 (+ e 8)) cap))
            (return-from hle-listener-add nil))
          ;; the listeners of one type stand in the order of their priority
          (when (and (= at n) (< (sext 32 (mem-read 32 (+ e 12))) pri)) (setq at i)))))
    (let ((b (listen-new (+ n 1))))
      (declare (type u32 b))
      (when (= b 0) (return-from hle-listener-add nil))
      (listen-copy b 0 old 0 at)
      (listen-copy b (+ at 1) old at (- n at))
      (let ((e (+ b 4 (* at +listen-size+))))
        (declare (type u32 e))
        (mem-write 32 e typ)
        (mem-write 32 (+ e 4) (wrap 32 fn))
        (mem-write 32 (+ e 8) cap)
        (mem-write 32 (+ e 12) (wrap 32 pri)))
      (hle-obj-set-int cpu o (lit "listeners of") b)))
  (cast-add cpu o typ)
  nil)

(defun hle-listener-remove (cpu o typ fn cap)
  "the function FN listens no more to the event type TYP of O"
  (declare (type isa.avm2:avm2 cpu) (type u32 o typ cap) (type u64 fn))
  (let* ((old (listen-block o)) (n (if (= old 0) 0 (mem-read 32 old))))
    (declare (type u32 old n))
    (dotimes (i n)
      (let ((e (+ old 4 (* i +listen-size+))))
        (declare (type u32 e))
        (when (and (= (mem-read 32 (+ e 4)) (wrap 32 fn)) (= (mem-read 32 (+ e 8)) cap)
                   (= (hle-listener-same-key (mem-read 32 e) typ) 1))
          (let ((b (if (= n 1) 0 (listen-new (- n 1)))))
            (declare (type u32 b))
            (when (/= b 0)
              (listen-copy b 0 old 0 i)
              (listen-copy b i old (+ i 1) (- n i 1)))
            (when (or (/= b 0) (= n 1)) (hle-obj-set-int cpu o (lit "listeners of") b)))
          (return-from hle-listener-remove nil)))))
  nil)

(defun hle-listener-has (o typ)
  "1 if O has a listener for the event type TYP"
  (declare (type u32 o typ))
  (do-listeners (fn cap o typ) (return-from hle-listener-has 1))
  0)
