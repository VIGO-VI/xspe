<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/win32: the Windows DLLs as virtual shared libraries

The DLLs a Windows x64 program imports (kernel32.dll, ntdll.dll, user32.dll, msvcrt.dll, ...), each a
**virtual shared library**: no file on disk. A machine's DLL manager presents each one as if it were at its
canonical place (`C:\Windows\System32\<name>`, a driver in `System32\drivers`), and binds an import of it, or
what `GetProcAddress` gives, to a thunk of the function's hook, as the Switch's NVN procedures are
(src/sys/horizon/nn). An area, not a machine: a machine names it in `XSPE_MACHINE_HLE_AREAS`.

## Files

| File | What it holds |
| --- | --- |
| `package.lisp` | the `SYS.WIN32` package |
| `win32.lisp` | the forms: `defwin32-dll`, a function by its convention (`defwin32-stdcall`, `-cdecl`, `-thiscall`, `-fastcall`, `-stub`), data (`-extern`, `-variable`, `-equate`), `defwin32-apiset`; the tables they fill |
| `dll/<name>.lisp` | one file a DLL, and only one: its `defwin32-dll`, the forms written by hand, then its stubs |
| `types.lisp` | the Windows types the prototypes name, what each one is (tools/winspec; `defwin32-type`) |
| `dll/files.cmake` | the DLLs' files in order (tools/winspec) |

## The stubs and tools/winspec

`tools/winspec/winspec.py` reads a Wine tree's `dlls/<dir>/<dir>.spec` ([WINESRC]: names, ordinals,
calling conventions, argument kinds and forwards, facts only; Wine's code is not taken) and writes one file a
DLL: 649 DLLs and their x86-64 exports (the 16-bit modules and the entries only a 32-bit or ARM build
exports left out). Each function a stub: it says its name at its first call and returns 0.

Its prototype is read from Wine's C source where it can be: the function that implements the export
(the spec's handler, else the export's name) is looked for in the DLL's own `.c` files, then in the DLL
a forward names, then among the declarations of Wine's `include/` headers. Its result type, its
arguments' names and types become the hook grammar's (`:ret`, `:args`), through a small C hoister: the
typedefs of the headers (aliases, enums, structs and unions, `DECLARE_HANDLE`, function pointers)
resolved down to known leaves (`DWORD` `:u32`, `BOOL` `:i32`, `HANDLE`/`LPVOID` `:addr`, `ULONG_PTR`
`:u64`, an enum `:i32`, a pointer `:addr`; a struct by value `:u64` when it fits an eightbyte, as
`POINT`, else by its address, as the Windows x64 convention passes it). The Windows types are kept for
later analysis (`:win-ret`, `:win-args`: `win-dword`, `win-lpcwstr`, ...), and `types.lisp`
(generated) says what each one is. About half the functions are read so (30494 of 64231); where no
prototype is found, or its argument count is not the spec's, the prototype is Wine's argument kinds
(`long` `:i64`, being pointer-sized; `ptr` `str` `wstr` `:addr`; `int128` `:addr`; `float` `:f32`;
`double` `:f64`; `word` `:u16`) with `:ret :u64`: the spec gives no result type.

The files are **patched**, never overwritten (`XSPE_REGEN=ON`, `XSPE_WINE_DIR=<a Wine checkout>`, the
target `win32_spec_gen`; the test `win32_spec_regen` fails when a run would change a file):

- the header (the comment, the package, `defwin32-dll`) and the stub section (after the line `;;; STUBS`)
  are made again;
- everything between them is kept as it is;
- a function a kept form names gets no stub;
- a form in the stub section that is no longer a stub (it has a body, or spans lines) is moved to the end
  of the kept part.

Filling a function: move its form above `;;; STUBS`, give it the documented prototype (`:ret` and `:args`
from Microsoft's documentation) and a body. A function compilers expand in place (`memcpy`, `memset`,
`strlen`) may say `:install :inline`, as the Orbis libc does; every other one is a `:thunk` (the default).

## Resources

A DLL's resources (its `.rsrc`: string tables, version information, dialogs, menus, icons) may be
described in Lisp in its file, by forms written there (none yet). Wine's `.rc` files are not translated.

## What is missing

1. The DLL manager: the modules made from `*WIN32-DLLS*` at their canonical paths, `LoadLibrary`,
   `GetModuleHandle`, `GetProcAddress`, the thunks and the dispatch of the bodies. The Xbox Series' PE32+
   loader (src/sys/xsx/pe.lisp) and its DLL HLE (src/sys/xsx/hle) are the same mechanism for the console's
   DLLs: one of them, shared.
2. The bodies.
3. The prototypes Wine's C source does not give (macro-made functions, COM, C++ entries): from the
   documentation, as each function is filled.
