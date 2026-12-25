;;;; object.lisp - AVM1 variables, objects, arrays, and Flash host/timeline natives.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm1)

(defavm1 action-get-variable
  (if (/= (stack-tag -1) +t-str+)
      (raise :refused :address #x1C)
      (let ((name-ea (wrap 32 (stack-val -1))))
        (if (= (avm1-obj-get (avm1-globals cpu) name-ea) 1)
            (progn (move-sp -1) (push-tv *avm1-res-tag* *avm1-res-val*))
            (raise :unresolved :address name-ea)))))

(defavm1 action-set-variable
  (let ((vtag (stack-tag -1))
        (vval (stack-val -1))
        (ntag (stack-tag -2))
        (nea (wrap 32 (stack-val -2))))
    (if (/= ntag +t-str+)
        (raise :refused :address #x1D)
        (progn (move-sp -2)
               (when (= (avm1-obj-set cpu (avm1-globals cpu) nea vtag vval) 0)
                 (raise :refused :address 1))))))

(defavm1 action-define-local
  (let ((vtag (stack-tag -1))
        (vval (stack-val -1))
        (ntag (stack-tag -2))
        (nea (wrap 32 (stack-val -2))))
    (if (/= ntag +t-str+)
        (raise :refused :address #x3C)
        (progn (move-sp -2)
               (when (= (avm1-obj-set cpu (avm1-globals cpu) nea vtag vval) 0)
                 (raise :refused :address 1))))))

(defavm1 action-define-local2
  (if (/= (stack-tag -1) +t-str+)
      (raise :refused :address #x41)
      (let ((nea (wrap 32 (stack-val -1))))
        (move-sp -1)
        (when (= (avm1-obj-set cpu (avm1-globals cpu) nea +t-undef+ 0) 0)
          (raise :refused :address 1)))))

(defavm1 action-init-object
  (let* ((n (avm1-to-u32 (stack-tag -1) (stack-val -1)))
         (obj (avm1-make-obj cpu (if (< n 8) 8 n))))
    (if (= obj 0)
        (raise :refused :address 1)
        (progn
          (move-sp -1)
          (dotimes (i n)
            (let ((vtag (stack-tag -1))
                  (vval (stack-val -1))
                  (ntag (stack-tag -2))
                  (nea (wrap 32 (stack-val -2))))
              (move-sp -2)
              (when (= ntag +t-str+)
                (avm1-obj-set cpu obj nea vtag vval))))
          (push-tv +t-obj+ obj)))))

(defavm1 action-init-array
  (let* ((n (avm1-to-u32 (stack-tag -1) (stack-val -1)))
         (obj (avm1-make-obj cpu (if (< n 8) 8 n))))
    (if (= obj 0)
        (raise :refused :address 1)
        (progn
          (move-sp -1)
          (dotimes (i n)
            ;; store index key as 4-byte ASCII decimal or raw index key; use string decimal
            (let ((vtag (stack-tag -1))
                  (vval (stack-val -1))
                  (buf (avm1-alloc cpu 16)))
              (move-sp -1)
              (when (/= buf 0)
                ;; write decimal index i into string record at buf
                (let ((x i) (len 0))
                  (declare (type (unsigned-byte 32) x len))
                  (if (= x 0)
                      (progn (set-mem 8 (+ buf +str-data+) 48) (setq len 1))
                      (let ((tmp x) (digits 0))
                        (declare (type (unsigned-byte 32) tmp digits))
                        (loop (when (= tmp 0) (return))
                              (setq tmp (floor tmp 10) digits (+ digits 1)))
                        (setq len digits tmp x)
                        (loop (when (= digits 0) (return))
                              (setq digits (- digits 1))
                              (set-mem 8 (+ buf +str-data+ digits) (+ 48 (mod tmp 10)))
                              (setq tmp (floor tmp 10)))))
                  (set-mem 32 (+ buf +str-len+) len)
                  (avm1-obj-set cpu obj buf vtag vval)))))
          (push-tv +t-arr+ obj)))))

(defavm1 action-get-member
  (let ((ktag (stack-tag -1))
        (kea (wrap 32 (stack-val -1)))
        (otag (stack-tag -2))
        (oea (wrap 32 (stack-val -2))))
    (when (and (/= ktag +t-str+) (or (= ktag +t-int+) (= ktag +t-num+)))
      (let ((ks (avm1-key-string cpu ktag kea)))
        (declare (type u32 ks))
        (when (/= ks 0)
          (setq ktag +t-str+ kea ks))))
    (cond
      ((and (or (= otag +t-obj+) (= otag +t-arr+)) (= ktag +t-str+))
       (let ((found (if (and (= otag +t-arr+) (= (avm1-str-is-length kea) 1))
                        (progn (setq *avm1-res-tag* +t-int+
                                     *avm1-res-val* (wrap 64 (avm1-arr-length oea)))
                               1)
                        (avm1-obj-get oea kea))))
         (move-sp -2)
         (if (= found 1) (push-tv *avm1-res-tag* *avm1-res-val*) (push-tv +t-undef+ 0))))
      ((and (= otag +t-str+) (= ktag +t-str+) (= (avm1-str-is-length kea) 1))
       (move-sp -2)
       (push-tv +t-int+ (wrap 64 (avm1-str-len-of oea))))
      (t (move-sp -2) (push-tv +t-undef+ 0)))))

(defavm1 action-set-member
  (let ((vtag (stack-tag -1))
        (vval (stack-val -1))
        (ktag (stack-tag -2))
        (kea (wrap 32 (stack-val -2)))
        (otag (stack-tag -3))
        (oea (wrap 32 (stack-val -3))))
    (when (and (/= ktag +t-str+) (or (= ktag +t-int+) (= ktag +t-num+)))
      (let ((ks (avm1-key-string cpu ktag kea)))
        (declare (type u32 ks))
        (when (/= ks 0)
          (setq ktag +t-str+ kea ks))))
    (move-sp -3)
    (when (and (or (= otag +t-obj+) (= otag +t-arr+)) (= ktag +t-str+))
      (when (= (avm1-obj-set cpu oea kea vtag vval) 0)
        (raise :refused :address 1)))))

(defavm1 action-delete
  (let ((kt (stack-tag -1)) (kea (wrap 32 (stack-val -1)))
        (ot (stack-tag -2)) (oea (wrap 32 (stack-val -2))))
    (move-sp -2)
    (push-tv +t-bool+
             (if (and (or (= ot +t-obj+) (= ot +t-arr+)) (= kt +t-str+))
                 (avm1-obj-del oea kea)
                 0))))

(defavm1 action-delete2
  (let ((kt (stack-tag -1)) (kea (wrap 32 (stack-val -1))))
    (move-sp -1)
    (push-tv +t-bool+
             (if (= kt +t-str+) (avm1-obj-del (avm1-globals cpu) kea) 0))))

(defun avm1-enumerate (cpu ot oea)
  "push the end sentinel, then the keys of the object (OT, OEA) in reverse"
  (push-tv +t-undef+ 0)
  (when (or (= ot +t-obj+) (= ot +t-arr+))
    (let ((n (avm1-obj-count oea)))
      (dotimes (j n)
        (push-tv +t-str+ (avm1-obj-key-at oea (- n 1 j)))))))

(defavm1 action-enumerate
  (let ((kt (stack-tag -1)) (kea (wrap 32 (stack-val -1))))
    (move-sp -1)
    (if (= kt +t-str+)
        (progn (avm1-obj-get (avm1-globals cpu) kea)
               (avm1-enumerate cpu *avm1-res-tag* (wrap 32 *avm1-res-val*)))
        (push-tv +t-undef+ 0))))

(defavm1 action-enumerate2
  (let ((ot (stack-tag -1)) (oea (wrap 32 (stack-val -1))))
    (move-sp -1)
    (avm1-enumerate cpu ot oea)))

(defavm1 action-instance-of
  (let ((ct (stack-tag -1)) (cv (wrap 32 (stack-val -1)))
        (ot (stack-tag -2)) (ov (wrap 32 (stack-val -2))))
    (move-sp -2)
    (push-tv +t-bool+
             (if (and (or (= ot +t-obj+) (= ot +t-arr+))
                      (or (= ct +t-obj+) (= ct +t-arr+)))
                 (avm1-instance-of cpu ov cv)
                 0))))

(defavm1 action-new-object (raise :native :address #x40))
(defavm1 action-new-method (raise :native :address #x53))
(defavm1 action-cast-op (raise :refused :address #x2B))
(defavm1 action-implements-op (raise :refused :address #x2C))
(defavm1 action-extends (raise :refused :address #x69))

;;; Host / Flash Player timeline and display natives
(defavm1 action-trace (raise :native :address +nat-trace+))
(defavm1 action-next-frame (raise :native :address +nat-timeline+))
(defavm1 action-prev-frame (raise :native :address +nat-timeline+))
(defavm1 action-play (raise :native :address +nat-timeline+))
(defavm1 action-stop (raise :native :address +nat-timeline+))
(defavm1 action-toggle-quality (raise :native :address +nat-timeline+))
(defavm1 action-stop-sounds (raise :native :address +nat-timeline+))
(defavm1 action-goto-frame (raise :native :address +nat-timeline+))
(defavm1 action-goto-frame2 (raise :native :address +nat-timeline+))
(defavm1 action-goto-label (raise :native :address +nat-timeline+))
(defavm1 action-wait-for-frame (raise :native :address +nat-timeline+))
(defavm1 action-wait-for-frame2 (raise :native :address +nat-timeline+))
(defavm1 action-set-target (raise :native :address +nat-timeline+))
(defavm1 action-set-target2 (raise :native :address +nat-timeline+))
(defavm1 action-get-property (raise :native :address +nat-prop+))
(defavm1 action-set-property (raise :native :address +nat-prop+))
(defavm1 action-clone-sprite (raise :native :address +nat-sprite+))
(defavm1 action-remove-sprite (raise :native :address +nat-sprite+))
(defavm1 action-start-drag (raise :native :address +nat-sprite+))
(defavm1 action-end-drag (raise :native :address +nat-sprite+))
(defavm1 action-get-url (raise :native :address +nat-url+))
(defavm1 action-get-url2 (raise :native :address +nat-url+))
(defavm1 action-random-number (raise :native :address #x30))
(defavm1 action-get-time (raise :native :address +nat-time+))
(defavm1 action-target-path (raise :native :address +nat-sprite+))
