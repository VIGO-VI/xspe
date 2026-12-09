# src/isa/mali: Arm Mali GPUs (Bifrost v7, Valhall v9 to v14)

Package `ISA.MALI`. Arm's Mali GPUs, described below their API: the descriptors (textures, samplers,
buffers, render targets), the job headers of the job-manager frontend, the command stream instructions
of the CSF frontend (v10 on), and the Valhall shader ISA's encodings. The goal is the same as for
src/isa/adreno and src/isa/i915: a GPU host that writes the GPU's own words and hands them to the kernel's
driver (kbase, the driver Arm ships with Android and most ARM boards) with no Mesa in between.

## The models

`XSPE_MALI_MODEL` selects one (default `g615`). The ids and sizes are from Mesa's `pan_model.c`
([MESAPAN]); the kbase product ids, which mask the architecture minor and the revision, from [MALISX2].

| Model | GPU | :arch | :frontend | kbase product | Shader ISA |
|---|---|---|---|---|---|
| `g615` | Mali-G615 | 11 | :csf | B003 | Valhall (described) |
| `g57` | Mali-G57 | 9 | :jm | 9001 | Valhall (described) |
| `g52` | Mali-G52 | 7 | :jm | 7002 | Bifrost (not described) |

## Generating the tables

Nothing here is typed from a manual. `tools/maligen` (C99, built only with `-DXSPE_REGEN=ON`, target
`mali-regen`) reads two descriptions from Mesa's 26.3.1 tarball and writes `gen/`:

- `gen/genxml.lisp`: panfrost's genxml (`common.xml`, `v4.xml` to `v14.xml`), each enum, struct and
  aggregate once, with the architectures it has that form on (`:archs`). maligen refuses an element or an
  attribute it does not know, a struct whose fields leave the size, a type it cannot name.
- `gen/valhall.lisp`: Arm's own XML of the Valhall ISA (`kraid/isa-v9-v14.xml`, MIT): 627 instruction
  variants (107 of them aliases) and 219 enumerations, each with the architectures it is on (`:since`,
  `:until`). maligen checks that each instruction's fields and reserved bits cover the 64 bits exactly,
  that each exact value names a value of its enumeration on each architecture, and counts the
  instructions two of which share their fixed bits: none, on every architecture.

`defxml.lisp` reads the genxml as `gen_pack.py` packs it: `mali-pack` and `mali-unpack` (compile time,
named fields, enum names, the modifiers shr/minus/align/log2, padded, int, ulod/slod as their raw 8.8
fixed-point number since ctil has no ratios), and `mali-word` / `mali-field` for run-time words.
`defva.lisp` reads the Valhall tables; `valhall.lisp` makes the run-time decoder (core `decode-tree`:
`va-decode` returns the instruction's index or -1), `va-say-op`, and the `va-encode` macro.

## Command streams and job chains: cs.lisp

On a CSF model (v10 on) a queue's ring holds 64-bit instructions, genxml's "CS ..." structs. The opcode is
bits 56..63; an opcode's struct is the one whose Opcode field defaults to it, and when several share an
opcode (v11's LOGIC_OP32: AND32, XOR32, MOVE_REG32 ...) an enum field's default tells them apart.
`mali-cs` writes a word (constants packed at compile time), `mali-cs-decode` names it at run time,
`mali-cs-read` reads its fields at compile time. On v11 all 51 structs decode back.

On a job-manager model the GPU follows a chain of job headers ("Job Header": Type, Index, two
dependencies, Next). `mali-jm-header` packs one; `mali-jm-chain` follows Next through a memory image.

## The kernel's driver: kmd.lisp and the mali resolute

`kmd.lisp` describes kbase, Arm's Mali kernel driver (`/dev/mali0`, the driver of Android phones and most
ARM boards), as [MALISX2] drives it: its ioctl structs (`defkmd-struct`, core's layer), its numbers
(Linux's: kbase runs on Linux only), and the steps `kb-open`, `kb-handshake`, `kb-setup`, `kb-alloc`,
`kb-queue`, `kb-put-word`, `kb-publish`, `kb-submit-jm`, `kb-wait`, `kb-close`. Each number and struct
size is checked against the reference's own asserts (20 numbers, 26 sizes).

The argument block is core's (`host-dev-arg-*`, the unix resolute). `tools/ctil/resolute/mali` adds what
kbase takes beyond it: `host-mali-open` (non-blocking, and a char device or refused), `host-mali-ioctl`
(its value kept), maps with a protection, 64-bit map access, a barrier (`dsb sy` on arm64) and the read of
an event record with a timeout. It is POSIX: on this FreeBSD host the open answers ENOENT, and the lowered
test `lower_mali_kmd` shows that refusal.

### Why its loading differs from Adreno's (msm DRM, KGSL)

On an Adreno, the kernel's driver is a node that gives buffers by handle and takes work by ioctl: msm's
GEM_NEW and SUBMIT, KGSL's GPUMEM_ALLOC and the command submission ioctl. Each step is one ioctl with
its struct; an mmap is only a way to see a buffer. kbase differs in these ways, so its steps are not
Adreno's:

- **A handshake before all else.** The first ioctl must be VERSION_CHECK and the second SET_FLAGS, which
  makes the context; the kernel refuses anything else before them (EPERM or EINVAL). There are two
  families with different numbers: the CSF one (ioctl 52, UK 1.x) and the job-manager one (ioctl 0,
  UK 11.x). The steps try CSF and then JM, and the minor version chooses struct forms (GROUP_CREATE's
  40 or 112 bytes, MEM_JIT_INIT with or without phys_pages, the atom's size).
- **mmap makes things, not only shows them.** A SAME_VA allocation answers a cookie; the mmap at the
  cookie makes the mapping, and the GPU address is the CPU address mmap gives. Fixed offsets are pages
  with a role: the JM tracking page (handle 3, PROT_NONE), the CSF user register page (handle 47,
  read-only), a queue's three user I/O pages (the offset CS_QUEUE_BIND answers).
- **The JIT zone must exist first.** MEM_JIT_INIT makes the CUSTOM_VA zone that the tiler heap needs.
- **Work is not an ioctl on CSF.** User space writes the ring, then INSERT in the input page, and rings
  the doorbell page itself; CS_QUEUE_KICK is only for a queue the firmware does not run yet. Barriers
  order these writes. On JM, JOB_SUBMIT takes atoms that point at job chains in GPU memory.
- **Completion is read().** Events come from read() on the fd (64-byte CSF notifications, 24-byte JM
  events), not from a fence ioctl.

### The second path: panthor and panfrost (drm.lisp), as PanVK loads

PanVK (Mesa's Vulkan driver for Mali) does not open kbase. It uses the upstream DRM drivers on a render
node: panthor for CSF GPUs, panfrost for job-manager ones. `drm.lisp` takes the same path, with the
structs and numbers of Mesa's `panthor_drm.h` and `panfrost_drm.h` in `kmd.lisp`:

- **Driver by name.** The steps scan `/dev/dri/renderD128` to `renderD191` and ask each node's driver
  for its name (DRM_IOCTL_VERSION), as i915/xe does. The model's frontend decides which name is taken.
- **GPU id from a query.** panthor gives DEV_QUERY GPU_INFO, with the arch major in bits 28..31 of
  gpu_id. panfrost gives GET_PARAM GPU_PROD_ID, which is kbase's product id.
- **Memory is GEM.** A buffer is a handle. On panthor, user space picks the GPU address and binds the
  buffer into its own VM (VM_CREATE, VM_BIND). On panfrost, the kernel answers the address
  (CREATE_BO). The CPU map is at an offset an ioctl gives, not at a cookie.
- **Work is an ioctl on both.** On panthor, GROUP_SUBMIT names a CS stream in GPU memory; the kernel
  writes the call to it on the group's ring and rings the doorbell. User space has no ring and no
  doorbell. On panfrost, SUBMIT names a job chain and every buffer it uses.
- **Completion is a DRM syncobj** (SYNCOBJ_WAIT), not read().

Neither driver exists on FreeBSD. `lower_mali_kmd` therefore also shows this path's refusal: the host's
render nodes belong to another driver. `mali_kmd_layout` (REGEN) checks every struct, number and constant
against Mesa's headers with the compiler.

## Not described, and why

- Bifrost's shader ISA (v6, v7: the G52). Its words are clauses of tuples with shared constants, not one
  64-bit word per instruction; Mesa's `bifrost/ISA.xml` describes it differently from Arm's Valhall
  XML. `va-arch` refuses a Bifrost model, naming this.
- Midgard (v4, v5). The genxml has its descriptors; its shader ISA is not taken.
- A genxml default written as a name of Mesa's C (`MALI_LOCAL_STORAGE_NO_WORKGROUP_MEM`): `mali-pack`
  refuses it unless the field is given.

## Errata

| # | What | Where |
|---|---|---|
| M-1 | Mesa's assembler case `08 69 80 00 18 00 00 32` (`ATOM1_RETURN.i32`) has sr_count 0; Arm's XML fixes ATOM1_RETURN's sr_count to `count1`, so no v9 instruction has the word. | tests/golden/mali_mesa_g57.out |
| M-2 | Mesa's older ISA.xml and Arm's XML name four instructions apart: SHADDX/SHADD, FMA_RSCALE_LEFT/FMA_RSCALE, BRANCHZ/BRANCH, BRANCHZI/JUMP (same encodings). | tests/isa/mali/mesa.lisp `*renamed*` |
| M-3 | assembler-cases.txt is v9's: on v11, 46 of its words (conversions such as S8_TO_F32, FROUND.v2f16, IADD_IMM.v4i8, v9 and v10 only in Arm's XML) decode to nothing. Expected. | tests/golden/mali_mesa_g615.out |

## Tests (`tests/isa/mali`)

Only `ctest -R mali`.

- `mali_tables_{g615,g57,g52}`: form counts per architecture, CS instructions (CSF) or a job header
  (JM) and a sampler packed and read back.
- `mali_valhall_{g615,g57}`: every instruction encoded 16 times with random fields and decoded back;
  20000 random words against a plain search; `FADD.f32 r0, r1, r2` and `MOV.i32 r1, r2` encoded with the
  macro as Mesa's words.
- `mali_cs_{g615,g57,g52}`: every CS struct (16 random words each) decoded and read back, a short
  stream; on the job-manager models a three-job chain followed.
- `mali_kmd_{g615,g57}`: kbase's numbers and sizes against [MALISX2]'s asserts; both paths' steps on the
  reference kernels: none, the model's frontend (kbase: a queue and a published word, or an atom and
  its event; DRM: a buffer, a submit and its syncobj), the other frontend (refused).
- `lower_mali_kmd`: both paths lowered with the mali resolute on this host: the refusal of `/dev/mali0`,
  and no render node of panthor or panfrost.
- `mali_kmd_layout` (REGEN): panthor's, panfrost's and drm.h's structs, numbers and constants against
  Mesa's headers, compiled and run.
- `mali_refuse_bifrost`: the G52 refused.
- REGEN only: `mali_regen` (gen/ against a fresh maligen run) and `mali_mesa_{g57,g615}` (Mesa's
  assembler cases: 245 of 246 agree on v9).
