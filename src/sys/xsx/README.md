<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/xsx: Microsoft Xbox Series X|S

A Gen9 (GDK) title is a native x86-64 PE32+ executable that imports the console's DLLs
(`xgameruntime.dll`, `xmem.dll`, `d3d12_xs.dll`, ...). xspe runs its code on the x86-64
interpreter and answers the DLLs' functions with HLE. Build: `-DXSPE_MACHINE=xsx` (mode `hle`).
Run: `build-xsx/kit.xsx.x86.hle --no-gpu IMAGE.exe`.

## What is there

| File | What |
|---|---|
| `machine.cmake` | the guest `x86`; the base `src/sys/x64` (the shared x86-64 CPU area) with `params.lisp`; the HLE area `hle` |
| `params.lisp` | the shared area's parameters: the Windows x64 ABI (`:win64`, [MSX64ABI]), the thunks at `10000h` |
| `package.lisp` | `SYS.XSX` |
| `layout.lisp` | the memory map in the core's flat 4 GiB (images, stacks, TEBs, the XMem heap and ranges) |
| `pe.lisp` | the PE32+ loader ([PECOFF]): map, rebase, imports by name and ordinal, delay-load imports, API-set names, the DLLs a title ships, TLS, `.pdata` kept |
| `boot.lisp` | the main thread (TEB, GS, TLS slots), TLS callbacks, DllMain, the entry; the thunks (exit, HLE, unknown) |
| `main.lisp` | the machine as a program: the run interface's hooks |
| `gen/exports.lisp` | every console DLL export with its prototype, imported one time from Blackwall 776d652 by `tools/xgdkgen` ([BLACKWALL]) |
| `hle/hle.lisp` | `defxhle`, `defxhle-todo`, `defxdll`, the dispatch (`define-xsx-dispatch`) |
| `hle/xmem.lisp` | XMemAlloc/Free, the default allocator, the allocation hooks |
| `hle/xgr.lisp` | XGameRuntimeInitialize(WithOptions), Uninitialize, IsFeatureAvailable |

## Writing an HLE function

```lisp
(defxhle "xgameruntime.dll" "XGameRuntimeIsFeatureAvailable"
  (if (= is-available 0) +e-pointer+ (progn (mem-write 8 is-available 1) 0)))
```

The prototype comes from the table when the form gives no `:ret`; the arguments are bound by
the names the table gives (`is-available`). A list of DLLs defines one body for each
(`("xgameruntime.dll" "xmem.dll") "XMemAlloc"`). Every export of the table with no body is a
stub: its first call says `hle: TODO dll!name`, and it returns 0 (S_OK).

## Coverage

646 exports in 23 DLLs (563 with a prototype). Bodies: xgameruntime.dll 10 (XGameRuntime 4,
XMem 6), xmem.dll 4 (XMemAlloc, XMemFree, XMemAllocDefault, XMemFreeDefault); the rest are stubs.

## Approximate, and not done yet

- Images are placed below 4 GiB (the guest's flat memory): an image with no relocations whose
  base is not in the image range is refused, by name.
- The XMem attributes' alignment and memory type are not read (16-byte blocks); the default
  heap reuses a freed block first fit but does not split or merge blocks.
- Not yet: XMemVirtualAlloc/Free/Query, the physical pages (allocate, map, map scatter, free),
  the working set statistics; XTaskQueue and XAsync; XSystem, XPackage, XUser; threads; the
  unwinder over `.pdata`; the GPU (D3D12 as the `dx12*` pairs, `src/isa/dx12/README.md`).
- The TEB's offsets (StackBase 8h, StackLimit 10h, Self 30h, ThreadLocalStoragePointer 58h)
  are from memory *(unverified)*.

## Tests

`tests/sys/xsx`: `mkxsx.c` writes PE32+ images of our own (no console's, game's or
Microsoft's file); `xsx_load` and `xsx_xmem` run them, and their exit code says that every
check passed.
