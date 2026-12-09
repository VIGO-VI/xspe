; long64.asm - a boot sector for tests/sys/q35 (long64.cmake): IA-32e mode, a 64-bit IDT, the HPET's timer 0.
; SPDX-License-Identifier: GPL-3.0-or-later
;
; From real-address mode to 64-bit mode (PAE, EFER.LME, CR0.PG; [SDM3] 10.8.5), 2 MiB pages: the first,
; and the I/O APIC's and HPET's at FEC00000h. The 8259 pair at vectors 20h and 28h, IRQ0 alone unmasked
; (SeaBIOS leaves the local APIC's LINT0 in ExtINT). The HPET's timer 0 periodic in 32-bit mode with
; legacy replacement, as Linux 6.1 programs it ([HPET]); an interrupt gate at 20h counts 5 ticks with
; LOOP. Debugcon (port 402h): "L" in 64-bit mode, "t" a tick, "K" and a newline at the end.
bits 16
org 0x7c00
  cli
  xor ax, ax
  mov ds, ax
  mov es, ax
  mov ss, ax
  mov sp, 0x7c00
  mov di, 0x1000                ; PML4 1000h, PDPT 2000h, PDs 3000h (0-1 GiB) and 4000h (3-4 GiB)
  mov cx, 0x2000
  rep stosw
  mov dword [0x1000], 0x2003
  mov dword [0x2000], 0x3003
  mov dword [0x2018], 0x4003
  mov dword [0x3000], 0x83
  mov dword [0x4000 + 0x1f6*8], 0xfec00093
  mov al, 0x11                  ; the 8259 pair: ICW1-4, then the masks
  out 0x20, al
  out 0xa0, al
  mov al, 0x20
  out 0x21, al
  mov al, 0x28
  out 0xa1, al
  mov al, 4
  out 0x21, al
  mov al, 2
  out 0xa1, al
  mov al, 1
  out 0x21, al
  out 0xa1, al
  mov al, 0xfe
  out 0x21, al
  mov al, 0xff
  out 0xa1, al
  lgdt [gdtr]
  mov eax, 0x1000
  mov cr3, eax
  mov eax, cr4
  or eax, 0x20
  mov cr4, eax
  mov ecx, 0xc0000080
  rdmsr
  or eax, 0x100
  wrmsr
  mov eax, cr0
  or eax, 0x80000001
  mov cr0, eax
  jmp 0x08:long64
bits 64
long64:
  mov ax, 0x10
  mov ds, ax
  mov es, ax
  mov ss, ax
  mov rsp, 0x7000
  mov dx, 0x402
  mov al, 'L'
  out dx, al
  mov rdi, 0x5000               ; the IDT: vector 20h an interrupt gate to TICK
  xor eax, eax
  mov rcx, 512
  rep stosq
  mov rax, tick
  mov word [0x5000 + 0x20*16], ax
  mov word [0x5000 + 0x20*16 + 2], 0x08
  mov word [0x5000 + 0x20*16 + 4], 0x8e00
  shr rax, 16
  mov word [0x5000 + 0x20*16 + 6], ax
  lidt [idtr]
  mov rbx, 0xfed00000           ; the HPET: halted, timer 0 ENABLE PERIODIC SETVAL 32BIT, 10 ms, legacy, on
  mov dword [rbx + 0x10], 0
  mov dword [rbx + 0x100], 0x14c
  mov dword [rbx + 0x108], 1000000
  mov dword [rbx + 0x108], 1000000
  mov dword [rbx + 0x10], 3
  mov ecx, 5
  sti
.wait:
  hlt
  loop .wait
  cli
  mov al, 'K'
  out dx, al
  mov al, 10
  out dx, al
.end:
  hlt
  jmp .end
tick:
  push rax
  mov al, 't'
  out dx, al
  mov al, 0x20
  out 0x20, al
  pop rax
  iretq
align 8
gdt: dq 0, 0x00209a0000000000, 0x0000920000000000
gdtr: dw 23
  dd gdt
idtr: dw 4095
  dq 0x5000
times 510-($-$$) db 0
dw 0xaa55
