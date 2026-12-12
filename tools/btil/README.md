# btil: the bootstrap of ctil

<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

`src/` is ctil's C99: the reader, the evaluator, the lowering of the static subset to C99, the workers, the
pool, the run cache and the profiler ([docs/ctil.md](../../docs/ctil.md)). It moved here from
`tools/ctil/src` without a change.

ctil becomes a program in Lisp, in the static subset, part by part, as its engines are now. btil is the
compiler that builds the first ctil in Lisp, and it stays the bootstrap after that:

- `tools/ctil/CMakeLists.txt` builds btil with ctil's Lisp files (`tools/ctil/lisp/`), its engines and its
  resolutes. The CMake target `ctil` is btil's binary until ctil in Lisp passes the tests.
- A part of ctil moves to Lisp when the C that btil lowers from it gives the same output as btil's C on
  every test. The first part is the emitter of the xcc tree, with its printer.
- The second stage (ctil in Lisp, lowered by itself) must give the same C as the first: a fixed point.
