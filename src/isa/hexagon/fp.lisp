;;;; fp.lisp - Hexagon floating point: single and double precision on core's IEEE primitives.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The V73 PRM [HEXV73PRM] 4.3.4 and 2.2.3 (Table 2-6): IEEE single and
;;;; double precision; USR.FPRND (bits 23-22) the rounding (0 to nearest
;;;; even, 1 toward zero, 2 down, 3 up); five sticky flags (bits 1-5:
;;;; invalid, divide by zero, overflow, underflow, inexact) and their trap
;;;; enables (bits 25-29). sfmax and sfmin choose the number when one value
;;;; is a NaN (11.10.4). A conversion to an integer out of range raises invalid and
;;;; gives the closest integer; of a NaN, invalid and a value the PRM leaves
;;;; to the implementation.
;;;;
;;;; From QEMU [QEMUHEX] (op_helper.c, arch.c, cpu.c), where the PRM is
;;;; silent: a NaN result is the default NaN, all ones (#xFFFFFFFF,
;;;; #xFFFFFFFFFFFFFFFF); underflow detects tininess before rounding; the
;;;; conversion of a NaN to an integer gives all ones; a negative value
;;;; (not zero, not a NaN) converted to an unsigned integer raises invalid
;;;; and gives 0, the sign tested before rounding; the comparisons are
;;;; quiet (invalid only for a signaling NaN); sfclass and dfclass raise
;;;; nothing.
;;;;
;;;; The trap: the PRM 4.3.4 says a packet with a floating-point operation
;;;; traps after it commits when a sticky flag and its enable are both set.
;;;; QEMU traps when an operation sets a flag that was clear and is
;;;; enabled, before the packet commits: a QEMU idiosyncrasy, deviating
;;;; from the PRM. We follow the PRM: exception
;;;; +exc-fp+ (cause 0xBF, event 0xB, QEMU's numbers), ELR the next packet.
;;;;
;;;; Not described yet, refused (+refused-float+): sffma with :scale and :lib,
;;;; sfrecipa, sfinvsqrta, sffixupn/d/r, dfmpyfix, dfmpyhh.

(in-package :isa.hexagon)

;; the rounding of USR.FPRND as core's code (docs/float.md: 0 rne, 2 rtz, 3 up, 4 down)
(defhexfn (fp-rm (unsigned-byte 8)) ()
  (let ((r (ldb (byte 2 22) (reg c +c-usr+))))
    (cond ((= r 0) 0) ((= r 1) 2) ((= r 2) 4) (t 3))))

;; core's flags (invalid 1, divide by zero 2, overflow 4, underflow 8,
;; inexact 16) into USR's sticky bits 1-5; the packet has a floating-point operation
(defhexfn fp-raise ((fl (unsigned-byte 8)))
  (when (/= fl 0)
    (setf (hex-usrnew cpu)
          (logior (hex-usrnew cpu)
                  (if (logbitp 0 fl) 2 0) (if (logbitp 1 fl) 4 0) (if (logbitp 2 fl) 8 0)
                  (if (logbitp 3 fl) 16 0) (if (logbitp 4 fl) 32 0))
          (hex-usrw cpu) 1))
  (setf (hex-fpop cpu) 1)
  0)

(defmacro sf-dn (x) (let ((r (gensym "R"))) `(let ((,r ,x)) (if (fnan-p :f32 ,r) #xFFFFFFFF ,r))))
(defmacro df-dn (x) (let ((r (gensym "R"))) `(let ((,r ,x)) (if (fnan-p :f64 ,r) #xFFFFFFFFFFFFFFFF ,r))))

;;; ---- arithmetic --------------------------------------------------------------------------------------

(defmacro deffp2 (name fmt op)
  "NAME (a b): OP of FMT in USR's rounding, its flags raised, a NaN the default one"
  (let ((ty (if (eq fmt :f32) '(unsigned-byte 32) '(unsigned-byte 64))))
    `(defhexfn (,name ,ty) ((a ,ty) (b ,ty))
       (let ((rm (mcall fp-rm)))
         (mcall fp-raise (fflags ,op ,fmt rm a b :tiny :before))
         (,(if (eq fmt :f32) 'sf-dn 'df-dn) (,op ,fmt rm a b))))))

(deffp2 sf-add :f32 fadd)
(deffp2 sf-sub :f32 fsub)
(deffp2 sf-mul :f32 fmul)
(deffp2 df-add :f64 fadd)
(deffp2 df-sub :f64 fsub)

;; Rx + Rs * Rt with one rounding; sffms: Rx - Rs * Rt
(defhexfn sf-fma ((x (unsigned-byte 32)) (a (unsigned-byte 32)) (b (unsigned-byte 32)) (neg (unsigned-byte 8)))
  (let ((rm (mcall fp-rm)) (a (if (= neg 1) (fneg :f32 a) a)))
    (mcall fp-raise (fflags ffma :f32 rm a b x :tiny :before))
    (sf-dn (ffma :f32 rm a b x))))

;; maximumNumber and minimumNumber (IEEE 754-2019): a NaN gives the other, two give the default NaN
(defmacro deffpminmax (name fmt prim)
  (let ((ty (if (eq fmt :f32) '(unsigned-byte 32) '(unsigned-byte 64)))
        (dn (if (eq fmt :f32) #xFFFFFFFF #xFFFFFFFFFFFFFFFF)))
    `(defhexfn (,name ,ty) ((a ,ty) (b ,ty))
       (mcall fp-raise (if (or (fsnan-p ,fmt a) (fsnan-p ,fmt b)) +fflag-invalid+ 0))
       (cond ((and (fnan-p ,fmt a) (fnan-p ,fmt b)) ,dn)
             ((fnan-p ,fmt a) b)
             ((fnan-p ,fmt b) a)
             (t (,prim ,fmt a b))))))

(deffpminmax sf-max :f32 fmax)
(deffpminmax sf-min :f32 fmin)
(deffpminmax df-max :f64 fmax)
(deffpminmax df-min :f64 fmin)

;; the quiet comparisons: KIND 0 eq, 1 gt, 2 ge, 3 uo; #xFF or 0
(defmacro deffpcmp (name fmt)
  (let ((ty (if (eq fmt :f32) '(unsigned-byte 32) '(unsigned-byte 64))))
    `(defhexfn (,name (unsigned-byte 8)) ((a ,ty) (b ,ty) (kind (unsigned-byte 8)))
       (mcall fp-raise (fflags feq ,fmt a b))
       (if (= (cond ((= kind 0) (feq ,fmt a b)) ((= kind 1) (flt ,fmt b a))
                    ((= kind 2) (fle ,fmt b a)) (t (funord ,fmt a b)))
              1)
           #xFF 0))))

(deffpcmp sf-cmp :f32)
(deffpcmp df-cmp :f64)

;; class: U's bits 0 zero, 1 normal, 2 subnormal, 3 infinity, 4 NaN; #xFF if A is of one
(defmacro deffpclass (name fmt)
  (let ((ty (if (eq fmt :f32) '(unsigned-byte 32) '(unsigned-byte 64))))
    `(defhexfn (,name (unsigned-byte 8)) ((a ,ty) (u (unsigned-byte 8)))
       (mcall fp-raise 0)
       (let* ((z (fzero-p ,fmt a)) (s (fsubnormal-p ,fmt a)) (i (finf-p ,fmt a)) (n (fnan-p ,fmt a))
              (c (cond (z 0) (s 2) (i 3) (n 4) (t 1))))
         (if (logbitp c u) #xFF 0)))))

(deffpclass sf-class :f32)
(deffpclass df-class :f64)

;;; ---- conversions -------------------------------------------------------------------------------------

(defhexfn (sf-to-df (unsigned-byte 64)) ((a (unsigned-byte 32)))
  (let ((rm (mcall fp-rm)))
    (mcall fp-raise (fflags fcvt :f64 :f32 rm a :tiny :before))
    (df-dn (fcvt :f64 :f32 rm a))))
(defhexfn (df-to-sf (unsigned-byte 32)) ((a (unsigned-byte 64)))
  (let ((rm (mcall fp-rm)))
    (mcall fp-raise (fflags fcvt :f32 :f64 rm a :tiny :before))
    (sf-dn (fcvt :f32 :f64 rm a))))

;; the integer I (SIGNED 1: two's complement of WIDTH bits) as FMT
(defmacro deffpfromint (name fmt width signed)
  (let ((ty (if (eq fmt :f32) '(unsigned-byte 32) '(unsigned-byte 64))))
    `(defhexfn (,name ,ty) ((i (unsigned-byte ,width)))
       (let ((rm (mcall fp-rm)) (v ,(if signed `(sext ,width i) 'i)))
         (mcall fp-raise (fflags int-to-f ,fmt rm v :tiny :before))
         (int-to-f ,fmt rm v)))))

(deffpfromint w-to-sf :f32 32 t)
(deffpfromint uw-to-sf :f32 32 nil)
(deffpfromint d-to-sf :f32 64 t)
(deffpfromint ud-to-sf :f32 64 nil)
(deffpfromint w-to-df :f64 32 t)
(deffpfromint uw-to-df :f64 32 nil)
(deffpfromint d-to-df :f64 64 t)
(deffpfromint ud-to-df :f64 64 nil)

;; A (FMT) as an integer of WIDTH bits (SIGNED), in USR's rounding or toward
;; zero (CHOP 1): a NaN raises invalid and gives all ones; a negative value
;; to an unsigned one raises invalid and gives 0; out of range saturates
(defmacro deffptoint (name fmt width signed)
  (let* ((ty (if (eq fmt :f32) '(unsigned-byte 32) '(unsigned-byte 64)))
         (lo (if signed (- (ash 1 (1- width))) 0))
         (hi (if signed (1- (ash 1 (1- width))) (1- (ash 1 width)))))
    `(defhexfn (,name (unsigned-byte ,width)) ((a ,ty) (chop (unsigned-byte 8)))
       (let ((rm (if (= chop 1) 2 (mcall fp-rm))))
         (cond ((fnan-p ,fmt a) (mcall fp-raise +fflag-invalid+) ,(1- (ash 1 width)))
               ,@(unless signed
                   `(((and (= (fsign ,fmt a) 1) (not (fzero-p ,fmt a)))
                      (mcall fp-raise +fflag-invalid+) 0)))
               (t (mcall fp-raise (fflags fcvt-to-int ,fmt rm a ,lo ,hi))
                  (wrap ,width (fcvt-to-int ,fmt rm a ,lo ,hi))))))))

(deffptoint sf-to-w :f32 32 t)
(deffptoint sf-to-uw :f32 32 nil)
(deffptoint sf-to-d :f32 64 t)
(deffptoint sf-to-ud :f32 64 nil)
(deffptoint df-to-w :f64 32 t)
(deffptoint df-to-uw :f64 32 nil)
(deffptoint df-to-d :f64 64 t)
(deffptoint df-to-ud :f64 64 nil)

;;; ---- the trap --------------------------------------------------------------------------------------------

;; after the commit of a packet with a floating-point operation: a sticky flag with its enable traps
(defhexfn fp-trap ()
  (let ((usr (reg c +c-usr+)))
    (when (and (= (hex-fpop cpu) 1) (/= (logand (ldb (byte 5 1) usr) (ldb (byte 5 25) usr)) 0))
      (setf (hex-exc cpu) +exc-fp+)))
  0)

;;; ---- the instructions ------------------------------------------------------------------------------------

;; FP-CPRIM: the C macro NAME (args) calls the model function FN on the
;; arguments wrapped to WIDTHS (EXTRA constant arguments after them)
(defmacro deffpcprim (name fn type widths &rest extra)
  (let ((args (loop for i below (length widths) collect (intern (format nil "A~D" i)))))
    `(defcprim ,name ,args
       (values (list* 'mcall ',fn
                      (append (mapcar (lambda (a w) (list 'wrap w (cs-expr a))) (list ,@args) ',widths)
                              ',extra))
               ,type))))

(deffpcprim fHEX_SFADD sf-add :u32 (32 32))
(deffpcprim fHEX_SFSUB sf-sub :u32 (32 32))
(deffpcprim fHEX_SFMPY sf-mul :u32 (32 32))
(deffpcprim fHEX_SFFMA sf-fma :u32 (32 32 32) 0)
(deffpcprim fHEX_SFFMS sf-fma :u32 (32 32 32) 1)
(deffpcprim fHEX_SFMAX sf-max :u32 (32 32))
(deffpcprim fHEX_SFMIN sf-min :u32 (32 32))
(deffpcprim fHEX_SFCMPEQ sf-cmp :u8 (32 32) 0)
(deffpcprim fHEX_SFCMPGT sf-cmp :u8 (32 32) 1)
(deffpcprim fHEX_SFCMPGE sf-cmp :u8 (32 32) 2)
(deffpcprim fHEX_SFCMPUO sf-cmp :u8 (32 32) 3)
(deffpcprim fHEX_SFCLASS sf-class :u8 (32 8))
(deffpcprim fHEX_DFADD df-add :u64 (64 64))
(deffpcprim fHEX_DFSUB df-sub :u64 (64 64))
(deffpcprim fHEX_DFMAX df-max :u64 (64 64))
(deffpcprim fHEX_DFMIN df-min :u64 (64 64))
(deffpcprim fHEX_DFCMPEQ df-cmp :u8 (64 64) 0)
(deffpcprim fHEX_DFCMPGT df-cmp :u8 (64 64) 1)
(deffpcprim fHEX_DFCMPGE df-cmp :u8 (64 64) 2)
(deffpcprim fHEX_DFCMPUO df-cmp :u8 (64 64) 3)
(deffpcprim fHEX_DFCLASS df-class :u8 (64 8))
(deffpcprim fHEX_SF2DF sf-to-df :u64 (32))
(deffpcprim fHEX_DF2SF df-to-sf :u32 (64))
(deffpcprim fHEX_W2SF w-to-sf :u32 (32))
(deffpcprim fHEX_UW2SF uw-to-sf :u32 (32))
(deffpcprim fHEX_D2SF d-to-sf :u32 (64))
(deffpcprim fHEX_UD2SF ud-to-sf :u32 (64))
(deffpcprim fHEX_W2DF w-to-df :u64 (32))
(deffpcprim fHEX_UW2DF uw-to-df :u64 (32))
(deffpcprim fHEX_D2DF d-to-df :u64 (64))
(deffpcprim fHEX_UD2DF ud-to-df :u64 (64))
(deffpcprim fHEX_SF2W sf-to-w :u32 (32) 0)
(deffpcprim fHEX_SF2UW sf-to-uw :u32 (32) 0)
(deffpcprim fHEX_SF2D sf-to-d :u64 (32) 0)
(deffpcprim fHEX_SF2UD sf-to-ud :u64 (32) 0)
(deffpcprim fHEX_DF2W df-to-w :u32 (64) 0)
(deffpcprim fHEX_DF2UW df-to-uw :u32 (64) 0)
(deffpcprim fHEX_DF2D df-to-d :u64 (64) 0)
(deffpcprim fHEX_DF2UD df-to-ud :u64 (64) 0)
(deffpcprim fHEX_SF2W_CHOP sf-to-w :u32 (32) 1)
(deffpcprim fHEX_SF2UW_CHOP sf-to-uw :u32 (32) 1)
(deffpcprim fHEX_SF2D_CHOP sf-to-d :u64 (32) 1)
(deffpcprim fHEX_SF2UD_CHOP sf-to-ud :u64 (32) 1)
(deffpcprim fHEX_DF2W_CHOP df-to-w :u32 (64) 1)
(deffpcprim fHEX_DF2UW_CHOP df-to-uw :u32 (64) 1)
(deffpcprim fHEX_DF2D_CHOP df-to-d :u64 (64) 1)
(deffpcprim fHEX_DF2UD_CHOP df-to-ud :u64 (64) 1)

(defhexsem F2_sfadd (progn (:= RdV (fHEX_SFADD RsV RtV))))
(defhexsem F2_sfsub (progn (:= RdV (fHEX_SFSUB RsV RtV))))
(defhexsem F2_sfmpy (progn (:= RdV (fHEX_SFMPY RsV RtV))))
(defhexsem F2_sffma (progn (:= RxV (fHEX_SFFMA RxV RsV RtV))))
(defhexsem F2_sffms (progn (:= RxV (fHEX_SFFMS RxV RsV RtV))))
(defhexsem F2_sfmax (progn (:= RdV (fHEX_SFMAX RsV RtV))))
(defhexsem F2_sfmin (progn (:= RdV (fHEX_SFMIN RsV RtV))))
(defhexsem F2_sfcmpeq (progn (:= PdV (fHEX_SFCMPEQ RsV RtV))))
(defhexsem F2_sfcmpgt (progn (:= PdV (fHEX_SFCMPGT RsV RtV))))
(defhexsem F2_sfcmpge (progn (:= PdV (fHEX_SFCMPGE RsV RtV))))
(defhexsem F2_sfcmpuo (progn (:= PdV (fHEX_SFCMPUO RsV RtV))))
(defhexsem F2_sfclass (progn (:= PdV (fHEX_SFCLASS RsV uiV))))
(defhexsem F2_dfadd (progn (:= RddV (fHEX_DFADD RssV RttV))))
(defhexsem F2_dfsub (progn (:= RddV (fHEX_DFSUB RssV RttV))))
(defhexsem F2_dfmax (progn (:= RddV (fHEX_DFMAX RssV RttV))))
(defhexsem F2_dfmin (progn (:= RddV (fHEX_DFMIN RssV RttV))))
(defhexsem F2_dfcmpeq (progn (:= PdV (fHEX_DFCMPEQ RssV RttV))))
(defhexsem F2_dfcmpgt (progn (:= PdV (fHEX_DFCMPGT RssV RttV))))
(defhexsem F2_dfcmpge (progn (:= PdV (fHEX_DFCMPGE RssV RttV))))
(defhexsem F2_dfcmpuo (progn (:= PdV (fHEX_DFCMPUO RssV RttV))))
(defhexsem F2_dfclass (progn (:= PdV (fHEX_DFCLASS RssV uiV))))
(defhexsem F2_conv_sf2df (progn (:= RddV (fHEX_SF2DF RsV))))
(defhexsem F2_conv_df2sf (progn (:= RdV (fHEX_DF2SF RssV))))
(defhexsem F2_conv_w2sf (progn (:= RdV (fHEX_W2SF RsV))))
(defhexsem F2_conv_uw2sf (progn (:= RdV (fHEX_UW2SF RsV))))
(defhexsem F2_conv_d2sf (progn (:= RdV (fHEX_D2SF RssV))))
(defhexsem F2_conv_ud2sf (progn (:= RdV (fHEX_UD2SF RssV))))
(defhexsem F2_conv_w2df (progn (:= RddV (fHEX_W2DF RsV))))
(defhexsem F2_conv_uw2df (progn (:= RddV (fHEX_UW2DF RsV))))
(defhexsem F2_conv_d2df (progn (:= RddV (fHEX_D2DF RssV))))
(defhexsem F2_conv_ud2df (progn (:= RddV (fHEX_UD2DF RssV))))
(defhexsem F2_conv_sf2w (progn (:= RdV (fHEX_SF2W RsV))))
(defhexsem F2_conv_sf2uw (progn (:= RdV (fHEX_SF2UW RsV))))
(defhexsem F2_conv_sf2d (progn (:= RddV (fHEX_SF2D RsV))))
(defhexsem F2_conv_sf2ud (progn (:= RddV (fHEX_SF2UD RsV))))
(defhexsem F2_conv_df2w (progn (:= RdV (fHEX_DF2W RssV))))
(defhexsem F2_conv_df2uw (progn (:= RdV (fHEX_DF2UW RssV))))
(defhexsem F2_conv_df2d (progn (:= RddV (fHEX_DF2D RssV))))
(defhexsem F2_conv_df2ud (progn (:= RddV (fHEX_DF2UD RssV))))
(defhexsem F2_conv_sf2w_chop (progn (:= RdV (fHEX_SF2W_CHOP RsV))))
(defhexsem F2_conv_sf2uw_chop (progn (:= RdV (fHEX_SF2UW_CHOP RsV))))
(defhexsem F2_conv_sf2d_chop (progn (:= RddV (fHEX_SF2D_CHOP RsV))))
(defhexsem F2_conv_sf2ud_chop (progn (:= RddV (fHEX_SF2UD_CHOP RsV))))
(defhexsem F2_conv_df2w_chop (progn (:= RdV (fHEX_DF2W_CHOP RssV))))
(defhexsem F2_conv_df2uw_chop (progn (:= RdV (fHEX_DF2UW_CHOP RssV))))
(defhexsem F2_conv_df2d_chop (progn (:= RddV (fHEX_DF2D_CHOP RssV))))
(defhexsem F2_conv_df2ud_chop (progn (:= RddV (fHEX_DF2UD_CHOP RssV))))
