;;;; state.lisp - AVM1 virtual machine state, tagged values, guest heap object model, exceptions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; ActionScript 1/2 [SWF19] chapters 4 and 5:
;;;;
;;;;   tags, vals    65536-entry tagged operand stack (sp: next free slot)
;;;;   rtags, rvals  256 tagged registers (ActionStoreRegister, ActionDefineFunction2)
;;;;   frames        call frame stack (ret-pc, ret-cend, ret-cp, ret-cplen, ret-rbase)
;;;;   pc, npc       current and next ActionRecord guest byte addresses
;;;;   cb, cend      start and end of current action block (code[0] .. end)
;;;;   cp, cplen     ActionConstantPool table of u32 string record pointers
;;;;   globals       guest object record for global variables (_root / _global)
;;;;   swfver        SWF file version (3..43; governs versioned AVM1 rules)
;;;;   heap, hend    bump-allocated guest heap for strings, objects, arrays, functions
;;;;   exc, xarg     pending exception/stop code and argument
;;;;   halt          +HALT-RUN+, +HALT-RETURN+, or +HALT-END+
;;;;
;;;; Tagged values:
;;;;   +t-undef+ (0)  undefined
;;;;   +t-null+  (1)  null
;;;;   +t-bool+  (2)  boolean (val = 0 or 1)
;;;;   +t-num+   (3)  IEEE 754 binary64 bit pattern (val = u64 bits)
;;;;   +t-str+   (4)  guest addr of string record (+0 len u32, +4 bytes...)
;;;;   +t-obj+   (5)  guest addr of object record
;;;;   +t-arr+   (6)  guest addr of array object record
;;;;   +t-fn+    (7)  guest addr of function record
;;;;   +t-int+   (8)  signed 32-bit integer in low 32 bits of val (ActionPush int32)
;;;;   +t-super+ (9)  guest addr of super record (+0 this u32, +4 depth u32)

(in-package :isa.avm1)

(defstruct (avm1 (:conc-name avm1-) (:predicate avm1-state-p))
  (tags (make-array 65536 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (65536)))
  (vals (make-array 65536 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (65536)))
  (rtags (make-array 65536 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (65536)))
  (rvals (make-array 65536 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (65536)))
  (fpc (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (fcend (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (fcp (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (fcplen (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (fscope (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (sp 0 :type (unsigned-byte 16))
  (depth 0 :type (unsigned-byte 16))
  (pc 0 :type (unsigned-byte 32))
  (npc 0 :type (unsigned-byte 32))
  (cb 0 :type (unsigned-byte 32))
  (cend 0 :type (unsigned-byte 32))
  (cp 0 :type (unsigned-byte 32))
  (cplen 0 :type (unsigned-byte 32))
  (globals 0 :type (unsigned-byte 32))
  ;; current variable scope object (a clip's object while its timeline runs),
  ;; 0 to use globals
  (scope 0 :type (unsigned-byte 32))
  (swfver 8 :type (unsigned-byte 8))
  (heap 0 :type (unsigned-byte 32))
  (hend 0 :type (unsigned-byte 32))
  (hbase 0 :type (unsigned-byte 32))
  (exc 0 :type (unsigned-byte 8))
  (xarg 0 :type (unsigned-byte 32))
  (halt 0 :type (unsigned-byte 8))
  ;; ActionWith blocks: saved code bounds, scope object and its prototype
  (wdepth 0 :type (unsigned-byte 16))
  (wcend (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (wcp (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (wcplen (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (wglobals (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (wscope (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (wobj (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (wproto (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  ;; ActionTry frames: saved block bounds, stack/with state, catch target and phase
  (tdepth 0 :type (unsigned-byte 16))
  (tcend (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tcp (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tcplen (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tcalldepth (make-array 256 :element-type '(unsigned-byte 16) :initial-element 0)
   :type (simple-array (unsigned-byte 16) (256)))
  (tsp (make-array 256 :element-type '(unsigned-byte 16) :initial-element 0)
   :type (simple-array (unsigned-byte 16) (256)))
  (twdepth (make-array 256 :element-type '(unsigned-byte 16) :initial-element 0)
   :type (simple-array (unsigned-byte 16) (256)))
  (tphase (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (tcatchp (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (tfinallyp (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (tcatch (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tcatchend (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tfinally (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tfinallyend (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tresume (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tisreg (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (treg (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (tname (make-array 256 :element-type '(unsigned-byte 32) :initial-element 0)
   :type (simple-array (unsigned-byte 32) (256)))
  (tpending (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (tptag (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0)
   :type (simple-array (unsigned-byte 8) (256)))
  (tpval (make-array 256 :element-type '(unsigned-byte 64) :initial-element 0)
   :type (simple-array (unsigned-byte 64) (256)))
  (ftdepth (make-array 256 :element-type '(unsigned-byte 16) :initial-element 0)
   :type (simple-array (unsigned-byte 16) (256)))
  (xtag 0 :type (unsigned-byte 8))
  (xval 0 :type (unsigned-byte 64)))

;;; halt codes
(defconstant +halt-run+ 0)
(defconstant +halt-return+ 1)
(defconstant +halt-end+ 2)

;;; exception codes
(defconstant +exc-none+ 0)
(defconstant +exc-illegal+ 1)
(defconstant +exc-unresolved+ 2)
(defconstant +exc-native+ 3)
(defconstant +exc-throw+ 4)
(defconstant +exc-refused+ 5)

;;; value tags
(defconstant +t-undef+ 0)
(defconstant +t-null+ 1)
(defconstant +t-bool+ 2)
(defconstant +t-num+ 3)
(defconstant +t-str+ 4)
(defconstant +t-obj+ 5)
(defconstant +t-arr+ 6)
(defconstant +t-fn+ 7)
(defconstant +t-int+ 8)
(defconstant +t-super+ 9)
;; property entries carrying host accessor tokens (low 16 getter, high 16 setter)
(defconstant +t-acc+ 10)

;;; native call kinds (xarg for +exc-native+)
(defconstant +nat-trace+ 1)
(defconstant +nat-timeline+ 2)
(defconstant +nat-prop+ 3)
(defconstant +nat-time+ 4)
(defconstant +nat-url+ 5)
(defconstant +nat-sprite+ 6)
(defconstant +nat-call-fn+ 7)

;;; string record (+0 len u32, +4 bytes...)
(defconstant +str-len+ 0)
(defconstant +str-data+ 4)
(defconstant +str-header+ 4)

;;; object record (+0 proto u32, +4 count u32, +8 cap u32, +12 entries u32)
(defconstant +obj-proto+ 0)
(defconstant +obj-count+ 4)
(defconstant +obj-cap+ 8)
(defconstant +obj-entries+ 12)
(defconstant +obj-header+ 16)

;;; property entry (16 bytes: +0 key-str-ea u32, +4 tag u32, +8 val u64)
(defconstant +ent-key+ 0)
(defconstant +ent-tag+ 4)
(defconstant +ent-val+ 8)
(defconstant +ent-size+ 16)

;;; function record
(defconstant +fn-code+ 0)
(defconstant +fn-len+ 4)
(defconstant +fn-flags+ 8)
(defconstant +fn-nargs+ 12)
(defconstant +fn-nregs+ 16)
(defconstant +fn-params+ 20)
(defconstant +fn-obj+ 24)
(defconstant +fn-cp+ 28)
(defconstant +fn-cplen+ 32)
(defconstant +fn-scope+ 36)
(defconstant +fn-header+ 40)
(defconstant +fn-native+ #x40000000) ; a host native class function with no bytecode

;;; per call frame: the this object and whether the frame is a constructor
(defconstant +this-max+ 256)
(defparameter *avm1-this* (make-array +this-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *avm1-ctor* (make-array +this-max+ :element-type '(unsigned-byte 8) :initial-element 0))

(defisa avm1 :width 8 :endian :little :state avm1
  :doc "ActionScript 1/2 bytecode (AVM1, SWF 3..8+)")

(defexceptions avm1 :place (avm1-exc cpu) :record ((:address (avm1-xarg cpu) 32))
  :kinds ((:illegal +exc-illegal+) (:unresolved +exc-unresolved+)
          (:native +exc-native+) (:throw +exc-throw+) (:refused +exc-refused+)))

(defregs avm1
  (val :count 65536 :width 64 :role :gpr :slot avm1-vals :doc "operand stack values")
  (tag :count 65536 :width 8 :slot avm1-tags :doc "operand stack tags")
  (rval :count 65536 :width 64 :slot avm1-rvals :doc "register values by call depth")
  (rtag :count 65536 :width 8 :slot avm1-rtags :doc "register tags by call depth")
  (sp :width 16 :slot avm1-sp)
  (depth :width 16 :slot avm1-depth)
  (cb :width 32 :slot avm1-cb)
  (cend :width 32 :slot avm1-cend)
  (cp :width 32 :slot avm1-cp)
  (cplen :width 32 :slot avm1-cplen)
  (globals :width 32 :slot avm1-globals)
  (scope :width 32 :slot avm1-scope)
  (heap :width 32 :slot avm1-heap)
  (hend :width 32 :slot avm1-hend))

(defcontrol avm1 :pc (avm1-pc cpu) :npc (avm1-npc cpu) :addr-width 32 :insn-bytes :variable :rel-base :npc)

(defun avm1-capture-scope (cpu)
  "the defining scope object recorded by the current function frame, or 0"
  (declare (type avm1 cpu))
  (let ((d (avm1-depth cpu)))
    (declare (type (unsigned-byte 16) d))
    (if (> d 0)
        (aref (avm1-fscope cpu) (wrap 16 (- d 1)))
        0)))

(defun avm1-var-obj (cpu)
  "the object that unqualified variable writes in CPU reach: its scope, or globals
   [RUFFLE core/src/avm1/scope.rs Scope::set and Scope::define_local]"
  (declare (type avm1 cpu))
  (let ((sc (avm1-scope cpu)))
    (declare (type (unsigned-byte 32) sc))
    (if (/= sc 0) sc (avm1-globals cpu))))

(defun avm1-reg-index (cpu r)
  "the flat register slot of register R in the current call frame of CPU"
  (declare (type avm1 cpu) (type u32 r))
  (wrap 32 (+ (* (avm1-depth cpu) 256) (logand r 255))))

(defmacro avm1-rtag (cpu r)
  `(aref (avm1-rtags ,cpu) (avm1-reg-index ,cpu ,r)))

(defmacro avm1-rval (cpu r)
  `(aref (avm1-rvals ,cpu) (avm1-reg-index ,cpu ,r)))

(defmem avm1 :order :le :addr-width 32)

;;; stack, heap and coercion helpers (inside WITH-ISA (AVM1))

(defun avm1-alloc (cpu bytes)
  (declare (type avm1 cpu) (type (unsigned-byte 32) bytes))
  (let ((a (avm1-heap cpu))
        (n (wrap 32 (logand (+ bytes 7) #xFFFFFFF8))))
    (declare (type (unsigned-byte 32) a n))
    (if (> (+ a n) (avm1-hend cpu))
        0
        (progn
          (setf (avm1-heap cpu) (wrap 32 (+ a n)))
          (let ((i 0))
            (declare (type (unsigned-byte 32) i))
            (loop (when (>= i n) (return))
                  (with-isa (avm1) (set-mem 8 (+ a i) 0))
                  (setq i (+ i 1))))
          a))))

(defun avm1-make-str (cpu src len)
  "allocate a string record copying LEN bytes from guest SRC, or 0 if out of heap"
  (declare (type avm1 cpu) (type (unsigned-byte 32) src len))
  (let ((s (avm1-alloc cpu (wrap 32 (+ +str-header+ len 1)))))
    (declare (type (unsigned-byte 32) s))
    (when (/= s 0)
      (with-isa (avm1)
        (set-mem 32 (+ s +str-len+) len)
        (let ((i 0))
          (declare (type (unsigned-byte 32) i))
          (loop (when (>= i len) (return))
                (set-mem 8 (+ s +str-data+ i) (mem 8 (+ src i)))
                (setq i (+ i 1))))
        (set-mem 8 (+ s +str-data+ len) 0)))
    s))

(defmacro avm1-lit (cpu s)
  "allocate a string record holding the literal S"
  (let ((buf (gensym "B")))
    `(let ((,buf (avm1-alloc ,cpu ,(logand (+ +str-header+ (length s) 1 7) #xFFFFFFF8))))
       (when (/= ,buf 0)
         (with-isa (avm1)
           (set-mem 32 (+ ,buf +str-len+) ,(length s))
           ,@(loop for ch across s for i from 0
                   collect `(set-mem 8 (+ ,buf +str-data+ ,i) ,(char-code ch)))
           (set-mem 8 (+ ,buf +str-data+ ,(length s)) 0)))
       ,buf)))

(defun avm1-str-eq (a b)
  "1 if string records A and B have identical bytes, else 0"
  (declare (type (unsigned-byte 32) a b))
  (when (= a b) (return-from avm1-str-eq 1))
  (when (or (= a 0) (= b 0)) (return-from avm1-str-eq 0))
  (with-isa (avm1)
    (let ((la (mem 32 (+ a +str-len+)))
          (lb (mem 32 (+ b +str-len+))))
      (declare (type (unsigned-byte 32) la lb))
      (unless (= la lb) (return-from avm1-str-eq 0))
      (let ((i 0))
        (declare (type (unsigned-byte 32) i))
        (loop (when (>= i la) (return 1))
              (unless (= (mem 8 (+ a +str-data+ i)) (mem 8 (+ b +str-data+ i)))
                (return 0))
              (setq i (+ i 1)))))))

(defun avm1-make-obj (cpu cap)
  "allocate an object record with capacity CAP entries, or 0 if out of heap"
  (declare (type avm1 cpu) (type (unsigned-byte 32) cap))
  (let* ((c (if (< cap 8) 8 cap))
         (o (avm1-alloc cpu +obj-header+))
         (e (avm1-alloc cpu (wrap 32 (* c +ent-size+)))))
    (declare (type (unsigned-byte 32) c o e))
    (if (or (= o 0) (= e 0))
        0
        (with-isa (avm1)
          (set-mem 32 (+ o +obj-proto+) 0)
          (set-mem 32 (+ o +obj-count+) 0)
          (set-mem 32 (+ o +obj-cap+) c)
          (set-mem 32 (+ o +obj-entries+) e)
          o))))

(defun avm1-str-len-of (s)
  "the byte length of string record S, or 0"
  (declare (type u32 s))
  (if (= s 0) 0 (with-isa (avm1) (mem 32 (+ s +str-len+)))))

(defun avm1-str-is-length (s)
  "1 if string record S is the literal length"
  (declare (type u32 s))
  (if (= s 0)
      0
      (with-isa (avm1)
        (if (and (= (mem 32 (+ s +str-len+)) 6)
                 (= (mem 8 (+ s +str-data+ 0)) 108)
                 (= (mem 8 (+ s +str-data+ 1)) 101)
                 (= (mem 8 (+ s +str-data+ 2)) 110)
                 (= (mem 8 (+ s +str-data+ 3)) 103)
                 (= (mem 8 (+ s +str-data+ 4)) 116)
                 (= (mem 8 (+ s +str-data+ 5)) 104))
            1 0))))

(defun avm1-key-string (cpu tag val)
  "a string record for an integer key (TAG, VAL) -> record, or 0"
  (declare (type avm1 cpu) (type u8 tag) (type u64 val))
  (if (or (= tag +t-int+) (= tag +t-num+))
    (with-isa (avm1)
      (let* ((n (avm1-to-u32 tag val))
             (buf (avm1-alloc cpu 16)))
        (declare (type u32 n buf))
        (if (/= buf 0)
          (let ((len 0))
            (declare (type u32 len))
            (if (= n 0)
                (progn (set-mem 8 (+ buf +str-data+) 48) (setq len 1))
                (let ((tmp n) (digits 0))
                  (declare (type u32 tmp digits))
                  (loop (when (= tmp 0) (return))
                        (setq tmp (floor tmp 10) digits (+ digits 1)))
                  (setq len digits tmp n)
                  (loop (when (= digits 0) (return))
                        (setq digits (- digits 1))
                        (set-mem 8 (+ buf +str-data+ digits) (+ 48 (mod tmp 10)))
                        (setq tmp (floor tmp 10)))))
            (set-mem 32 (+ buf +str-len+) len)
            (set-mem 8 (+ buf +str-data+ len) 0)
            buf) 0)))
    0))

(defun avm1-i32-str (cpu n)
  "a string record holding signed N in decimal, or 0"
  (declare (type avm1 cpu) (type s32 n))
  (let* ((neg (if (< n 0) 1 0))
         (m (if (< n 0) (wrap 32 (- n)) (wrap 32 n)))
         (buf (avm1-alloc cpu 24))
         (digits 1)
         (mm m))
    (declare (type u32 neg m buf digits mm))
    (when (= buf 0) (return-from avm1-i32-str 0))
    (loop while (>= mm 10) do (setq mm (floor mm 10) digits (+ digits 1)))
    (when (= neg 1) (with-isa (avm1) (set-mem 8 buf 45)))
    (let ((i 0) (mv m))
      (declare (type u32 i mv))
      (loop while (< i digits) do
        (setq i (+ i 1))
        (with-isa (avm1)
          (set-mem 8 (+ buf neg (- digits i)) (+ 48 (mod mv 10))))
        (setq mv (floor mv 10))))
    (avm1-make-str cpu buf (+ neg digits))))

(defun avm1-val-to-str (cpu tag val)
  "the string record for tagged value (TAG, VAL), or 0 on allocation failure"
  (declare (type avm1 cpu) (type u8 tag) (type u64 val))
  (cond ((= tag +t-str+) (wrap 32 val))
        ((= tag +t-int+) (avm1-i32-str cpu (sext 32 (wrap 32 val))))
        ((= tag +t-num+) (avm1-i32-str cpu (sext 32 (avm1-to-i32 tag val))))
        ((= tag +t-bool+) (if (/= val 0) (avm1-lit cpu "true") (avm1-lit cpu "false")))
        ((= tag +t-null+) (avm1-lit cpu "null"))
        ((= tag +t-undef+) (avm1-lit cpu "undefined"))
        (t (avm1-lit cpu "[object Object]"))))

(defun avm1-arr-length (obj)
  "the length of array object OBJ: the largest decimal key plus one"
  (declare (type u32 obj))
  (when (= obj 0) (return-from avm1-arr-length 0))
  (with-isa (avm1)
    (let ((n (mem 32 (+ obj +obj-count+)))
          (ents (mem 32 (+ obj +obj-entries+)))
          (best 0))
      (declare (type u32 n ents best))
      (dotimes (i n best)
        (let* ((k (mem 32 (+ ents (* i +ent-size+) +ent-key+)))
               (l (if (= k 0) 0 (mem 32 (+ k +str-len+))))
               (v 0)
               (ok 1)
               (j 0))
          (declare (type u32 k l v j) (type u32 ok))
          (when (and (> l 0) (<= l 10))
            (loop while (< j l) do
              (let ((c (mem 8 (+ k +str-data+ j))))
                (declare (type u32 c))
                (if (and (>= c 48) (<= c 57))
                    (setq v (+ (* v 10) (- c 48)) j (+ j 1))
                    (setq ok 0 j l))))
            (when (and (= ok 1) (>= (+ v 1) best))
              (setq best (+ v 1)))))))))

(defun avm1-obj-ok (obj)
  "1 if OBJ looks like an object record with a bounded property table, else 0"
  (declare (type (unsigned-byte 32) obj))
  (when (or (= obj 0) (/= (logand obj 7) 0)) (return-from avm1-obj-ok 0))
  (with-isa (avm1)
    (let ((cnt (mem 32 (+ obj +obj-count+)))
          (cap (mem 32 (+ obj +obj-cap+)))
          (ents (mem 32 (+ obj +obj-entries+))))
      (declare (type (unsigned-byte 32) cnt cap ents))
      (if (and (<= cnt cap)
               (>= cap 8)
               (<= cap 65536)
               (= (logand ents 7) 0)
               (<= (+ obj +obj-header+) ents))
          1 0))))

(defun avm1-proto-cycle-p (obj proto)
  "1 if setting OBJ's prototype to PROTO would make a cycle, else 0"
  (declare (type (unsigned-byte 32) obj proto))
  (let ((p proto) (n 0))
    (declare (type (unsigned-byte 32) p n))
    (loop
      (when (or (= p 0) (>= n 256)) (return 0))
      (when (= p obj) (return 1))
      (when (= (avm1-obj-ok p) 0) (return 0))
      (setq p (with-isa (avm1) (mem 32 (+ p +obj-proto+))) n (+ n 1)))))

(defun avm1-obj-set-proto-checked (obj proto)
  "set OBJ's prototype to PROTO when both are plausible objects and no cycle results -> 1 or 0"
  (declare (type (unsigned-byte 32) obj proto))
  (if (or (= obj 0) (= proto 0)
          (/= (avm1-obj-ok obj) 1)
          (/= (avm1-obj-ok proto) 1)
          (/= (avm1-proto-cycle-p obj proto) 0))
      0
      (progn (with-isa (avm1) (set-mem 32 (+ obj +obj-proto+) proto)) 1)))

(defun avm1-obj-find (obj key-str)
  "index of entry matching KEY-STR in OBJ, or #xFFFFFFFF"
  (declare (type (unsigned-byte 32) obj key-str))
  (when (= (avm1-obj-ok obj) 0) (return-from avm1-obj-find #xFFFFFFFF))
  (with-isa (avm1)
    (let ((cnt (mem 32 (+ obj +obj-count+)))
          (ents (mem 32 (+ obj +obj-entries+)))
          (i 0))
      (declare (type (unsigned-byte 32) cnt ents i))
      (loop (when (>= i cnt) (return #xFFFFFFFF))
            (when (= (avm1-str-eq (mem 32 (+ ents (* i +ent-size+) +ent-key+)) key-str) 1)
              (return i))
            (setq i (+ i 1))))))

(declaim (type (unsigned-byte 8) *avm1-res-tag*) (type (unsigned-byte 64) *avm1-res-val*)
         (type (unsigned-byte 32) *avm1-res-depth*))
(defparameter *avm1-res-tag* 0)
(defparameter *avm1-res-val* 0)
(defparameter *avm1-res-depth* 0)

(defun avm1-obj-get (obj key-str)
  "return 1 if KEY-STR is found on OBJ or its prototypes (setting *AVM1-RES-TAG* and
   *AVM1-RES-VAL*), else 0"
  (declare (type (unsigned-byte 32) obj key-str))
  (let ((o obj) (dep 0))
    (declare (type (unsigned-byte 32) o dep))
    (loop
      (when (or (= o 0) (>= dep 256) (= (avm1-obj-ok o) 0))
        (setq *avm1-res-tag* +t-undef+ *avm1-res-val* 0 *avm1-res-depth* 0)
        (return 0))
      (let ((idx (avm1-obj-find o key-str)))
        (declare (type (unsigned-byte 32) idx))
        (when (/= idx #xFFFFFFFF)
          (with-isa (avm1)
            (let ((e (+ (mem 32 (+ o +obj-entries+)) (* idx +ent-size+))))
              (setq *avm1-res-tag* (wrap 8 (mem 32 (+ e +ent-tag+)))
                    *avm1-res-val* (mem 64 (+ e +ent-val+))
                    *avm1-res-depth* dep)))
          (return 1)))
      (setq o (with-isa (avm1) (mem 32 (+ o +obj-proto+))) dep (+ dep 1)))))

(defun avm1-make-super (cpu this depth)
  "make a super view of object THIS at prototype DEPTH -> record addr, or 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) this depth))
  (let ((r (avm1-alloc cpu 8)))
    (declare (type (unsigned-byte 32) r))
    (when (/= r 0)
      (with-isa (avm1)
        (set-mem 32 (+ r 0) this)
        (set-mem 32 (+ r 4) depth)))
    r))

(defun avm1-super-this (v)
  "the bound this object of super record V"
  (declare (type (unsigned-byte 32) v))
  (if (= v 0) 0 (with-isa (avm1) (mem 32 (+ v 0)))))

(defun avm1-super-depth (v)
  "the prototype depth of super record V"
  (declare (type (unsigned-byte 32) v))
  (if (= v 0) 0 (with-isa (avm1) (mem 32 (+ v 4)))))

(defun avm1-super-base (cpu this depth)
  "the prototype reached by walking DEPTH links from object THIS, or 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) this depth))
  (let ((p this) (i 0))
    (declare (type (unsigned-byte 32) p i))
    (loop while (and (< i depth) (/= p 0)) do
      (setq p (with-isa (avm1) (mem 32 (+ p +obj-proto+))) i (+ i 1)))
    (if (= i depth) p 0)))

(defun avm1-super-proto (cpu this depth)
  "the prototype above the base of super at DEPTH from THIS, or 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) this depth))
  (let ((base (avm1-super-base cpu this depth)))
    (declare (type (unsigned-byte 32) base))
    (if (= base 0) 0 (with-isa (avm1) (mem 32 (+ base +obj-proto+))))))

(defun avm1-obj-count (obj)
  "the number of own entries of OBJ"
  (declare (type (unsigned-byte 32) obj))
  (if (= obj 0) 0 (with-isa (avm1) (mem 32 (+ obj +obj-count+)))))

(defun avm1-obj-key-at (obj i)
  "the key string record of own entry I of OBJ, or 0"
  (declare (type (unsigned-byte 32) obj i))
  (when (= obj 0) (return-from avm1-obj-key-at 0))
  (with-isa (avm1)
    (let ((ents (mem 32 (+ obj +obj-entries+))))
      (declare (type (unsigned-byte 32) ents))
      (mem 32 (+ ents (* i +ent-size+) +ent-key+)))))

(defun avm1-obj-del (obj key-str)
  "delete own property KEY-STR of OBJ -> 1 if it was there, else 0"
  (declare (type (unsigned-byte 32) obj key-str))
  (when (= obj 0) (return-from avm1-obj-del 0))
  (let ((idx (avm1-obj-find obj key-str)))
    (declare (type (unsigned-byte 32) idx))
    (if (= idx #xFFFFFFFF)
        0
        (with-isa (avm1)
          (let* ((cnt (mem 32 (+ obj +obj-count+)))
                 (ents (mem 32 (+ obj +obj-entries+)))
                 (last (wrap 32 (- cnt 1)))
                 (e (+ ents (* idx +ent-size+)))
                 (le (+ ents (* last +ent-size+))))
            (declare (type (unsigned-byte 32) cnt ents last e le))
            (when (/= idx last)
              (set-mem 32 (+ e +ent-key+) (mem 32 (+ le +ent-key+)))
              (set-mem 32 (+ e +ent-tag+) (mem 32 (+ le +ent-tag+)))
              (set-mem 64 (+ e +ent-val+) (mem 64 (+ le +ent-val+))))
            (set-mem 32 (+ obj +obj-count+) last)
            1)))))

;;; ActionScript 2 interfaces: each constructor prototype records up to
;;; 32 interface prototypes once, and instanceOf walks those trees.
;;; [RUFFLE] core/src/avm1/object.rs is_instance_of and
;;; core/src/avm1/activation.rs action_implements_op.
(defconstant +avm1-iface-owner-max+ 128)
(defconstant +avm1-iface-list-max+ 32)
(defparameter *avm1-iface-owners* (make-array +avm1-iface-owner-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *avm1-iface-counts* (make-array +avm1-iface-owner-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *avm1-iface-protos* (make-array (* +avm1-iface-owner-max+ +avm1-iface-list-max+) :element-type '(unsigned-byte 32) :initial-element 0))

(defun avm1-interfaces-reset-range (lo hi)
  "forget implemented interface prototypes owned by heap range LO to HI"
  (declare (type u32 lo hi))
  (let ((i 0))
    (declare (type u32 i))
    (loop while (< i +avm1-iface-owner-max+) do
      (let ((owner (aref *avm1-iface-owners* i)))
        (declare (type u32 owner))
        (when (and (/= owner 0) (>= owner lo) (< owner hi))
          (setf (aref *avm1-iface-owners* i) 0
                (aref *avm1-iface-counts* i) 0)))
      (setq i (+ i 1))))
  nil)

(defun avm1-interfaces-begin (owner)
  "start an interface list on prototype OWNER -> slot, -1 when already touched, or -2 when full"
  (declare (type u32 owner))
  (let ((slot -1) (i 0) (seen 0))
    (declare (type s32 slot) (type u32 i) (type u8 seen))
    (loop while (< i +avm1-iface-owner-max+) do
      (cond ((= (aref *avm1-iface-owners* i) owner)
             (setq seen 1)
             (return))
            ((and (= slot -1) (= (aref *avm1-iface-owners* i) 0))
             (setq slot (wrap 32 i))))
      (setq i (+ i 1)))
    (when (= seen 1) (return-from avm1-interfaces-begin -1))
    (when (< slot 0) (return-from avm1-interfaces-begin -2))
    (setf (aref *avm1-iface-owners* slot) owner
          (aref *avm1-iface-counts* slot) 0)
    slot))

(defun avm1-interfaces-add (slot proto)
  "append interface prototype PROTO to slot SLOT -> 1 or 0 when full"
  (declare (type s32 slot) (type u32 proto))
  (when (or (< slot 0) (>= slot +avm1-iface-owner-max+) (= proto 0))
    (return-from avm1-interfaces-add 0))
  (let ((n (aref *avm1-iface-counts* slot)))
    (declare (type u8 n))
    (if (< n +avm1-iface-list-max+)
        (progn
          (setf (aref *avm1-iface-protos*
                      (+ (* slot +avm1-iface-list-max+) n))
                proto
                (aref *avm1-iface-counts* slot) (+ n 1))
          1)
        0)))

(defun avm1-interface-match (iface target depth)
  "1 when interface prototype IFACE equals TARGET or implements TARGET through interfaces"
  (declare (type u32 iface target depth))
  (when (or (= iface 0) (= target 0) (>= depth 64))
    (return-from avm1-interface-match 0))
  (when (= iface target) (return-from avm1-interface-match 1))
  (let ((i 0) (found 0))
    (declare (type u32 i) (type u8 found))
    (loop while (and (< i +avm1-iface-owner-max+) (= found 0)) do
      (when (= (aref *avm1-iface-owners* i) iface)
        (let ((n (aref *avm1-iface-counts* i))
              (j 0)
              (base (* i +avm1-iface-list-max+)))
          (declare (type u8 n) (type u32 j base))
          (loop while (and (< j n) (= found 0)) do
            (when (= (avm1-interface-match
                      (aref *avm1-iface-protos* (+ base j))
                      target (+ depth 1)) 1)
              (setq found 1))
            (setq j (+ j 1)))))
      (setq i (+ i 1)))
    found))

(defun avm1-interfaces-contain-p (owner target)
  "1 when prototype OWNER's implemented interface tree contains TARGET"
  (declare (type u32 owner target))
  (let ((i 0) (found 0))
    (declare (type u32 i) (type u8 found))
    (loop while (and (< i +avm1-iface-owner-max+) (= found 0)) do
      (when (= (aref *avm1-iface-owners* i) owner)
        (let ((n (aref *avm1-iface-counts* i))
              (j 0)
              (base (* i +avm1-iface-list-max+)))
          (declare (type u8 n) (type u32 j base))
          (loop while (and (< j n) (= found 0)) do
            (when (= (avm1-interface-match
                      (aref *avm1-iface-protos* (+ base j)) target 0) 1)
              (setq found 1))
            (setq j (+ j 1)))))
      (setq i (+ i 1)))
    found))

(defun avm1-instance-of (cpu obj proto)
  "1 if prototype PROTO is in OBJ's prototype chain or interface trees, else 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) obj proto))
  (declare (ignore cpu))
  (when (or (= obj 0) (= proto 0)) (return-from avm1-instance-of 0))
  (let ((p (with-isa (avm1) (mem 32 (+ obj +obj-proto+))))
        (n 0))
    (declare (type (unsigned-byte 32) p n))
    (loop
      (when (or (= p 0) (>= n 256)) (return 0))
      (when (= p proto) (return 1))
      (when (= (avm1-interfaces-contain-p p proto) 1) (return 1))
      (setq p (with-isa (avm1) (mem 32 (+ p +obj-proto+)))
            n (+ n 1)))))

(defun avm1-obj-set (cpu obj key-str tag val)
  "set property KEY-STR on OBJ to (TAG, VAL); returns 1 on success, 0 if full"
  (declare (type avm1 cpu) (type (unsigned-byte 32) obj key-str)
           (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (when (= obj 0) (return-from avm1-obj-set 0))
  (with-isa (avm1)
    (let ((idx (avm1-obj-find obj key-str))
          (ents (mem 32 (+ obj +obj-entries+))))
      (declare (type (unsigned-byte 32) idx ents))
      (when (/= idx #xFFFFFFFF)
        (let ((e (+ ents (* idx +ent-size+))))
          (set-mem 32 (+ e +ent-tag+) tag)
          (set-mem 64 (+ e +ent-val+) val)
          (return-from avm1-obj-set 1)))
      (let ((cnt (mem 32 (+ obj +obj-count+)))
            (cap (mem 32 (+ obj +obj-cap+))))
        (declare (type (unsigned-byte 32) cnt cap))
        (when (>= cnt cap)
          (let* ((ncap (* cap 2))
                 (nents (avm1-alloc cpu (wrap 32 (* ncap +ent-size+)))))
            (when (= nents 0) (return-from avm1-obj-set 0))
            (let ((i 0))
              (declare (type (unsigned-byte 32) i))
              (loop (when (>= i (* cnt +ent-size+)) (return))
                    (set-mem 8 (+ nents i) (mem 8 (+ ents i)))
                    (setq i (+ i 1))))
            (set-mem 32 (+ obj +obj-cap+) ncap)
            (set-mem 32 (+ obj +obj-entries+) nents)
            (setq ents nents)))
        (let ((e (+ ents (* cnt +ent-size+))))
          (set-mem 32 (+ e +ent-key+) key-str)
          (set-mem 32 (+ e +ent-tag+) tag)
          (set-mem 64 (+ e +ent-val+) val)
          (set-mem 32 (+ obj +obj-count+) (+ cnt 1))
          1)))))

(defun avm1-obj-set-proto (obj proto)
  "set the prototype record of OBJ to PROTO"
  (declare (type (unsigned-byte 32) obj proto))
  (when (/= obj 0)
    (with-isa (avm1) (set-mem 32 (+ obj +obj-proto+) proto)))
  nil)

(defun avm1-fn-props (cpu fn-ea)
  "the property object of function FN-EA, or 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) fn-ea))
  (if (= fn-ea 0) 0 (with-isa (avm1) (mem 32 (+ fn-ea +fn-obj+)))))

(defun avm1-fn-native-p (cpu fn-ea)
  "1 if function FN-EA is a host native class function, else 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) fn-ea))
  (if (and (/= fn-ea 0)
           (/= (logand (with-isa (avm1) (mem 32 (+ fn-ea +fn-flags+)))
                       +fn-native+) 0))
      1 0))

(defun avm1-fn-init (cpu fn-ea)
  "give the function FN-EA a property object holding a new prototype object -> 1 or 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) fn-ea))
  (let ((props (avm1-make-obj cpu 8))
        (proto (avm1-make-obj cpu 8))
        (key (avm1-lit cpu "prototype")))
    (declare (type (unsigned-byte 32) props proto key))
    (if (or (= props 0) (= proto 0) (= key 0))
        0
        (progn
          (with-isa (avm1) (set-mem 32 (+ fn-ea +fn-obj+) props))
          (avm1-obj-set cpu props key +t-obj+ (wrap 64 proto))))))

(defun avm1-prototype-of (cpu tag val)
  "the prototype object of the value (TAG, VAL) -> object address, or 0"
  (declare (type avm1 cpu) (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (let ((key (avm1-lit cpu "prototype"))
        (owner 0))
    (declare (type (unsigned-byte 32) key owner))
    (cond ((= tag +t-fn+) (setq owner (avm1-fn-props cpu (wrap 32 val))))
          ((or (= tag +t-obj+) (= tag +t-arr+)) (setq owner (wrap 32 val))))
    (if (and (/= owner 0) (/= key 0) (= (avm1-obj-get owner key) 1)
             (= *avm1-res-tag* +t-obj+)
             (= (avm1-obj-ok (wrap 32 *avm1-res-val*)) 1))
        (wrap 32 *avm1-res-val*)
        0)))

(defun avm1-new-instance (cpu fn-ea)
  "make an instance of function FN-EA with its prototype object -> object, or 0"
  (declare (type avm1 cpu) (type (unsigned-byte 32) fn-ea))
  (let ((proto (avm1-prototype-of cpu +t-fn+ (wrap 64 fn-ea)))
        (o (avm1-make-obj cpu 8)))
    (declare (type (unsigned-byte 32) proto o))
    (when (and (/= o 0) (/= proto 0))
      (with-isa (avm1) (set-mem 32 (+ o +obj-proto+) proto)))
    o))

(defun avm1-frame-this (cpu)
  "the this object of the current call frame, or 0"
  (declare (type avm1 cpu))
  (let ((d (avm1-depth cpu)))
    (declare (type (unsigned-byte 16) d))
    (if (> d 0) (aref *avm1-this* (wrap 16 (- d 1))) 0)))

(defun avm1-frame-set-this (cpu o)
  "set the this object of the current call frame"
  (declare (type avm1 cpu) (type (unsigned-byte 32) o))
  (let ((d (avm1-depth cpu)))
    (declare (type (unsigned-byte 16) d))
    (when (> d 0) (setf (aref *avm1-this* (wrap 16 (- d 1))) o)))
  nil)

(defun avm1-frame-set-ctor (cpu flag)
  "mark the current call frame as a constructor frame"
  (declare (type avm1 cpu) (type (unsigned-byte 8) flag))
  (let ((d (avm1-depth cpu)))
    (declare (type (unsigned-byte 16) d))
    (when (> d 0) (setf (aref *avm1-ctor* (wrap 16 (- d 1))) flag)))
  nil)

;;; ECMA-262 / AVM1 type conversions

(defun avm1-to-f64 (tag val)
  "convert tagged value (TAG, VAL) to IEEE binary64 bits"
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (cond ((= tag +t-num+) val)
        ((= tag +t-int+) (int-to-f :f64 :rne (sext 32 val)))
        ((= tag +t-bool+) (if (/= val 0) #x3FF0000000000000 0))
        ((= tag +t-null+) 0)
        ((= tag +t-undef+) #x7FF8000000000000)         ; NaN (SWF 5+; SWF 4 uses 0)
        (t #x7FF8000000000000)))

(defun avm1-to-i32 (tag val)
  "convert tagged value (TAG, VAL) to signed 32-bit integer wrapped to u32"
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (if (= tag +t-int+)
      (wrap 32 val)
      (let ((d (avm1-to-f64 tag val)))
        (declare (type (unsigned-byte 64) d))
        (if (or (fnan-p :f64 d) (finf-p :f64 d) (fzero-p :f64 d))
            0
            ;; ToInt32: truncate toward zero, modulo 2^32
            (wrap 32 (fcvt-to-int :f64 :rtz d -4611686018427387904 4611686018427387903))))))

(defun avm1-to-u32 (tag val)
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (wrap 32 (avm1-to-i32 tag val)))

(defun avm1-to-bool (tag val)
  "1 if truthy, 0 if falsy [SWF19]"
  (declare (type (unsigned-byte 8) tag) (type (unsigned-byte 64) val))
  (cond ((= tag +t-bool+) (b2i (/= val 0)))
        ((= tag +t-int+) (b2i (/= (wrap 32 val) 0)))
        ((= tag +t-num+) (if (or (fnan-p :f64 val) (fzero-p :f64 val)) 0 1))
        ((or (= tag +t-undef+) (= tag +t-null+)) 0)
        ((= tag +t-str+) (b2i (> (with-isa (avm1) (mem 32 (+ (wrap 32 val) +str-len+))) 0)))
        (t 1)))
