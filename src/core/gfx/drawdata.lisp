;;;; drawdata.lisp - a draw's guest data on its way to a presenter: elements, uniform buffers, vertices, surfaces.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The same walk for every GPU host whose presenter runs a guest's draws (src/present/vkgfx.lisp on Vulkan,
;;;; src/present/mtlgfx.lisp on Metal). A host gives these, functions or macros, as its upload space takes them:
;;;;
;;;;   (present-put32 at v)                     a word at offset AT of the upload space
;;;;   (present-put-guest at ea bytes swap)     guest bytes into it, every SWAP bytes reversed (0, 1: as they are)
;;;;   (present-get-guest ea at bytes swap)     bytes of a surface read back, to the guest
;;;;   (present-surface-transform code)         a colour format's transform: 0 copy, 1 repack, n swap
;;;;   (present-data-begin p) -> at             room for a draw's uniform data, or #xFFFFFFFF
;;;;   (present-data-bind p at)                 the block at AT is the draw's (the programs' storage binding 2)
;;;;   (present-stream-format code)             the host's vertex format of a guest's, 0 for none
;;;;   (present-stream-begin pg)                no vertex stream bound yet
;;;;   (present-stream-stage p code base n stride gbytes) -> at    N elements staged, or #xFFFFFFFF
;;;;   (present-stream-bind pg loc at code stride instanced)       the stream at AT feeds attribute LOC
;;;;   (present-stream-end pg)

(in-package :present)

;;; ---- elements ------------------------------------------------------------------------------------------

(defmacro present-convert-le ((transform repack put-guest put) use code src dst n gbytes hbytes)
  "Convert N little-endian guest elements/blocks of format CODE (USE :texture or :vertex) from SRC (GBYTES apart) to
   upload DST (HBYTES apart), by the host's macros: repacked by REPACK when TRANSFORM is 1 (PUT writes 1, 2, 4 or 8
   bytes), else copied by PUT-GUEST."
  (let ((cv (gensym "CODE")) (sv (gensym "SRC")) (dv (gensym "DST")) (nv (gensym "N"))
        (gv (gensym "GB")) (hv (gensym "HB")) (kv (gensym "K")) (s (gensym "S")) (d (gensym "D")))
    `(let ((,cv ,code) (,sv ,src) (,dv ,dst) (,nv ,n) (,gv ,gbytes) (,hv ,hbytes))
       (declare (type u32 ,cv ,sv ,dv ,nv ,gv ,hv))
       (if (= (,transform ,cv ,use) 1)
           (dotimes (,kv ,nv)
             (let ((,s (wrap 32 (+ ,sv (* ,kv ,gv)))) (,d (+ ,dv (* ,kv ,hv))))
               (declare (type u32 ,s ,d) (ignorable ,s ,d))
               (macrolet ((rd (bytes off)
                            (if (= bytes 3)
                                `(logior (mem-read 16 (+ ,',s ,off) :le) (ash (mem-read 8 (+ ,',s ,off 2)) 16))
                                `(mem-read ,(* 8 bytes) (+ ,',s ,off) :le)))
                          (wr (bytes off val) `(,',put ,bytes ,',d ,off ,val)))
                 (,repack ,cv ,use rd wr))))
           (,put-guest ,dv ,sv (* ,nv ,gv) 0)))))

(defmacro define-present-tex-swizzle (name channel)
  "NAME: the component mapping word of texture unit U's view, by the host's CHANNEL macro over its formats"
  `(defun ,name (code g u rtt)
     "view component mapping word for texture unit U: its swizzle over format CODE's channels (or the raw channels
      when RTT = 1)"
     (declare (type u32 code) (type gfx g) (type u8 u) (type u1 rtt))
     (let ((w 0))
       (declare (type u32 w))
       (dotimes (o 4)
         (let* ((s (case o (0 (gfx-ref g texture u swizzle-r)) (1 (gfx-ref g texture u swizzle-g))
                     (2 (gfx-ref g texture u swizzle-b)) (otherwise (gfx-ref g texture u swizzle-a))))
                (v (if (or (< s (gfx-code component-swizzle r)) (= rtt 1))
                       s
                       (,channel code (- s (gfx-code component-swizzle r))))))
           (setq w (logior w (ash v (* 8 o))))))
       w)))

(defun present-texture-shape-key (g u)
  "FNV-1a key of abstract gfx texture unit U's shape (format, dimensions, pitch, tile mode, layout)."
  (declare (type gfx g) (type u8 u))
  (present-mix (present-mix (present-mix #xCBF29CE484222325 (gfx-ref g texture u format))
                            (logior (gfx-ref g texture u width) (ash (gfx-ref g texture u height) 16)
                                    (ash (gfx-ref g texture u depth) 32)))
               (logior (gfx-ref g texture u pitch) (ash (gfx-ref g texture u tile-mode) 16)
                       (ash (gfx-ref g texture u layout) 24))))

;;; ---- uniform buffers ------------------------------------------------------------------------------------

(defmacro present-replay-uniform-data ((p vs fs s-var c-var w0 w1 w2 w3 w4) addr-form)
  "Stage 2 stages x 16 uniform buffers from PROGS-UNIT plus 5 trailer u32 words into P's data block -> 1 or 0."
  (let ((pv (gensym "P")) (vsv (gensym "VS")) (fsv (gensym "FS")) (at (gensym "AT")) (next (gensym "NEXT"))
        (slot (gensym "SLOT")) (words (gensym "WORDS")) (addr (gensym "ADDR")))
    `(block replay-udata
       (let* ((,pv ,p) (,vsv ,vs) (,fsv ,fs) (,at (present-data-begin ,pv)) (,next 64))
         (declare (type present ,pv) (type u32 ,vsv ,fsv ,at ,next))
         (when (= ,at #xFFFFFFFF) (return-from replay-udata 0))
         (dotimes (,s-var 2)
           (let ((,slot (- (if (= ,s-var 0) ,vsv ,fsv) 1)))
             (declare (type u32 ,slot))
             (dotimes (,c-var 16)
               (let ((,words (if (< ,c-var 15) (progs-unit ,slot ,c-var) 0)) (,addr ,addr-form))
                 (declare (type u32 ,words ,addr))
                 (if (or (= ,words 0) (= ,addr 0))
                     (present-put32 (+ ,at (* 4 (+ ,c-var (* 16 ,s-var)))) 0)
                     (progn
                       (when (> (+ ,at (* 4 (+ ,next ,words))) (pr-upload-size ,pv)) (return-from replay-udata 0))
                       (present-put-guest (+ ,at (* 4 ,next)) ,addr (* 4 ,words) 0)
                       (present-put32 (+ ,at (* 4 (+ ,c-var (* 16 ,s-var)))) ,next)
                       (setq ,next (+ ,next ,words))))))))
         (present-put32 (+ ,at 128) ,w0) (present-put32 (+ ,at 132) ,w1) (present-put32 (+ ,at 136) ,w2)
         (present-put32 (+ ,at 140) ,w3) (present-put32 (+ ,at 144) ,w4)
         (setf (pr-upload ,pv) (+ ,at (* 4 ,next)))
         (present-data-bind ,pv ,at)
         1))))

;;; ---- vertices --------------------------------------------------------------------------------------------

(defmacro present-replay-upload-vertices
    ((p pg nattr used k-var loc-form code-form count-form stride-form gbytes-form base-form instanced-form))
  "Upload NATTR vertex attributes, one stream each, and configure PG's vertex bindings -> 0 ok, 1 fail."
  (let ((pv (gensym "P")) (pgv (gensym "PG")) (fed (gensym "FED")) (loc (gensym "LOC")) (code (gensym "CODE"))
        (st (gensym "ST")) (at (gensym "AT")))
    `(block replay-vtx
       (let* ((,pv ,p) (,pgv ,pg) (,fed 0))
         (declare (type present ,pv) (type gfx ,pgv) (type u32 ,fed))
         (present-stream-begin ,pgv)
         (dotimes (,k-var ,nattr)
           (let ((,loc ,loc-form) (,code ,code-form))
             (declare (type u32 ,loc ,code))
             (when (< ,loc 16)
               (when (= (present-stream-format ,code) 0) (return-from replay-vtx 1))
               (let* ((,st ,stride-form)
                      (,at (present-stream-stage ,pv ,code ,base-form ,count-form ,st ,gbytes-form)))
                 (declare (type u32 ,st ,at))
                 (when (= ,at #xFFFFFFFF) (return-from replay-vtx 1))
                 (present-stream-bind ,pgv ,loc ,at ,code ,st (if ,instanced-form 1 0))
                 (setq ,fed (logior ,fed (ash 1 ,loc)))))))
         (present-stream-end ,pgv)
         (if (= (logand ,used (lognot ,fed)) 0) 0 1)))))

;;; ---- colour surfaces -------------------------------------------------------------------------------------

(defmacro present-replay-transfer-surface ((address code w h bytes stride layout at load-p x-var y-var) pixel-addr-form)
  "Copy a linear or tiled colour surface between guest memory and upload offset AT."
  (let ((av (gensym "ADDR")) (cv (gensym "CODE")) (wv (gensym "W")) (hv (gensym "H")) (bv (gensym "BYTES"))
        (sv (gensym "STRIDE")) (lv (gensym "LAY")) (atv (gensym "AT")) (sw (gensym "SWAP")) (ga (gensym "GA"))
        (ua (gensym "UA")) (n (gensym "N")))
    `(let* ((,av ,address) (,cv ,code) (,wv ,w) (,hv ,h) (,bv ,bytes) (,sv ,stride) (,lv ,layout) (,atv ,at)
            (,sw (present-surface-transform ,cv)))
       (declare (type u32 ,av ,cv ,wv ,hv ,bv ,sv ,lv ,atv ,sw))
       (dotimes (,y-var ,hv)
         (if (= ,lv 0)
             (let ((,ga (wrap 32 (+ ,av (* ,y-var ,sv)))) (,ua (+ ,atv (* ,y-var ,wv ,bv))) (,n (* ,wv ,bv)))
               (declare (type u32 ,ga ,ua ,n))
               ,(if load-p `(present-put-guest ,ua ,ga ,n ,sw) `(present-get-guest ,ga ,ua ,n ,sw)))
             (dotimes (,x-var ,wv)
               (let ((,ga ,pixel-addr-form) (,ua (+ ,atv (* ,bv (+ ,x-var (* ,y-var ,wv))))))
                 (declare (type u32 ,ga ,ua))
                 ,(if load-p `(present-put-guest ,ua ,ga ,bv ,sw) `(present-get-guest ,ga ,ua ,bv ,sw)))))))))
