;; the C++ object model readers (src/core/rtti.lisp) on hand-built images, one for each layout the ABIs give
;; (src/core/abi.lisp, :object-model): Itanium with 8-byte pointers (sysv-x86-64), the Arm C++ ABI with 4-byte
;; pointers and T32 function pointers (aapcs32), the PS3's 4-byte pointers and OPDs, big-endian (ppc64-elf), and
;; MSVC on x64 (win64). Each image is written here byte by byte from the layouts the facts cite ([ITANIUMCXX]
;; 2.5.2, 2.9.4; [CPPABI32]; [PPC64ELF]; [MSVCRTTI]): the classes, vtables and type information found, the
;; hierarchy, the devirtualisation of calls through known and unknown vptrs, and the slots a hook rewrites

(in-package :core)

(declaim (type (simple-array u8 (16384)) *img*) (type u8 *img-be*))
(defparameter *img* (make-array 16384 :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *img-be* 0 "1: the image is big-endian")
(defconstant +img-org+ #x100000)

(defun img-read (n a)
  "the N-byte value at guest address A of the image, in its byte order (0 outside it)"
  (declare (type u64 n a))
  (let ((v 0))
    (declare (type u64 v))
    (dotimes (k n)
      (let* ((i (if (= *img-be* 1) k (- n 1 k)))
             (o (- (+ a i) +img-org+)))
        (setq v (wrap 64 (logior (ash v 8) (if (and (>= o 0) (< o 16384)) (aref *img* o) 0))))))
    v))

(defun img-put (n a v)
  (dotimes (k n)
    (let ((i (if (= *img-be* 1) (- n 1 k) k)))
      (setf (aref *img* (+ (- a +img-org+) i)) (ldb (byte 8 (* 8 k)) v)))))

(defun img-str (a s)
  (loop for ch across s for k from 0 do (setf (aref *img* (+ (- a +img-org+) k)) (char-code ch)))
  (setf (aref *img* (+ (- a +img-org+) (length s))) 0))

(defun img-clear (be) (dotimes (k 16384) (setf (aref *img* k) 0)) (setq *img-be* be))

(define-rtti ri :abi sysv-x86-64 :read img-read :classes 64 :vtables 64 :bases 64 :sites 16)
(define-rtti ra :abi aapcs32 :read img-read :classes 64 :vtables 64 :bases 64 :sites 16)
(define-rtti rp :abi ppc64-elf :read img-read :classes 64 :vtables 64 :bases 64 :sites 16)
(define-rtti rm :abi win64 :read img-read :classes 64 :vtables 64 :bases 64 :sites 16)

;;; ---- Itanium: Base; Derived : Base; Leaf : Derived; Other; Mix : Base, Other ---------------------------
;; W the pointer's bytes; CODE (a function's address in the code range: F's), the code at #x100000-#x101000,
;; the read-only data at #x101000-#x104000
(defun itanium-image (w code)
  (let* ((ro #x101000) (x1 #x103F00) (x2 #x103F40) (x3 #x103F80)
         (names '(("4Base" . #x101800) ("7Derived" . #x101810) ("4Leaf" . #x101820) ("5Other" . #x101830)
                  ("3Mix" . #x101840)))
         (tb ro) (td (+ ro (* 2 w))) (tl (+ ro (* 5 w))) (to (+ ro (* 8 w))) (tm (+ ro (* 10 w)))
         (p (+ ro #x200)))
    (dolist (n names) (img-str (cdr n) (car n)))
    (flet ((word (a v) (img-put w a v))
           (name (s) (cdr (assoc s names :test #'string=))))
      ;; the type_infos: __class (x1), __si (x2), __vmi (x3) [ITANIUMCXX] 2.9.4
      (word tb x1) (word (+ tb w) (name "4Base"))
      (word td x2) (word (+ td w) (name "7Derived")) (word (+ td (* 2 w)) tb)
      (word tl x2) (word (+ tl w) (name "4Leaf")) (word (+ tl (* 2 w)) td)
      (word to x1) (word (+ to w) (name "5Other"))
      (word tm x3) (word (+ tm w) (name "3Mix"))
      (img-put 4 (+ tm (* 2 w)) 0) (img-put 4 (+ tm (* 2 w) 4) 2)
      (word (+ tm (* 2 w) 8) tb) (word (+ tm (* 3 w) 8) (logior (ash 0 8) 2))
      (word (+ tm (* 4 w) 8) to) (word (+ tm (* 5 w) 8) (logior (ash w 8) 2))
      ;; the vtables, each [offset to top][type_info][slots], a 0 word after each group [ITANIUMCXX] 2.5.2
      (let ((groups (list (list tb 0 '(:base-d0 :base-foo :base-bar))
                          (list td 0 '(:der-d0 :base-foo :der-bar))
                          (list tl 0 '(:leaf-d0 :base-foo :leaf-bar))
                          (list to 0 '(:other-a))
                          (list tm 0 '(:mix-d0 :base-foo :base-bar :mix-extra))
                          (list tm (- w) '(:mix-other-a))
                          ;; a vtable of a class built with no RTTI: the type_info slot 0 (:untyped-vtables)
                          (list 0 0 '(:other-a :base-foo))))
            (aps nil))
        (dolist (g groups)
          (word p (ldb (byte (* 8 w) 0) (second g))) (word (+ p w) (first g))
          (push (+ p (* 2 w)) aps)
          (loop for f in (third g) for k from 0 do (word (+ p (* 2 w) (* k w)) (funcall code f)))
          (setq p (+ p (* 2 w) (* w (length (third g))) w)))
        (list :tiv (list x1 x2 x3) :aps (reverse aps) :tis (list tb td tl to tm))))))

(defparameter *fns* '(:base-d0 :base-foo :base-bar :der-d0 :der-bar :leaf-d0 :leaf-bar :other-a :mix-d0
                      :mix-extra :mix-other-a))
(defun fn-addr (f) (+ #x100000 (* 16 (1+ (position f *fns*)))))
(defun fn-name (a)
  (let ((k (and (> a #x100000) (zerop (mod (- a #x100000) 16)) (1- (/ (- a #x100000) 16)))))
    (if (and k (< k (length *fns*))) (string-downcase (symbol-name (nth k *fns*))) (format nil "#x~X" a))))

(defmacro report-rtti (p)
  (flet ((n (s) (intern (format nil "~A-~A" (symbol-name p) s) :core)))
    `(progn
       (format t "  type_info vtables: ~{#x~X~^ ~}~%" (list (aref ,(n "TIV") 1) (aref ,(n "TIV") 2) (aref ,(n "TIV") 3)))
       (format t "  ~D classes, ~D vtables~%" ,(n "NCLS") ,(n "NVT"))
       (dotimes (c ,(n "NCLS"))
         (format t "  class ~D: kind ~D, ~D base(s)~{ ~D~}, ~D derived, hierarchy ~D, primary vtable ~D~%"
                 c (aref ,(n "CLS-KIND") c) (aref ,(n "CLS-NBASE") c)
                 (loop for j below (aref ,(n "CLS-NBASE") c) collect (aref ,(n "BASE-CLS") (+ (aref ,(n "CLS-BASE0") c) j)))
                 (aref ,(n "CLS-DERIVED") c) (aref ,(n "CLS-ROOT") c) (aref ,(n "CLS-VT") c)))
       (dotimes (v ,(n "NVT"))
         (format t "  vtable ~D at #x~X: class ~D, top ~D, ~D slots:~{ ~A~}~%" v (aref ,(n "VT-AP") v)
                 (aref ,(n "VT-CLASS") v) (let ((x (aref ,(n "VT-TOP") v))) (if (logbitp 63 x) (- x (ash 1 64)) x))
                 (aref ,(n "VT-NSLOTS") v)
                 (loop for i below (aref ,(n "VT-NSLOTS") v) collect (fn-name (,(n "SLOT") (aref ,(n "VT-AP") v) i))))))))

(defmacro try-devirt (p what fact vptr off)
  (flet ((n (s) (intern (format nil "~A-~A" (symbol-name p) s) :core)))
    `(let ((k (,(n "DEVIRT") ,fact ,vptr ,off)))
       (format t "  ~A: ~[none~;direct~;guarded on the vptr~;guarded on the slot~]~@[, target ~A~]~@[, guard #x~X~], why ~D~%"
               ,what k (and (/= k 0) (fn-name ,(n "TARGET"))) (and (= k 2) ,(n "GUARD")) ,(n "WHY")))))

(defmacro try-hook (p what name slot)
  (flet ((n (s) (intern (format nil "~A-~A" (symbol-name p) s) :core)))
    `(let* ((c (,(n "CLASS-BY-HASH") ,(rtti-name-hash name))) (k (,(n "HOOK-SLOTS") c ,slot)))
       (format t "  ~A: class ~D, ~D slot(s) rewritten:~{ #x~X~}~%" ,what c k
               (loop for j below k collect (aref ,(n "SITES") j))))))

;; sysv-x86-64: 8-byte pointers, little-endian; the type_info vtables learnt from the shapes
(img-clear 0)
(let ((m (itanium-image 8 #'fn-addr)))
  (ri-reset)
  (ri-ranges #x100000 #x104000 #x101000 #x104000 #x100000 #x101000)
  (format t "sysv-x86-64 (no symbols): learnt ~D of 3; ~D vtables~%" (ri-learn) (ri-scan))
  (ri-finish)
  (report-rtti ri)
  (let ((aps (getf m :aps)))
    (try-devirt ri "Derived's vptr proven, slot 1" 1 (nth 1 aps) 8)
    (try-devirt ri "Leaf's vptr seen, slot 2" 2 (nth 2 aps) 16)
    (try-devirt ri "Derived's vptr seen, slot 1" 2 (nth 1 aps) 8)
    (try-devirt ri "Derived's vptr seen, slot 2" 2 (nth 1 aps) 16)
    (try-devirt ri "vptr unknown, slot 3" 0 0 24)
    (try-devirt ri "vptr unknown, slot 1" 0 0 8)
    (try-devirt ri "vptr unknown, slot 0" 0 0 0)
    (try-devirt ri "a vptr that is no vtable" 1 #x101008 8)
    (try-devirt ri "an offset between slots" 1 (nth 1 aps) 4)
    (try-devirt ri "a vptr seen of no RTTI, slot 0" 2 (nth 6 aps) 0))
  (try-hook ri "hook on Base slot 1" "4Base" 1)
  (try-hook ri "hook on Base slot 2" "4Base" 2)
  (try-hook ri "hook on Derived slot 2" "7Derived" 2)
  ;; the same image with symbols: the type_info vtables from their _ZTV symbols, one group from its own
  (ri-reset)
  (ri-ranges #x100000 #x104000 #x101000 #x104000 #x100000 #x101000)
  (loop for x in (getf m :tiv) for k from 1 do (ri-set-typeinfo-vtable k (- x 16)))
  (ri-add-vtable-symbol (- (nth 4 (getf m :aps)) 16))
  (format t "sysv-x86-64 (symbols): Mix's group from _ZTV: ~D vtable(s), ~D slots; then the scan adds ~D~%"
          ri-nvt (aref ri-vt-nslots 0) (ri-scan)))

;; aapcs32: 4-byte pointers, a T32 function's pointer with bit 0 set ([CPPABI32], :mode-bit 0)
(img-clear 0)
(let ((m (itanium-image 4 (lambda (f) (logior 1 (fn-addr f))))))
  (ra-reset)
  (ra-ranges #x100000 #x104000 #x101000 #x104000 #x100000 #x101000)
  (format t "aapcs32: learnt ~D of 3; ~D vtables~%" (ra-learn) (ra-scan))
  (ra-finish)
  (report-rtti ra)
  (try-devirt ra "Leaf's vptr seen, slot 2" 2 (nth 2 (getf m :aps)) 8)
  (try-devirt ra "Mix's vptr proven, slot 3" 1 (nth 4 (getf m :aps)) 12)
  (try-hook ra "hook on Base slot 1" "4Base" 1))

;; ppc64-elf (the PS3): big-endian, 4-byte pointers, a slot the address of an 8-byte OPD {entry, TOC}
(img-clear 1)
(let ((m (itanium-image 4 (lambda (f)
                            ;; the OPDs at #x103000: entry then a TOC of #x1F0000 + the function's number
                            (let ((d (+ #x103000 (* 8 (position f *fns*)))))
                              (img-put 4 d (fn-addr f)) (img-put 4 (+ d 4) (+ #x1F0000 (position f *fns*)))
                              d)))))
  (rp-reset)
  (rp-ranges #x100000 #x104000 #x101000 #x102F00 #x100000 #x101000)
  (format t "ppc64-elf: learnt ~D of 3; ~D vtables~%" (rp-learn) (rp-scan))
  (rp-finish)
  (report-rtti rp)
  (try-devirt rp "Derived's vptr proven, slot 2" 1 (nth 1 (getf m :aps)) 8)
  (format t "  its TOC #x~X~%" rp-toc))

;;; ---- MSVC x64: A; B : A ([MSVCRTTI]) -----------------------------------------------------------------
;; the image base #x100000, code #x101000-#x102000, read-only data #x102000-#x104000; every reference in the
;; RTTI a 32-bit offset from the base, the locator's pSelf its own
(img-clear 0)
(let* ((b #x100000) (ro #x102000)
       (td-a (+ ro #x100)) (td-b (+ ro #x140))
       (chd-a (+ ro #x200)) (bca-a (+ ro #x220)) (bcd-a (+ ro #x240))
       (chd-b (+ ro #x280)) (bca-b (+ ro #x2A0)) (bcd-b (+ ro #x2C0)) (bcd-ab (+ ro #x2F0))
       (col-a (+ ro #x340)) (col-b (+ ro #x360))
       (vt-a (+ ro #x400)) (vt-b (+ ro #x420)))
  (flet ((rva (a v) (img-put 4 a (- v b)))
         (f (k) (+ #x101000 (* 16 k))))
    ;; TypeDescriptors: {vftable of type_info, spare, name}
    (img-put 8 td-a (+ ro #xF00)) (img-str (+ td-a 16) ".?AVA@@")
    (img-put 8 td-b (+ ro #xF00)) (img-str (+ td-b 16) ".?AVB@@")
    ;; A's ClassHierarchyDescriptor {0, attributes, count 1, BaseClassArray}, its array, its descriptor
    (img-put 4 (+ chd-a 8) 1) (rva (+ chd-a 12) bca-a) (rva bca-a bcd-a)
    (rva bcd-a td-a) (img-put 4 (+ bcd-a 12) #xFFFFFFFF) (img-put 4 (+ bcd-a 20) #x40) (rva (+ bcd-a 24) chd-a)
    ;; B's: count 2, the array B then A
    (img-put 4 (+ chd-b 8) 2) (rva (+ chd-b 12) bca-b) (rva bca-b bcd-b) (rva (+ bca-b 4) bcd-ab)
    (rva bcd-b td-b) (img-put 4 (+ bcd-b 4) 1) (img-put 4 (+ bcd-b 12) #xFFFFFFFF) (img-put 4 (+ bcd-b 20) #x40)
    (rva (+ bcd-b 24) chd-b)
    (rva bcd-ab td-a) (img-put 4 (+ bcd-ab 12) #xFFFFFFFF) (img-put 4 (+ bcd-ab 20) #x40) (rva (+ bcd-ab 24) chd-a)
    ;; the locators {signature 1, offset, cd offset, TypeDescriptor, hierarchy, self}
    (dolist (c (list (list col-a td-a chd-a) (list col-b td-b chd-b)))
      (img-put 4 (first c) 1) (rva (+ (first c) 12) (second c)) (rva (+ (first c) 16) (third c))
      (rva (+ (first c) 20) (first c)))
    ;; the vftables: the locator's address, then the slots
    (img-put 8 vt-a col-a) (img-put 8 (+ vt-a 8) (f 1)) (img-put 8 (+ vt-a 16) (f 2))
    (img-put 8 vt-b col-b) (img-put 8 (+ vt-b 8) (f 3)) (img-put 8 (+ vt-b 16) (f 2)))
  (rm-reset)
  (rm-ranges #x100000 #x104000 #x102000 #x104000 #x101000 #x102000)
  (format t "win64: ~D vftables~%" (rm-scan))
  (rm-finish)
  (report-rtti rm)
  (try-devirt rm "B's vptr seen, slot 0" 2 (+ vt-b 8) 0)
  (try-devirt rm "A's vptr seen, slot 0" 2 (+ vt-a 8) 0)
  (try-devirt rm "vptr unknown, slot 1" 0 0 8)
  (try-hook rm "hook on A slot 1" ".?AVA@@" 1)
  (try-hook rm "hook on A slot 0" ".?AVA@@" 0)
  (rm-reset)
  (rm-ranges #x100000 #x104000 #x102000 #x104000 #x101000 #x102000)
  (rm-add-vtable-symbol (+ vt-b 8))
  (format t "win64 (symbols): B's ??_7 gives ~D vftable of ~D slots~%" rm-nvt (aref rm-vt-nslots 0)))

;; the ABIs with no object model: nothing to read, devirtualisation off
(format t "no object model: ~{~(~A~)~^ ~}~%"
        (remove-if (lambda (a) (abi-object-model a)) '(none mips-o32 sysv-x86-64 sysv-i386 aapcs64 ppc64-elf aapcs32 win64)))

;; a hook on a virtual method (src/core/hook.lisp, :via :vtable): its facts checked, its class by its name's hash,
;; which the reader above finds (Derived of the sysv-x86-64 image: class 1)
(hook-declare "Derived::bar" (hook-check-vtable "Derived::bar" '(:abi :sysv-x86-64 :ret :void :args ((this :addr))
                                                                  :via :vtable :class "7Derived" :slot 2)
                                                :sysv-x86-64))
(format t "vtable hooks: ~{~{~A #x~X slot ~D~}~^, ~}; ri finds the hash's class: ~D~%"
        (hook-vtable-decls :sysv-x86-64)
        (progn (img-clear 0) (itanium-image 8 #'fn-addr) (ri-reset)
               (ri-ranges #x100000 #x104000 #x101000 #x104000 #x100000 #x101000)
               (ri-learn) (ri-scan) (ri-finish)
               (ri-class-by-hash (second (first (hook-vtable-decls :sysv-x86-64))))))
