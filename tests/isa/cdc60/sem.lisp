;;;; sem.lisp - CDC 60-bit semantics per model: the manual's own examples, one's complement corners, branches, memory, exits, the exchange jump.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Values octal. The examples are [C170HR]'s (4-16 to 4-19: the shifts,
;;;; normalize, unpack and pack examples); the rest worked by hand from the
;;;; descriptions.

(in-package :isa.cdc60)

(defun sem-all (m)
  ;; 4-16: AXi jk, jk = 30
  (with-case (m ((ax 1 #o30))) ((set-xr cpu 1 #o20047655000234000004))
    (want m "ax 30" (x cpu 1) #o00000000200476550002))
  (with-case (m ((ax 1 #o77))) ((set-xr cpu 1 (logxor 5 +m60+))) (want m "ax 77: all sign" (x cpu 1) +m60+))
  (with-case (m ((lx 1 #o77))) ((set-xr cpu 1 1)) (want m "lx 77: as 3" (x cpu 1) #o10))
  (with-case (m ((lx 1 1))) ((set-xr cpu 1 (ash 1 59))) (want m "lx 1: circular" (x cpu 1) 1))
  ;; 4-17: LXi Bj Xk
  (with-case (m ((lxb 1 2 3))) ((set-br cpu 2 #o12) (set-xr cpu 3 #o23236600000000000111))
    (want m "lxb: left 12" (x cpu 1) #o75400000000000222464))
  (with-case (m ((lxb 1 2 3))) ((set-br cpu 2 #o777771) (set-xr cpu 3 #o13276000000033332422))
    (want m "lxb: right 6" (x cpu 1) #o00132760000000333324))
  (with-case (m ((lxb 1 2 3))) ((set-br cpu 2 #o777677) (set-xr cpu 3 +m60+))
    (want m "lxb: right past 63, +0" (x cpu 1) 0))
  (with-case (m ((axb 1 2 3))) ((set-br cpu 2 6) (set-xr cpu 3 #o13276000000033332422))
    (want m "axb: right 6" (x cpu 1) #o00132760000000333324))
  (with-case (m ((axb 1 2 3))) ((set-br cpu 2 #o777765) (set-xr cpu 3 #o23236600000000000111))
    (want m "axb: negative, left 12" (x cpu 1) #o75400000000000222464))
  ;; 4-18: normalize
  (with-case (m ((nx 1 2 3))) ((set-xr cpu 3 #o20340047650000002262))
    (want m "nx" (x cpu 1) #o20264765000000226200) (want m "nx: Bj" (b cpu 2) 6))
  (with-case (m ((nx 1 2 3))) ((set-xr cpu 3 #o57437730127777775515))
    (want m "nx: negative" (x cpu 1) #o57513012777777551577) (want m "nx: Bj" (b cpu 2) 6))
  ;; 4-19 prints the positive ZX result as ...0022 6420; its negative
  ;; example (...7755 1537, NX's 1577 less the round bit 40) puts the round
  ;; bit at bit 5 after the 6 shifts, so the positive one is ...0022 6240
  ;; (the manual's 6420 taken as a misprint; [DTCYBER] gives 6240)
  (with-case (m ((zx 1 2 3))) ((set-xr cpu 3 #o20340047650000002262))
    (want m "zx" (x cpu 1) #o20264765000000226240))
  (with-case (m ((zx 1 2 3))) ((set-xr cpu 3 #o57437730127777775515))
    (want m "zx: negative" (x cpu 1) #o57513012777777551537))
  (with-case (m ((nx 1 2 3))) ((set-xr cpu 3 #o20340000000000000000))
    (want m "nx: zero coefficient, +0" (x cpu 1) 0) (want m "nx: Bj 48" (b cpu 2) #o60))
  ;; 4-19: unpack and pack, the four sign combinations
  (with-case (m ((ux 1 2 3))) ((set-xr cpu 3 #o20344500333320000077))
    (want m "ux" (x cpu 1) #o00004500333320000077) (want m "ux: Bj" (b cpu 2) #o34))
  (with-case (m ((ux 1 2 3))) ((set-xr cpu 3 #o17434500333320000077)) (want m "ux: Bj" (b cpu 2) #o777743))
  (with-case (m ((ux 1 2 3))) ((set-xr cpu 3 #o57433277444457777700))
    (want m "ux: negative" (x cpu 1) #o77773277444457777700) (want m "ux: Bj" (b cpu 2) #o34))
  (with-case (m ((ux 1 2 3))) ((set-xr cpu 3 #o60343277444457777700)) (want m "ux: Bj" (b cpu 2) #o777743))
  (with-case (m ((px 1 2 3))) ((set-br cpu 2 #o34) (set-xr cpu 3 #o00004500333320000077))
    (want m "px" (x cpu 1) #o20344500333320000077))
  (with-case (m ((px 1 2 3))) ((set-br cpu 2 #o777743) (set-xr cpu 3 #o00004500333320000077))
    (want m "px: exponent -34" (x cpu 1) #o17434500333320000077))
  (with-case (m ((px 1 2 3))) ((set-br cpu 2 #o34) (set-xr cpu 3 #o77773277444457777700))
    (want m "px: negative" (x cpu 1) #o57433277444457777700))
  (with-case (m ((px 1 2 3))) ((set-br cpu 2 #o777743) (set-xr cpu 3 #o77773277444457777700))
    (want m "px: negative, exponent -34" (x cpu 1) #o60343277444457777700))
  ;; boolean
  (with-case (m ((bxandn 1 2 3))) ((set-xr cpu 2 #o7777) (set-xr cpu 3 #o0707)) (want m "bx-: Xj and not Xk" (x cpu 1) #o7070))
  (with-case (m ((bxnot 1 3))) ((set-xr cpu 3 0)) (want m "bx-: not 0" (x cpu 1) +m60+))
  (with-case (m ((mx 1 6))) () (want m "mx 6" (x cpu 1) #o77000000000000000000))
  (with-case (m ((mx 1 #o77))) () (want m "mx 77: all" (x cpu 1) +m60+))
  (with-case (m ((cx 1 3))) ((set-xr cpu 3 #o1234567)) (want m "cx" (x cpu 1) 12))
  ;; the long adder
  (with-case (m ((ix 1 2 3))) ((set-xr cpu 2 1) (set-xr cpu 3 (logxor 1 +m60+))) (want m "ix: 1 + -1 = +0" (x cpu 1) 0))
  (with-case (m ((ix 1 2 3))) ((set-xr cpu 2 +m60+) (set-xr cpu 3 +m60+)) (want m "ix: -0 + -0 = -0" (x cpu 1) +m60+))
  (with-case (m ((ixs 1 2 3))) ((set-xr cpu 2 3) (set-xr cpu 3 5)) (want m "ixs: 3 - 5 = -2" (x cpu 1) (logxor 2 +m60+)))
  ;; increment: one's complement 18 bits, SX sign-extended, SA's loads and stores
  (with-case (m ((sx-bk 1 0 #o777776))) () (want m "sx: B0 + -1, extended" (x cpu 1) (logxor 1 +m60+)))
  (with-case (m ((sb-bk 1 0 #o777777))) () (want m "sb: 0 + -0 = +0" (b cpu 1) 0))
  (with-case (m ((sb-bmb 1 0 0))) () (want m "sb: B0 - B0 = +0" (b cpu 1) 0))
  (with-case (m ((sb-bk 0 0 5))) () (want m "sb0: B0 stays 0" (b cpu 0) 0))
  (with-case (m ((sa-bk 1 0 #o200))) ((cdc60-set-cm #o200 #o12345))
    (want m "sa1: A1" (a cpu 1) #o200) (want m "sa1: X1 loaded" (x cpu 1) #o12345))
  (with-case (m ((sa-bk 6 0 #o201))) ((set-xr cpu 6 #o54321))
    (want m "sa6: X6 stored" (cdc60-cm #o201) #o54321))
  (with-case (m ((sa-bk 2 0 #o20000))) ((set-xr cpu 2 7))
    (want m "sa2 past FL: zeros" (x cpu 2) 0) (want m "  the address condition" (cdc60-exitc cpu) 1)
    (want m "  no exit (mode off)" (cdc60-stop cpu) +stop-run+))
  ;; branches
  (with-case (m ((jzr 1 #o200))) ((set-xr cpu 1 +m60+)) (want m "zr: -0 is zero" (pw cpu) #o200))
  (with-case (m ((jng 1 #o200))) ((set-xr cpu 1 +m60+)) (want m "ng: -0 negative" (pw cpu) #o200))
  (with-case (m ((jir 1 #o200))) ((set-xr cpu 1 (ash #o4000 48))) (want m "ir: 4000 out" (cdc60-pc cpu) #o402))
  (with-case (m ((jid 1 #o200))) ((set-xr cpu 1 (ash #o6000 48))) (want m "id: 6000 indefinite" (pw cpu) #o200))
  (with-case (m ((jlt 1 2 #o200))) ((set-br cpu 1 #o777776) (set-br cpu 2 1)) (want m "lt: -1 < 1" (pw cpu) #o200))
  (with-case (m ((jlt 1 2 #o200))) ((set-br cpu 1 3) (set-br cpu 2 5)) (want m "lt: 3 < 5" (pw cpu) #o200))
  (with-case (m ((jge 1 2 #o200))) ((set-br cpu 1 0) (set-br cpu 2 #o777777)) (want m "ge: +0 >= -0" (pw cpu) #o200))
  (with-case (m ((jlt 1 2 #o200))) ((set-br cpu 1 #o777777) (set-br cpu 2 0)) (want m "lt: -0 < +0" (pw cpu) #o200))
  (with-case (m ((jeq 1 2 #o200))) ((set-br cpu 1 #o777777) (set-br cpu 2 0)) (want m "eq: -0 is not +0" (cdc60-pc cpu) #o402))
  (with-case (m ((jp 1 #o100))) ((set-br cpu 1 #o100)) (want m "jp B1 + K" (pw cpu) #o200))
  ;; parcels: a 15-bit instruction advances one parcel, a 30-bit two; passes pad
  (with-case (m ((bx 1 2) (sx-bk 3 0 7) (bx 4 3)) :steps 3) ((set-xr cpu 2 9))
    (want m "parcels: the next word, parcel 0" (cdc60-pc cpu) #o404) (want m "  X1" (x cpu 1) 9) (want m "  X4" (x cpu 4) 7))
  ;; RJ: the return word at K, then K + 1
  (with-case (m ((rj #o200))) ()
    (want m "rj: the word at K" (cdc60-cm #o200) #o04000001010000000000) (want m "rj: P" (pw cpu) #o201))
  ;; the program stop
  (with-case (m ((ps))) ()
    (want m "ps" (cdc60-stop cpu) (if (eq m :cdc6600) +stop-ps+ +stop-error+)))
  ;; an error exit on an infinite operand when the exit mode selects it
  (with-case (m ((fx 1 2 3))) ((setf (cdc60-em cpu) #o20000) (set-xr cpu 2 (ash #o3777 48)) (set-xr cpu 3 0))
    (want m "fx: infinite operand, exit" (cdc60-stop cpu) +stop-error+)
    (want m "  the word at RA" (cdc60-cm 0) #o00020001010000000000)
    (want m "  P cleared" (cdc60-pc cpu) 0) (want m "  X1 written" (x cpu 1) (ash #o3777 48))))

(defun sem-xj (m)
  ;; the exchange jump from monitor mode to the package at B1 + K: the old state there
  (with-case (m ((xj 1 #o200))) ((setf (cdc60-mf cpu) 1) (set-br cpu 1 0) (set-xr cpu 5 #o555)
                                 (cdc60-set-cm #o200 (ash #o3000 36)) (cdc60-set-cm #o202 (ash #o4000 36))
                                 (cdc60-set-cm #o215 #o777))
    (want m "xj: P from the package" (pw cpu) #o3000) (want m "  FL" (cdc60-fl cpu) #o4000)
    (want m "  X5" (x cpu 5) #o777) (want m "  out of monitor mode" (cdc60-mf cpu) 0)
    (want m "  the old P + 1 saved" (cdc60-cm #o200) (ash #o101 36)) (want m "  the old X5 saved" (cdc60-cm #o215) #o555)
    (want m "  the old FL saved" (cdc60-cm #o202) (ash #o10000 36))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun cmu-word (op len k1 c1 k2 c2)
    "a direct CMU instruction word ([C170HR] 4-26): OP (465-467), the length LEN, the first
     field K1 C1 and the second K2 C2 (word and character)"
    (logior (ash op 51) (ash (ldb (byte 3 4) len) 48) (ash k1 30) (ash (ldb (byte 4 0) len) 26)
            (ash c1 22) (ash c2 18) k2)))

(defun sem-cmu ()
  (let ((m :cyber173))
    ;; DM: 12 characters from word 200 character 2 to word 210 character 5
    (with-case (m ((:word #.(cmu-word #o465 12 #o200 2 #o210 5))))
        ((cdc60-set-cm #o200 #o01020304050607101112) (cdc60-set-cm #o201 #o13141516171307060504))
      (want m "dmv: the first word" (cdc60-cm #o210) #o00000000000304050607)
      (want m "dmv: the second" (cdc60-cm #o211) #o10111213141516000000)
      (want m "dmv: X0" (x cpu 0) 0) (want m "dmv: the next word" (pw cpu) #o101))
    (with-case (m ((:word #.(cmu-word #o467 4 #o200 0 #o201 0))))
        ((cdc60-set-cm #o200 #o01020304000000000000) (cdc60-set-cm #o201 #o01020504000000000000))
      (want m "cu: the third lower, -(2 left + 1)" (x cpu 0) (logxor 2 +m60+)))))

(dolist (m (cdc60-models)) (sem-all m))
(dolist (m '(:cdc6600 :cyber173 :cyber175 :cyber865)) (sem-xj m))
(sem-cmu)
(summary)
