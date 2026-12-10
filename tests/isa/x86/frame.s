# SPDX-License-Identifier: GPL-3.0-or-later
# tests/isa/x86/framet.lisp's module: leaf, escaping, calling and EH functions with their CFI (frame.lisp)
	.intel_syntax noprefix
	.text
	.globl	leaf_push
	.p2align 4
leaf_push:			# rdi * (rsi + rdi) through two callee-saved registers
	.cfi_startproc
	push	rbx
	.cfi_def_cfa_offset 16
	.cfi_offset rbx, -16
	push	r12
	.cfi_def_cfa_offset 24
	.cfi_offset r12, -24
	mov	rbx, rdi
	lea	r12, [rsi + rdi]
	mov	rax, rbx
	imul	rax, r12
	pop	r12
	.cfi_def_cfa_offset 16
	pop	rbx
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc

	.globl	leaf_spill
	.p2align 4
leaf_spill:			# rdi + rsi through two spilled slots
	.cfi_startproc
	sub	rsp, 24
	.cfi_def_cfa_offset 32
	mov	[rsp + 8], rdi
	mov	[rsp + 16], rsi
	mov	rax, [rsp + 8]
	add	rax, [rsp + 16]
	add	rsp, 24
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc

	.globl	leaf_fp
	.p2align 4
leaf_fp:			# rdi + 1 through a slot of a frame-pointer frame
	.cfi_startproc
	push	rbp
	.cfi_def_cfa_offset 16
	.cfi_offset rbp, -16
	mov	rbp, rsp
	.cfi_def_cfa_register rbp
	mov	[rbp - 8], rdi
	mov	rax, [rbp - 8]
	add	rax, 1
	pop	rbp
	.cfi_def_cfa rsp, 8
	ret
	.cfi_endproc

	.globl	leaf_red
	.p2align 4
leaf_red:			# rdi - rsi through the red zone
	.cfi_startproc
	mov	[rsp - 8], rdi
	mov	[rsp - 16], rsi
	mov	rax, [rsp - 8]
	sub	rax, [rsp - 16]
	ret
	.cfi_endproc

	.globl	leaf_escape
	.p2align 4
leaf_escape:			# a local's address stored through rdx: the frame is seen
	.cfi_startproc
	sub	rsp, 24
	.cfi_def_cfa_offset 32
	mov	[rsp + 8], rdi
	lea	rax, [rsp + 8]
	mov	[rdx], rax
	mov	rax, [rsp + 8]
	add	rsp, 24
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc

	.globl	nonleaf
	.p2align 4
nonleaf:			# calls leaf_push
	.cfi_startproc
	push	rbx
	.cfi_def_cfa_offset 16
	.cfi_offset rbx, -16
	mov	rbx, rdi
	call	leaf_push
	add	rax, rbx
	pop	rbx
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc

	.globl	with_eh
	.p2align 4
with_eh:			# a call that may unwind to a landing pad (a cleanup)
	.cfi_startproc
	.cfi_personality 3, pers
	.cfi_lsda 0x1b, .Llsda
	push	rbx
	.cfi_def_cfa_offset 16
	.cfi_offset rbx, -16
.Ltry:
	call	leaf_push
.Ltry_end:
	pop	rbx
	.cfi_def_cfa_offset 8
	ret
.Lpad:
	.cfi_def_cfa_offset 16
	mov	rbx, rax
	mov	eax, -1
	test	rbx, rbx
	jz	.Lpad2
	add	eax, 2
.Lpad2:
	pop	rbx
	.cfi_def_cfa_offset 8
	ret
	.cfi_endproc

	.globl	pers
pers:
	ud2

	.section .gcc_except_table,"a",@progbits
	.p2align 2
.Llsda:
	.byte	0xff			# @LPStart: omitted, the function's start
	.byte	0xff			# @TType: none
	.byte	0x01			# call sites: ULEB128
	.uleb128 .Lcs_end - .Lcs
.Lcs:
	.uleb128 .Ltry - with_eh
	.uleb128 .Ltry_end - .Ltry
	.uleb128 .Lpad - with_eh
	.byte	0			# a cleanup
.Lcs_end:
