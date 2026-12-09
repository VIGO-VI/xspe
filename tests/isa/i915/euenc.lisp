;;;; euenc.lisp - the Pre_Xe encoder (src/isa/i915/euenc.lisp) against the words of Mesa's own EU tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each case writes one instruction and compares its 16 bytes with a line of "skl" of Mesa 26.3.1's
;;;; src/intel/compiler/gen/tests/basic.txt or send.txt ([MESAINTEL]), whose text is in the comment: an
;;;; encoding Mesa's assembler and disassembler agree on, not ours.

(in-package :isa.i915)

(defun euenc-check (what k b0 b1)
  "instruction K against B0 (bytes 0-7, little-endian, as a u64) and B1 (bytes 8-15)"
  (declare (type string what) (type u32 k) (type u64 b0 b1))
  (host-write-string what)
  (if (and (= (eu-code-lo k) b0) (= (eu-code-hi k) b1))
      (host-write-string ": ok")
      (progn (host-write-string ": got ") (host-write-hex (eu-code-lo k) 16) (host-write-string " ")
             (host-write-hex (eu-code-hi k) 16) (host-write-string ", Mesa ") (host-write-hex b0 16)
             (host-write-string " ") (host-write-hex b1 16)))
  (host-newline))

(define-entry main "main" ()
  (let ((none (eu-ctl 0 0 0 0 0 0 0)) (we (eu-ctl 0 0 1 0 0 0 0)))
    ;; add (8) r5 r6 0x0000002a                40 00 60 00 08 02 a0 20 c0 00 20 06 2a 00 00 00
    (eu-alu 0 (eu-op "add") 3 none (eu-opnd +eu-grf+ 5 0 (eu-type "ud") 0 0 1)
            (eu-opnd +eu-grf+ 6 0 (eu-type "ud") 1 0 0) (eu-imm (eu-type "ud" t) #x2a))
    (euenc-check "add (8) r5 r6 0x2a" 0 #x20A0020800600040 #x0000002A062000C0)
    ;; (W) and (1) r7 r5<0> 0x000000f0         05 00 00 00 0c 02 e0 20 a0 00 00 06 f0 00 00 00
    (eu-alu 1 (eu-op "and") 0 we (eu-opnd +eu-grf+ 7 0 (eu-type "ud") 0 0 1)
            (eu-opnd +eu-grf+ 5 0 (eu-type "ud") 0 0 0) (eu-imm (eu-type "ud" t) #xf0))
    (euenc-check "(W) and (1) r7 r5<0> 0xf0" 1 #x20E0020C00000005 #x000000F0060000A0)
    ;; cmp (8) (lt)f0.0 null r6<0>:d 2:d       10 00 60 05 00 0a 00 20 c0 00 00 0e 02 00 00 00
    (eu-alu 2 (eu-op "cmp") 3 (eu-ctl 0 0 0 5 0 0 0) (eu-opnd +eu-arf+ 0 0 (eu-type "ud") 0 0 1)
            (eu-opnd +eu-grf+ 6 0 (eu-type "d") 0 0 0) (eu-imm (eu-type "d" t) 2))
    (euenc-check "cmp (8) (lt)f0.0 null r6<0>:d 2:d" 2 #x20000A0005600010 #x000000020E0000C0)
    ;; add (8) r4:f r5.6<0>:f r7.2<0>:f        40 00 60 00 e8 3a 80 20 b8 00 00 3a e8 00 00 00
    (eu-alu 3 (eu-op "add") 3 none (eu-opnd +eu-grf+ 4 0 (eu-type "f") 0 0 1)
            (eu-opnd +eu-grf+ 5 24 (eu-type "f") 0 0 0) (eu-opnd +eu-grf+ 7 8 (eu-type "f") 0 0 0))
    (euenc-check "add (8) r4:f r5.6<0>:f r7.2<0>:f" 3 #x20803AE800600040 #x000000E83A0000B8)
    ;; (W) add (16) r6:uw r1.4<1;4,0>:uw 0x11001010:v   40 00 80 00 4c 12 c0 20 28 00 28 36 10 10 00 11
    (eu-alu 4 (eu-op "add") 4 we (eu-opnd +eu-grf+ 6 0 (eu-type "uw") 0 0 1)
            (eu-opnd +eu-grf+ 1 8 (eu-type "uw") (eu-stride 1) (eu-width 4) (eu-stride 0))
            (eu-imm (eu-type "v" t) #x11001010))
    (euenc-check "(W) add (16) r6:uw r1.4<1;4,0>:uw 0x11001010:v" 4 #x20C0124C00800040 #x1100101036280028)
    ;; add (16) r4:f r1<0>:f -r1.4<0>:f        40 00 80 00 e8 3a 80 20 20 00 00 3a 30 40 00 00
    (eu-alu 5 (eu-op "add") 4 none (eu-opnd +eu-grf+ 4 0 (eu-type "f") 0 0 1)
            (eu-opnd +eu-grf+ 1 0 (eu-type "f") 0 0 0) (eu-neg (eu-opnd +eu-grf+ 1 16 (eu-type "f") 0 0 0)))
    (euenc-check "add (16) r4:f r1<0>:f -r1.4<0>:f" 5 #x20803AE800800040 #x000040303A000020)
    ;; send.hdc1 (16) null r5 0x00000000 0x04008502   31 00 80 0c 00 02 00 00 a0 00 00 06 02 85 00 04
    (eu-send 6 4 none +eu-sfid-dc1+ (eu-opnd +eu-arf+ 0 0 (eu-type "ud") 0 0 0)
             (eu-opnd +eu-grf+ 5 0 (eu-type "ud") 0 0 0) #x04008502)
    (euenc-check "send.hdc1 (16) null r5 0x04008502" 6 #x000002000C800031 #x04008502060000A0)
    ;; (f1.0) send.hdc1 (8) r125 r3 0x0210B501   31 00 61 0c 0a 02 a0 0f 60 00 00 06 01 b5 10 02
    (eu-send 7 3 (eu-ctl 1 0 0 0 2 0 0) +eu-sfid-dc1+ (eu-opnd +eu-grf+ 125 0 (eu-type "ud") 0 0 0)
             (eu-opnd +eu-grf+ 3 0 (eu-type "ud") 0 0 0) #x0210B501)
    (euenc-check "(f1.0) send.hdc1 (8) r125 r3 0x0210B501" 7 #x0FA0020A0C610031 #x0210B50106000060)
    ;; send.ts (16) null r127 0x00000000 0x02000010 {EOT}   31 00 80 07 04 02 00 00 e0 0f 00 06 10 00 00 82
    (eu-send 8 4 (eu-ctl 0 0 1 0 0 0 1) +eu-sfid-ts+ (eu-opnd +eu-arf+ 0 0 (eu-type "ud") 0 0 0)
             (eu-opnd +eu-grf+ 127 0 (eu-type "ud") 0 0 0) #x02000010)
    (euenc-check "send.ts (16) null r127 0x02000010 {EOT}" 8 #x0000020407800031 #x8200001006000FE0)
    ;; (f0.0) if (8) jip:0x20 uip:0x50          22 00 61 00 00 0e 00 00 50 00 00 00 20 00 00 00
    (eu-branch 9 (eu-op "if") 3 (eu-ctl 1 0 0 0 0 0 0) #x20 #x50)
    (euenc-check "(f0.0) if (8) jip:0x20 uip:0x50" 9 #x00000E0000610022 #x0000002000000050)
    ;; else (16) jip:0x20 uip:0x20               24 00 80 00 00 0e 00 00 20 00 00 00 20 00 00 00
    (eu-branch 10 (eu-op "else") 4 none #x20 #x20)
    (euenc-check "else (16) jip:0x20 uip:0x20" 10 #x00000E0000800024 #x0000002000000020)
    ;; endif (8) 0x30                            25 00 60 00 00 0e 00 00 00 00 00 08 30 00 00 00
    (eu-branch 11 (eu-op "endif") 3 none #x30 0)
    (euenc-check "endif (8) 0x30" 11 #x00000E0000600025 #x0000003008000000)
    ;; (~f0.0) while (8) 0xffffffe0              27 00 71 00 00 0e 00 00 00 00 00 08 e0 ff ff ff
    (eu-branch 12 (eu-op "while") 3 (eu-ctl 1 1 0 0 0 0 0) -32 0)
    (euenc-check "(~f0.0) while (8) 0xffffffe0" 12 #x00000E0000710027 #xFFFFFFE008000000)
    ;; (f0.0) break (16) jip:0x10 uip:0x10       28 00 81 00 00 0e 00 00 10 00 00 00 10 00 00 00
    (eu-branch 13 (eu-op "break") 4 (eu-ctl 1 0 0 0 0 0 0) #x10 #x10)
    (euenc-check "(f0.0) break (16) jip:0x10 uip:0x10" 13 #x00000E0000810028 #x0000001000000010)
    ;; mad (16) r14<0>:f r12<0;0>:f r4<0;0>:f r4<0>:f {Align16}   5b 01 80 00 00 00 1e 0e c8 c1 00 39 08 20 07 01
    (eu-alu3 20 (eu-op "mad") 4 none (eu-opnd +eu-grf+ 14 0 (eu-type "f") 0 0 1)
             (eu-opnd +eu-grf+ 12 0 (eu-type "f") 4 0 0) (eu-opnd +eu-grf+ 4 0 (eu-type "f") 4 0 0)
             (eu-opnd +eu-grf+ 4 0 (eu-type "f") 4 0 0))
    (euenc-check "mad (16) r14:f r12:f r4:f r4:f" 20 #x0E1E00000080015B #x010720083900C1C8)
    ;; mad (8) r26<0>:f r22<0;0>:f r2.4<0;0>.r:f r5<0>:f {Align16}   5b 01 60 00 00 00 1e 1a c8 61 21 00 05 20 47 01
    (eu-alu3 21 (eu-op "mad") 3 none (eu-opnd +eu-grf+ 26 0 (eu-type "f") 0 0 1)
             (eu-opnd +eu-grf+ 22 0 (eu-type "f") 4 0 0) (eu-opnd +eu-grf+ 2 16 (eu-type "f") 0 0 0)
             (eu-opnd +eu-grf+ 5 0 (eu-type "f") 4 0 0))
    (euenc-check "mad (8) r26:f r22:f r2.4<0;0>.r:f r5:f" 21 #x1A1E00000060015B #x01472005002161C8)
    ;; or (1) cr0 cr0<0> 0x00000080 {Switch}   06 80 00 00 00 00 00 30 00 10 00 06 80 00 00 00
    (eu-cr0-or 22 #x80 0)
    (euenc-check "or (1) cr0 cr0<0> 0x80 {Switch}" 22 #x3000000000008006 #x0000008006001000)))

(main)
