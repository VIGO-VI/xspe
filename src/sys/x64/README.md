<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/x64: an x86-64 guest run by the interpreter

The area a machine with an x86-64 CPU and an HLE system loads as its `XSPE_MACHINE_BASE`
(the Xbox Series X|S, `src/sys/xsx`). Package `SYS.X64`.

- `package.lisp`: the package.
- the machine's `params.lisp` (`XSPE_X64_PARAMS`): `+thunk-base+`, `+thunk-size+` (the HLE
  thunks' range, 16 bytes a thunk), `*x64-abi*` (the guest's calling convention, `:win64` or
  `:sysv-x86-64`, a build-time constant).
- `cpu.lisp`: one x86 state (`*cpu*`), `cpu-run` (at most N instructions; a call that lands
  on a thunk runs `thunk-call`, the machine's hook, then returns as RET), `guest-call` (a
  guest function with four integer arguments in the ABI's registers, the home space for
  `:win64`, run until it returns), `cpu-clear`, the trail of the last addresses, the stop
  report.

## The Orbis family: a plan, not done

`src/sys/orbis/cpu.lisp` (the PS4 and the PS5) has the same pieces in `SYS.ORBIS`: the state,
the run loop, the thunks, `guest-call` with the System V registers. To have one copy, the
plan is:

1. `src/sys/orbis/files.cmake` loads `src/sys/x64/package.lisp` and `cpu.lisp` first;
   `SYS.ORBIS` uses `SYS.X64` and exports again the symbols its users name (`*cpu*`,
   `cpu-run`, `guest-call`, `gpr`, ...); `+thunk-base+` and `+thunk-size+` move to the
   PS4's and the PS5's `XSPE_X64_PARAMS` with `*x64-abi*` `:sysv-x86-64`.
2. Orbis's `thunk-call` (the NID thunks, the unknown imports) becomes its definition of
   `SYS.X64`'s hook; its TLS set-up (`tls-setup`, `cpu-reset`) stays in `SYS.ORBIS`.
3. `guest-call` takes four arguments: Orbis's three-argument calls get a 0.
4. The save states of the PS4 and the PS5 name `:sys.x64` in `define-state :packages`.

This touches every Orbis HLE file that names the CPU, so it waits for the maintainer's choice.
