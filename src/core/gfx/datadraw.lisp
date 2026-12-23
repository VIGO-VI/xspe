;;;; datadraw.lisp - draws and dispatches of stages that read their buffers and tables from one staged data block.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; For a guest whose programs name their own buffers and images (a scalar register's descriptor), not a pipeline's
;;;; bindings: the machine walks a program, translates it to a core:grv graph, and gives the tables of what it reads. A
;;;; stage's table and the guest's buffers are copied into one block of the upload space, which the stages see as storage;
;;;; what a dispatch stored there goes back to the guest's memory. PRESENT-REPLAY-DRAW-DATA and -DISPATCH-DATA run one
;;;; draw and one dispatch, the macros above them their steps. No host and no guest is named here: the host gives the RH-*
;;;; forms (src/present/vkhook.lisp, mtlhook.lisp), PRESENT-REPLAY-STAGE-LOAD and -STAGE-MAKE (a graph's module),
;;;; PRESENT-REPLAY-COMMIT-DATA and PRESENT-REPLAY-COMMIT-DISPATCH (src/present/vkgfx.lisp, mtlgfx.lisp).

(in-package :present)

(defmacro present-replay-data-span () "the most bytes a stage sees of the data block: a binding's range" (* 16 1024 1024))

(defun present-replay-skip-draw (p why)
  "a draw not made; WHY: 1 a program not walked, 2 not translated, 3 no room for its data, 4 no pass, 5 no pipeline, 6 an
   empty viewport or no topology -> nil"
  (declare (type present p) (type u32 why))
  (let ((c (rh-ctx)))
    (setf (rp-skips c) (+ (rp-skips c) 1) (rp-why c) why)
    (when (< why 9) (setf (aref (rp-why-count c) why) (+ (aref (rp-why-count c) why) 1))))
  (maybe-prof-dispatch-skip why)
  (present-skip p 0)
  nil)

(defun present-replay-skip-dispatch (why)
  "a dispatch not made; WHY as PRESENT-REPLAY-SKIP-DRAW's, and 6 more shared memory than the host has, 7 a storage image
   the host cannot store to -> nil"
  (declare (type u32 why))
  (let ((c (rh-ctx)))
    (setf (rp-dispatch-skips c) (+ (rp-dispatch-skips c) 1) (rp-dispatch-why c) why))
  (maybe-prof-dispatch-skip why)
  nil)

;;; ---- a stage's module ----

(defmacro present-replay-module ((p key stage &key (sb-readonly 1) (lds-dwords 0) (local-x 0) (local-y 0) (local-z 0)
                                    translate iface failed-code on-fail))
  "The host's module of STAGE by KEY, from the cache, the disk, or TRANSLATE (1 once the active graph is the stage, of
   interface IFACE) -> its handle, 0 when it is refused: RP-FAILED-OP is FAILED-CODE, #x20000 for the host's back end, or
   #x20002 when the host makes no module of it"
  (let ((pv (gensym "P")) (kv (gensym "KEY")) (st (gensym "ST")) (c (gensym "C")) (found (gensym "FOUND"))
        (ro (gensym "RO")) (lds (gensym "LDS")) (x (gensym "X")) (y (gensym "Y")) (z (gensym "Z")) (h (gensym "H"))
        (fc (gensym "FC")))
    `(block replay-module
       (let* ((,pv ,p) (,kv ,key) (,st ,stage) (,c (rh-ctx)) (,found (pair-module-find (rp-pc ,c) ,kv)))
         (declare (type present ,pv) (type u64 ,kv) (type u8 ,st) (type u32 ,found))
         (unless (= ,found 0) (return-from replay-module (pair-module-at (rp-pc ,c) (- ,found 1))))
         (let* ((,ro ,sb-readonly) (,lds ,lds-dwords) (,x ,local-x) (,y ,local-y) (,z ,local-z)
                (,h (present-replay-stage-load ,pv ,st ,kv ,ro ,lds ,x ,y ,z)))
           (declare (type u32 ,ro ,lds ,x ,y ,z) (type u64 ,h))
           (when (= ,h 0)
             (when (= ,translate 1)
               (setq ,h (present-replay-stage-make ,pv ,st ,kv ,iface ,ro ,lds ,x ,y ,z)))
             (when (= ,h 0)
               (let ((,fc ,failed-code))
                 (declare (type u32 ,fc))
                 (setf (rp-failed-op ,c) (if (= ,fc 0) #x20000 ,fc)))
               ,@(when on-fail `(,on-fail))
               (return-from replay-module 0)))
           ;; 1: the host made no module of the program
           (when (= ,h 1)
             (setf (rp-failed-op ,c) #x20002)
             (return-from replay-module 0))
           (pair-module-store (rp-pc ,c) ,pv ,kv ,h 0)
           (setf (rp-made ,c) (+ (rp-made ,c) 1))
           ,h)))))

;;; ---- textures ----

(defun present-replay-texture-shape-key (g u)
  "the key of texture unit U's shape in G: format, size, pitch, tile mode, layout"
  (declare (type gfx g) (type u8 u))
  (present-mix (present-mix (present-mix #xCBF29CE484222325 (gfx-ref g texture u format))
                            (logior (gfx-ref g texture u width) (ash (gfx-ref g texture u height) 16)
                                    (ash (gfx-ref g texture u depth) 32)))
               (logior (gfx-ref g texture u pitch) (ash (gfx-ref g texture u tile-mode) 16)
                       (ash (gfx-ref g texture u layout) 24))))

(defmacro present-replay-upload-blocks-le
    ((p image code w h d wb hb gbytes hbytes tiled-p x-var y-var z-var &optional cache) linear-addr-form tiled-addr-form)
  "Level 0 of IMAGE, WB x HB x D little-endian blocks of CODE, from the guest: a row at LINEAR-ADDR-FORM, or with TILED-P a
   block at TILED-ADDR-FORM -> 1, 0 when the upload space is full"
  (let ((pv (gensym "P")) (iv (gensym "IMG")) (cv (gensym "CODE")) (wv (gensym "W")) (hv (gensym "H"))
        (dv (gensym "D")) (wbv (gensym "WB")) (hbv (gensym "HB")) (gv (gensym "GB")) (hb2 (gensym "HB2"))
        (tv (gensym "TILED")) (at (gensym "AT")) (row (gensym "ROW")) (cvfn (gensym "CV")))
    `(let* ((,pv ,p) (,iv ,image) (,cv ,code) (,wv ,w) (,hv ,h) (,dv ,d)
            (,wbv ,wb) (,hbv ,hb) (,gv ,gbytes) (,hb2 ,hbytes) (,tv (if ,tiled-p 1 0)))
       (declare (type present ,pv) (type u32 ,iv ,cv ,wv ,hv ,dv ,wbv ,hbv ,gv ,hb2 ,tv))
       (present-end-pass ,pv)
       (let ((,at (present-upload-block ,pv (* ,wbv ,hbv ,dv ,hb2))))
         (declare (type u32 ,at))
         (if (= ,at #xFFFFFFFF)
             0
             (flet ((,cvfn (src dst cnt)
                      (declare (type u32 src dst cnt))
                      (rh-convert-le :texture ,cv src dst cnt ,gv ,hb2)))
               (dotimes (,z-var ,dv)
                 (dotimes (,y-var ,hbv)
                   (let ((,row (+ ,at (* ,hb2 ,wbv (+ ,y-var (* ,hbv ,z-var))))))
                     (declare (type u32 ,row))
                     (if (/= ,tv 0)
                         (dotimes (,x-var ,wbv)
                           (,cvfn ,tiled-addr-form (+ ,row (* ,x-var ,hb2)) 1))
                         (,cvfn ,linear-addr-form ,row ,wbv)))))
               (maybe-prof-phase-void 1 (rh-texture-copy ,iv 0 0 ,wv ,hv ,dv ,at))
               (rh-image-use ,iv 1)
               (maybe-prof-upload (wrap 64 (* (the u64 ,wbv) ,hbv ,dv ,hb2)))
               ,@(when cache `((setf (pc-tex-uploads ,cache) (+ (pc-tex-uploads ,cache) 1))))
               1))))))

(defmacro present-replay-block-image ((p g u w h d wb hb gbytes tiled-p shape-key hash-bytes x-var y-var z-var
                                         &key (allow-3d nil) (check-once t) (max-texels nil) (track-stats nil))
                                      lin-addr-form tile-addr-form)
  "Unit U's image of G in the cache, its WB x HB x D blocks uploaded when it is new or its bytes changed -> slot + 1 or 0"
  (let* ((pv (gensym "P")) (gv (gensym "G")) (uv (gensym "U")) (pc (gensym "PC"))
         (code (gensym "CODE")) (hf (gensym "HF")) (hbytes (gensym "HB")) (wv (gensym "W")) (hv (gensym "H"))
         (dv (gensym "D")) (wbv (gensym "WB")) (hbv (gensym "HBL")) (gbv (gensym "GB")) (srgb (gensym "SRGB"))
         (flags (gensym "FL")) (addr (gensym "ADDR")) (img (gensym "IMG")) (slot (gensym "SLOT"))
         (up `(when (= (present-replay-upload-blocks-le
                         (,pv ,img ,code ,wv ,hv ,dv ,wbv ,hbv ,gbv ,hbytes ,tiled-p
                          ,x-var ,y-var ,z-var ,@(when track-stats `(,pc)))
                         ,lin-addr-form ,tile-addr-form)
                       0)
                (setf (aref (pc-tex-hash ,pc) ,slot) 0)
                ,@(if track-stats
                      `((setf (pc-tex-full ,pc) (+ (pc-tex-full ,pc) 1)))
                      `((return-from replay-image 0))))))
    `(block replay-image
       (let* ((,pv ,p) (,gv ,g) (,uv ,u) (,pc (rp-pc (rh-ctx)))
              (,code (gfx-ref ,gv texture ,uv format)) (,hf (rh-format-of ,code :texture))
              (,hbytes (rh-format-host-bytes ,code :texture))
              (,wv ,w) (,hv ,h) (,dv ,d) (,wbv ,wb) (,hbv ,hb) (,gbv ,gbytes)
              (,addr (gfx-ref ,gv texture ,uv address))
              (,srgb (if (and (= (gfx-ref ,gv texture ,uv srgb) 7) (/= (rh-srgb-format ,hf) 0)) 1 0))
              (,flags (logior ,@(when allow-3d `((if (= (gfx-ref ,gv texture ,uv kind) (gfx-code texture-kind d3)) 2 0)))
                              (if ,(if allow-3d `(/= (rh-srgb-format ,hf) 0) `(= ,srgb 1)) 4 0)
                              ;; the same image may be a dispatch's storage image
                              (if (= (rh-storage-format ,hf) 0) 0 8))))
         (declare (type present ,pv) (type gfx ,gv) (type u8 ,uv) (type pair-cache ,pc)
                  (type u32 ,code ,hf ,hbytes ,wv ,hv ,dv ,wbv ,hbv ,gbv ,srgb ,flags) (type u64 ,addr) (ignorable ,srgb))
         (when (or (= ,hf 0) ,@(when max-texels `((> (* ,wv ,hv) ,max-texels))))
           (return-from replay-image 0))
         (pair-texture-ensure
           (,pc ,pv ,addr ,shape-key (+ (pr-frames ,pv) 1) ,img ,slot
            :check-once ,check-once :return-slot t :format ,hf :w ,wv :h ,hv :d ,dv :flags ,flags
            :hash-form (present-texture-hash (wrap 32 ,addr) ,hash-bytes)
            ,@(when track-stats `(:on-hit (setf (pc-tex-hits ,pc) (+ (pc-tex-hits ,pc) 1))))
            :on-upload-hit ,up :on-upload-new ,up))))))

(defmacro pair-prepare-sampled-unit
    ((c p g u sampler-key enabled-p
      &key (depth-rtt nil) (color-only-rtt nil) (allow-3d nil) (allow-cube nil) (dispatch-p nil))
     texture-image-form)
  "Unit U's view, sampler and layout in C for G: a target's image, the texture image TEXTURE-IMAGE-FORM gives (its slot + 1
   or 0), or a 1 x 1 dummy. DISPATCH-P: a dispatch reads it, not a draw of G"
  (let ((cv (gensym "PC")) (pv (gensym "P")) (gv (gensym "G")) (uv (gensym "U")) (skv (gensym "KEY"))
        (en (gensym "EN")) (tgt (gensym "TGT")) (img (gensym "IMG")) (hf (gensym "HF"))
        (dp (gensym "DEPTH")) (ent (gensym "ENT")) (code (gensym "CODE")) (srgb (gensym "SRGB")) (cb (gensym "CUBE"))
        (ch (gensym "CH")))
    `(let* ((,cv ,c) (,pv ,p) (,gv ,g) (,uv ,u) ,@(when sampler-key `((,skv ,sampler-key))) (,en (if ,enabled-p 1 0))
            (,tgt (if (/= ,en 0)
                      (,(if color-only-rtt 'present-color-target-at 'present-target-at)
                       ,pv (gfx-ref ,gv texture ,uv address))
                      0)))
       (declare (type pair-cache ,cv) (type present ,pv) (type gfx ,gv) (type u8 ,uv)
                ,@(when sampler-key `((type u64 ,skv))) (type u32 ,en ,tgt))
       (setf (aref (pc-layouts ,cv) ,uv) (rh-layout :sampled))
       (cond ((= ,en 0)
              (setf (pc-tex-failed ,cv) (+ (pc-tex-failed ,cv) 1) (aref (pc-views ,cv) ,uv) (pair-dummy ,cv ,pv 0)))
             ((/= ,tgt 0)
              (let* ((,img (aref (pr-target-image ,pv) (- ,tgt 1)))
                     (,hf (rh-surface-format (aref (pr-target-format ,pv) (- ,tgt 1))))
                     (,dp ,(if depth-rtt `(if (rh-depth-format-p ,hf) 1 0) 0)))
                (declare (type u32 ,img ,hf ,dp))
                (setq ,img ,(if dispatch-p
                                `(if ,dispatch-p (rh-dispatch-image ,pv ,img) (rh-sampled-image ,pv ,gv ,img nil))
                                `(rh-sampled-image ,pv ,gv ,img nil)))
                (setf (pc-tex-rtt ,cv) (+ (pc-tex-rtt ,cv) 1)
                      ;; a depth view has the one channel
                      (aref (pc-views ,cv) ,uv)
                      (pair-view-of ,cv ,pv ,img ,hf (rh-view-2d)
                                    (present-replay-swizzle-word (0 ,gv ,uv 1 ,ch)
                                      (if (= ,dp 1) (gfx-code component-swizzle r) (+ ,ch (gfx-code component-swizzle r))))
                                    (rh-aspect ,dp 0) 1 1))
                ,@(when depth-rtt
                    `((when (/= ,dp 0) (setf (aref (pc-layouts ,cv) ,uv) (rh-layout :depth)))))))
             (t
              (let ((,ent ,texture-image-form))
                (declare (type u32 ,ent))
                (if (= ,ent 0)
                    (setf (pc-tex-failed ,cv) (+ (pc-tex-failed ,cv) 1) (aref (pc-views ,cv) ,uv) (pair-dummy ,cv ,pv 0))
                    (let* ((,code (gfx-ref ,gv texture ,uv format)) (,hf (aref (pc-tex-format ,cv) (- ,ent 1)))
                           (,srgb (if (and (= (gfx-ref ,gv texture ,uv srgb) 7) (/= (rh-srgb-format ,hf) 0)) 1 0))
                           ,@(when allow-cube `((,cb (if (= (gfx-ref ,gv texture ,uv kind) (gfx-code texture-kind cube)) 1 0)))))
                      (declare (type u32 ,code ,hf ,srgb ,@(when allow-cube `(,cb))))
                      (setf (aref (pc-views ,cv) ,uv)
                            (pair-view-of ,cv ,pv (aref (pc-tex-image ,cv) (- ,ent 1))
                                          (if (/= ,srgb 0) (rh-srgb-format ,hf) ,hf)
                                          ,(cond (allow-3d
                                                  `(if (= (gfx-ref ,gv texture ,uv kind) (gfx-code texture-kind d3))
                                                       (rh-view-type (gfx-code texture-kind d3)) (rh-view-2d)))
                                                 (allow-cube `(if (/= ,cb 0) (rh-view-cube) (rh-view-2d)))
                                                 (t `(rh-view-2d)))
                                          (present-replay-swizzle-word (,code ,gv ,uv 0 ,ch) ,ch)
                                          (rh-aspect 0 0)
                                          ,(if allow-cube `(gfx-ref ,gv texture ,uv levels) 1)
                                          ,(if allow-cube `(if (/= ,cb 0) 6 1) 1))))))))
       (setf (aref (pc-samplers ,cv) ,uv)
             ,(if sampler-key `(pair-sampler-key ,cv ,pv ,gv ,uv ,skv) `(pair-sampler ,cv ,pv ,gv ,uv)))
       nil)))

(defmacro present-replay-data-textures
    ((p g first count k-var u-var key-var &key (depth-rtt nil) (allow-3d nil) (dispatch-p nil))
     derive-enabled-form sampler-key-form image-form)
  "Units FIRST.. of G for a stage's COUNT sampled images: DERIVE-ENABLED-FORM describes image K-VAR in unit U-VAR (1 when it
   is one), SAMPLER-KEY-FORM puts its sampler into KEY-VAR, IMAGE-FORM is its slot + 1 -> the units' mask"
  (let ((pv (gensym "P")) (gv (gensym "G")) (fv (gensym "FIRST")) (mask (gensym "MASK")) (en (gensym "EN")))
    `(let ((,pv ,p) (,gv ,g) (,fv ,first) (,mask 0))
       (declare (type present ,pv) (type gfx ,gv) (type u8 ,fv) (type u32 ,mask))
       (dotimes (,k-var ,count ,mask)
         (let ((,u-var (+ ,fv ,k-var)) (,key-var #xCBF29CE484222325))
           (declare (type u8 ,u-var) (type u64 ,key-var))
           (let ((,en ,derive-enabled-form))
             (declare (type u32 ,en))
             ,sampler-key-form
             (pair-prepare-sampled-unit ((rp-pc (rh-ctx)) ,pv ,gv ,u-var ,key-var (/= ,en 0)
                                         :depth-rtt ,depth-rtt :allow-3d ,allow-3d :dispatch-p ,dispatch-p)
               ,image-form))
           (setq ,mask (logior ,mask (ash 1 ,u-var))))))))

(defmacro present-replay-storage-images
    ((p g count sto-fmt unit-base k-var u-var &key pre-reject-form reject-srgb) derive-form image-form)
  "A dispatch's COUNT storage images, their formats' codes (RH-STORAGE-FORMAT) into STO-FMT -> 1, 0 when one is not a 2D
   image that the host can store to"
  (let ((cv (gensym "PC")) (pv (gensym "P")) (gv (gensym "G")) (img (gensym "IMG")) (hf (gensym "HF"))
        (tgt (gensym "TGT")) (ent (gensym "ENT")) (vw (gensym "VIEW")))
    `(block replay-storage
       (let ((,cv (rp-pc (rh-ctx))) (,pv ,p) (,gv ,g))
         (declare (type pair-cache ,cv) (type present ,pv) (type gfx ,gv))
         (dotimes (,k-var ,count 1)
           (let ((,u-var (+ ,unit-base ,k-var)) (,img 0) (,hf 0) (,tgt 0) (,vw 0))
             (declare (type u8 ,u-var) (type u32 ,img ,hf ,tgt) (type u64 ,vw))
             (when (= ,derive-form 0) (return-from replay-storage 0))
             (setq ,tgt (present-target-at ,pv (gfx-ref ,gv texture ,u-var address)))
             (if (/= ,tgt 0)
                 (progn
                   (setq ,hf (rh-surface-format (aref (pr-target-format ,pv) (- ,tgt 1))))
                   (unless (= (rh-storage-format ,hf) 0) (setq ,img (rh-storage-target ,pv (- ,tgt 1)))))
                 (progn
                   ,@(when pre-reject-form `((when ,pre-reject-form (return-from replay-storage 0))))
                   (let ((,ent ,image-form))
                     (declare (type u32 ,ent))
                     (when (= ,ent 0) (return-from replay-storage 0))
                     (setq ,img (aref (pc-tex-image ,cv) (- ,ent 1)) ,hf (aref (pc-tex-format ,cv) (- ,ent 1)))
                     ,@(when reject-srgb `((when (/= (rh-srgb-format ,hf) 0) (return-from replay-storage 0)))))))
             (unless (or (= ,img 0) (= (rh-storage-format ,hf) 0))
               (setq ,vw (pair-view-of ,cv ,pv ,img ,hf (rh-view-2d) #x06050403 (rh-aspect 0 0) 1 1)))
             (when (= ,vw 0) (return-from replay-storage 0))
             (setf (aref (pc-sto-image ,cv) ,k-var) ,img (aref (pc-sto-target ,cv) ,k-var) (if (= ,tgt 0) 0 1)
                   (aref (pc-sto-view ,cv) ,k-var) ,vw (aref ,sto-fmt ,k-var) (rh-storage-format ,hf))))))))

;;; ---- the data block ----

(defmacro present-replay-put-buffers ((p at next count addresses sizes slots table fail &optional offsets))
  "Copy COUNT guest buffers (ADDRESSES, SIZES) into the data block at AT, from its byte NEXT on, each one's offset in TABLE at
   its slot and in OFFSETS; FAIL when they do not fit"
  (let ((b (gensym "B")) (bytes (gensym "BYTES")))
    `(dotimes (,b ,count)
       (let ((,bytes (logand (+ (aref ,sizes ,b) 3) (lognot 3))))
         (declare (type u32 ,bytes))
         (when (or (> (+ ,next ,bytes) (present-replay-data-span)) (> (+ ,at ,next ,bytes) (pr-upload-size ,p))) ,fail)
         (rh-put-guest (+ ,at ,next) (wrap 32 (aref ,addresses ,b)) ,bytes 0)
         (setf (aref ,table (aref ,slots ,b)) ,next)
         ,@(when offsets `((setf (aref ,offsets ,b) ,next)))
         (setq ,next (logand (+ ,next ,bytes 15) (lognot 15)))))))

(defmacro present-replay-stage-compute-data (p nbuf buf-addr buf-bytes buf-slot table tn base-words)
  "A dispatch's data block: TABLE's TN words, the NBUF buffers from word BASE-WORDS on -> its upload offset + 1, or 0 when
   there is no room"
  (let ((pv (gensym "P")) (at (gensym "AT")) (next (gensym "NEXT")) (i (gensym "I")))
    `(block replay-cs-data
       (let* ((,pv ,p) (,at (logand (+ (pr-upload ,pv) 255) (lognot 255))) (,next (* 4 ,base-words)))
         (declare (type present ,pv) (type u32 ,at ,next))
         (present-replay-put-buffers (,pv ,at ,next ,nbuf ,buf-addr ,buf-bytes ,buf-slot ,table
                                      (return-from replay-cs-data 0) (pc-cs-buf-off (rp-pc (rh-ctx)))))
         (when (> (+ ,at ,next) (pr-upload-size ,pv)) (return-from replay-cs-data 0))
         (dotimes (,i ,tn) (rh-put32 (+ ,at (* 4 ,i)) (aref ,table ,i)))
         (setf (pr-upload ,pv) (+ ,at ,next))
         (+ ,at 1)))))

(defmacro present-replay-stage-draw-data
    ((p base-words table-dwords w0 w1 nbuf-fn addr-fn bytes-fn slot-fn table-fn tn-fn
      &key rect-p indexed-p count rect-slot index-var index-form))
  "A draw's data block: the tables of its stages W0 and W1, TABLE-DWORDS apart, their buffers from word BASE-WORDS on, and
   with RECT-SLOT, for an indexed rectangle list, its indices, their word offset in W0's table there. It is the draw's
   block from here -> 1, or 0 when there is no room"
  (let ((pv (gensym "P")) (s (gensym "S")) (w (gensym "W")) (i (gensym "I")) (at (gensym "AT")) (next (gensym "NEXT"))
        (cnt (gensym "CNT")))
    `(block replay-draw-data
       (let* ((,pv ,p) (,at (logand (+ (pr-upload ,pv) 255) (lognot 255))) (,next (* 4 ,base-words)))
         (declare (type present ,pv) (type u32 ,at ,next))
         (dotimes (,s 2)
           (let ((,w (if (= ,s 0) ,w0 ,w1)))
             (present-replay-put-buffers (,pv ,at ,next (,nbuf-fn ,w) (,addr-fn ,w) (,bytes-fn ,w) (,slot-fn ,w) (,table-fn ,w)
                                          (return-from replay-draw-data 0)))))
         ,@(when rect-slot
             `((setf (aref (,table-fn ,w0) ,rect-slot) 0)
               (when (and ,rect-p ,indexed-p)
                 (let ((,cnt ,count))
                   (declare (type u32 ,cnt))
                   (when (or (> (+ ,next (* 4 ,cnt)) (present-replay-data-span))
                             (> (+ ,at ,next (* 4 ,cnt)) (pr-upload-size ,pv)))
                     (return-from replay-draw-data 0))
                   (dotimes (,index-var ,cnt) (rh-put32 (+ ,at ,next (* 4 ,index-var)) ,index-form))
                   (setf (aref (,table-fn ,w0) ,rect-slot) (floor ,next 4))
                   (setq ,next (logand (+ ,next (* 4 ,cnt) 15) (lognot 15)))))))
         (when (> (+ ,at ,next) (pr-upload-size ,pv)) (return-from replay-draw-data 0))
         ,@(when rect-slot `((rh-put32 (+ ,at (* 4 ,rect-slot)) (aref (,table-fn ,w0) ,rect-slot))))
         (dotimes (,s 2)
           (let ((,w (if (= ,s 0) ,w0 ,w1)))
             (dotimes (,i (,tn-fn ,w))
               (rh-put32 (+ ,at (* 4 (+ ,i (* ,s ,table-dwords)))) (aref (,table-fn ,w) ,i)))))
         (setf (pr-upload ,pv) (+ ,at ,next))
         (rh-bind-data ,pv ,at)
         1))))

;;; ---- a draw ----

(defmacro present-replay-draw-data
    ((g count indexed-p p-var pg-var
      &key (first 0) (rect-p nil) pre-derive walk-form compile-vs compile-fs stage-data prepare-textures clear-form
           patch-pipeline tex-mask blend-r blend-g blend-b blend-a index-var index-form))
  "Run a draw of G, COUNT vertices, its data the block STAGE-DATA made -> nil. INDEX-FORM is the guest's index INDEX-VAR of
   the draw, FIRST its place in G's index buffer; RECT-P: a rectangle list, two triangles each, which the vertex stage
   makes. PG-VAR is the pipeline state, for PATCH-PIPELINE"
  (let ((gv (gensym "G")) (cnt (gensym "CNT")) (fv (gensym "FIRST")) (vs (gensym "VS")) (fs (gensym "FS"))
        (tex (gensym "TEX")) (rec (gensym "RECT")) (ix (gensym "INDEXED")) (gt (gensym "GT")) (topo (gensym "TOPO"))
        (listed (gensym "LISTED")) (at (gensym "AT")) (n (gensym "N")) (kv (gensym "K")) (largest (gensym "MAX")))
    (flet ((skip (why) `(return-from replay-draw (present-replay-skip-draw ,p-var ,why))))
      `(block replay-draw
         (let ((,p-var *present*))
           (declare (type present ,p-var))
           (when (= (pr-open ,p-var) 0) (return-from replay-draw nil))
           (present-frame ,p-var)
           (let* ((,gv ,g) (,pg-var *present-gfx*) (,cnt ,count) (,rec ,(if rect-p `(if ,rect-p 1 0) 0))
                  (,ix (if ,indexed-p 1 0)) (,fv (if (= ,ix 1) ,first 0)) (,at 0) (,n 0))
             (declare (type gfx ,gv ,pg-var) (type u32 ,cnt ,fv ,at ,n) (type u1 ,rec ,ix))
             (when (= ,cnt 0) (return-from replay-draw nil))
             ,@(when pre-derive `(,pre-derive))
             (unless (present-valid-viewport-p ,gv 32768.0) ,(skip 6))
             (when (= ,walk-form 0) ,(skip 1))
             (let ((,vs ,compile-vs) (,fs ,compile-fs))
               (declare (type u64 ,vs ,fs))
               (when (or (= ,vs 0) (= ,fs 0)) ,(skip 2))
               (when (= ,stage-data 0) ,(skip 3))
               (let* ((,tex ,prepare-textures) (,gt (gfx-ref ,gv primitive topology)) (,topo (present-replay-topology ,gt))
                      (,listed (if (= ,rec 1) 0 (present-replay-prims-p ,gv ,ix))))
                 (declare (type u32 ,tex) (type u8 ,gt ,topo) (type u1 ,listed))
                 (when (= (present-pass ,p-var ,gv) 0) ,(skip 4))
                 ,@(when clear-form `(,clear-form))
                 (cond ((= ,rec 1)
                        (setq ,cnt (* 6 (floor ,cnt 3)) ,ix 0 ,topo (gfx-code topology triangle-list)))
                       ((= ,topo #xFF) ,(skip 6))
                       ((or (= ,ix 1) (= ,listed 1) (= (gfx-rewrite-indexed ,gt) 1))
                        (when (= ,listed 1) (setq ,topo (present-replay-prims-topology ,gt)))
                        ;; the most either makes: three corners of a triangle for each vertex
                        (present-upload-room ,p-var (+ (* 12 ,cnt) 32))
                        (setq ,at (present-align ,p-var))
                        (let ((,largest
                                (if (= ,listed 1)
                                    (present-replay-upload-prims (,p-var ,gv ,cnt ,fv ,kv)
                                      (if (= ,ix 1) (let ((,index-var (- ,kv ,fv))) (declare (type u32 ,index-var)) ,index-form) ,kv))
                                    (present-replay-upload-indices (,p-var ,gv ,gt ,ix ,cnt ,fv ,kv)
                                      (let ((,index-var (- ,kv ,fv))) (declare (type u32 ,index-var)) ,index-form)))))
                          (declare (type u32 ,largest))
                          (when (= ,largest #xFFFFFFFF) ,(skip 3)))
                        (setq ,n (if (= ,listed 1) (present-replay-index-count) (gfx-rewrite-count ,gt ,cnt)))
                        (when (= ,n 0) ,(skip 6))))
                 (present-prepare-pipeline-gfx ,p-var ,pg-var ,gv ,vs ,fs)
                 (setf (gfx-ref ,pg-var primitive topology) ,topo
                       (gfx-ref ,pg-var viewport 0 min-depth) (min 1.0 (max 0.0 (gfx-ref ,gv viewport 0 min-depth)))
                       (gfx-ref ,pg-var viewport 0 max-depth) (min 1.0 (max 0.0 (gfx-ref ,gv viewport 0 max-depth)))
                       (gfx-ref ,pg-var blend-constant r) ,blend-r (gfx-ref ,pg-var blend-constant g) ,blend-g
                       (gfx-ref ,pg-var blend-constant b) ,blend-b (gfx-ref ,pg-var blend-constant a) ,blend-a)
                 (gfx-clamp-scissor ,pg-var ,gv 0 (pr-pass-width ,p-var) (pr-pass-height ,p-var))
                 (when (= ,rec 1) (setf (gfx-ref ,pg-var raster cull-mode) (gfx-code cull-mode none)))
                 ,@(when patch-pipeline `(,patch-pipeline))
                 (when (= (present-replay-commit-data ,p-var ,pg-var ,at ,n ,cnt ,(if tex-mask `(logand ,tex ,tex-mask) tex)) 0)
                   ,(skip 5))
                 (setf (rp-draws (rh-ctx)) (+ (rp-draws (rh-ctx)) 1) (pr-draws ,p-var) (+ (pr-draws ,p-var) 1))))))
         nil))))

;;; ---- a dispatch ----

(defmacro present-replay-read-back ((p count written addresses sizes data-at addr-var) &body on-write)
  "What a dispatch of data block DATA-AT stored in its COUNT buffers, back in the guest's memory once the GPU is done;
   ON-WRITE before each, ADDR-VAR its address"
  (let ((pv (gensym "P")) (nv (gensym "N")) (dv (gensym "DATA")) (stored (gensym "ST")) (b (gensym "B")))
    `(let ((,pv ,p) (,nv ,count) (,dv ,data-at) (,stored 0))
       (declare (type present ,pv) (type u32 ,nv ,dv ,stored))
       (dotimes (,b ,nv) (setq ,stored (logior ,stored (aref ,written ,b))))
       (unless (= ,stored 0)
         (present-flush ,pv)
         (maybe-prof-wait 0 (rh-wait))
         (dotimes (,b ,nv)
           (unless (= (aref ,written ,b) 0)
             (let ((,addr-var (aref ,addresses ,b)))
               (declare (type u64 ,addr-var))
               ,@on-write
               (rh-upload-to-guest (wrap 32 ,addr-var) (+ ,dv (aref (pc-cs-buf-off (rp-pc (rh-ctx))) ,b))
                                   (aref ,sizes ,b)))))))))

(defmacro present-replay-dispatch-data
    ((p-var nunits nsto sto-fmt base-hash rsrc2 tx ty tz lds gx gy gz extra-var
      &key walk-form prepare-storage prepare-textures compile-module stage-data
           nbuf buf-wr buf-addr buf-bytes addr-var on-writeback (aux-inc 0)))
  "Run a dispatch of GX x GY x GZ groups of TX x TY x TZ, LDS dwords of shared memory each -> nil. EXTRA-VAR is what the
   module's key has beside BASE-HASH"
  (let ((pc (gensym "PC")) (c (gensym "C")) (data (gensym "DATA")) (tex (gensym "TEX")) (mod (gensym "MOD"))
        (pipe (gensym "PIPE")) (k (gensym "K")) (gxv (gensym "GX")) (gyv (gensym "GY")) (gzv (gensym "GZ")))
    (flet ((skip (why) `(return-from replay-dispatch (present-replay-skip-dispatch ,why))))
      `(block replay-dispatch
         (let ((,p-var *present*))
           (declare (type present ,p-var))
           (when (= (pr-open ,p-var) 0) (return-from replay-dispatch nil))
           (present-frame ,p-var)
           (let* ((,c (rh-ctx)) (,pc (rp-pc ,c)) (,gxv ,gx) (,gyv ,gy) (,gzv ,gz) (,extra-var #xCBF29CE484222325) (,tex 0))
             (declare (type pair-cache ,pc) (type u32 ,gxv ,gyv ,gzv ,tex) (type u64 ,extra-var))
             (when (or (= ,gxv 0) (= ,gyv 0) (= ,gzv 0)) (return-from replay-dispatch nil))
             (when (= ,walk-form 0) ,(skip 1))
             (when (> (* 4 ,lds) (rh-shared-memory)) ,(skip 6))
             (present-end-pass ,p-var)
             (dotimes (,k 4) (setf (aref ,sto-fmt ,k) 0))
             (when (= ,prepare-storage 0) ,(skip 7))
             (setq ,tex ,prepare-textures
                   ,extra-var (present-mix (present-mix (present-mix ,extra-var ,rsrc2)
                                                        (logior ,tx (ash ,ty 16) (ash ,tz 32)))
                                           (logior (aref ,sto-fmt 0) (ash (aref ,sto-fmt 1) 8)
                                                   (ash (aref ,sto-fmt 2) 16) (ash (aref ,sto-fmt 3) 24))))
             (let ((,mod ,compile-module))
               (declare (type u64 ,mod))
               (when (= ,mod 0) ,(skip 2))
               (let ((,pipe (pair-cs-pipeline ,pc (wrap 64 (logxor ,base-hash ,extra-var)) ,mod (* ,tx ,ty ,tz)))
                     (,data ,stage-data))
                 (declare (type u64 ,pipe) (type u32 ,data))
                 (when (= ,pipe 0) ,(skip 5))
                 (when (= ,data 0) ,(skip 3))
                 (when (= (present-replay-commit-dispatch ,p-var ,pipe (- ,data 1) ,tex ,nunits ,nsto ,gxv ,gyv ,gzv ,tx ,ty ,tz) 0)
                   ,(skip 3))
                 (setf (rp-dispatches ,c) (+ (rp-dispatches ,c) 1) (rp-dispatch-aux ,c) (+ (rp-dispatch-aux ,c) ,aux-inc))
                 (maybe-prof-dispatch)
                 (present-replay-read-back (,p-var ,nbuf ,buf-wr ,buf-addr ,buf-bytes (- ,data 1) ,addr-var)
                   ,on-writeback)))))
         nil))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(present-replay-skip-draw present-replay-skip-dispatch present-replay-module present-replay-texture-shape-key
            present-replay-upload-blocks-le present-replay-block-image pair-prepare-sampled-unit present-replay-data-textures
            present-replay-storage-images present-replay-stage-compute-data present-replay-stage-draw-data
            present-replay-draw-data present-replay-dispatch-data present-clear-pass-rect present-read-image-wait
            present-color-target-image rh-ctx rh-get rh-pixel rh-dump rp-pc rp-made rp-draws rp-skips rp-why rp-why-count rp-failed-op rp-dispatches
            rp-dispatch-skips rp-dispatch-why rp-dispatch-aux rp-cs-img pc-tex-uploads pc-tex-failed)))
