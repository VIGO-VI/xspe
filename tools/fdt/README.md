<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# The devicetree tools

Four programs lowered by ctil from the shared devicetree code of
[src/lib/fdt](../../src/lib/fdt/README.md), each with a main of its own
here and the unix resolute; nothing in C but the resolute. They do what
dtc 1.7.1's `dtc`, `fdtdump`, `fdtget` and `fdtput` do ([DTC171],
[docs/refs.md](../../docs/refs.md)), and the tests hold them to those
programs' answers where they are installed (`ctest -R fdt`,
[tests/lib/fdt](../../tests/lib/fdt/tests.cmake)).

Not built by default: `-DXSPE_BUILD_FDT=ON` (unix only) builds them, in
`build/tools/fdt`, and registers their tests. The library of
`src/lib/fdt` is there for the machines either way.

```
cmake -S . -B build -DXSPE_BUILD_FDT=ON
cmake --build build --target xdtc xfdtdump xfdtget xfdtput
```

| Program | Source | What it does |
|---|---|---|
| `xdtc` | `dtc.lisp` | source to blob, blob to source, blob to blob |
| `xfdtdump` | `dump.lisp` | a blob's header, reservations and tokens; `-d` with each one's offset |
| `xfdtget` | `get.lisp` | values, a node's properties (`-p`) or subnodes (`-l`) |
| `xfdtput` | `put.lisp` | a value set, nodes made (`-c`, `-p`) or removed (`-r`), properties deleted (`-d`) |

`cli.lisp` holds what they share: the command line (options before or
after the file, as getopt takes them), numbers, files in and out.

## xdtc

```
xdtc [-I dts|dtb] [-O dts|dtb] [-o FILE] [-V 16|17] [-p N | -S N] [-a N]
     [-R N] [-b CPU] [-H legacy|epapr|both] [-i DIR] [-@] [-L] [-q] FILE
```

The input's form is its magic when `-I` is not given, the output's the
opposite or `-o`'s extension (`.dts`, `.dtb`, `.dtbo`); `-o` absent or
`-` is stdout. The input is a file (not stdin). The options are dtc's: `-V` the blob's version, `-p` bytes
of padding after it, `-S` its least size, `-a` its size's alignment, `-R`
empty reservations added, `-b` the boot CPU, `-H` which phandle
properties a source's references make, `-i` a folder `/include/` looks
in, `-@` `__symbols__`, `-L` `__fixups__` and `__local_fixups__` for a
tree that is not a `/plugin/`. A source with `#include` goes through cpp
first, as Linux's build does:

```
cpp -P -nostdinc -I include -undef -D__DTS__ -x assembler-with-cpp board.dts > board.pp.dts
xdtc -o board.dtb board.pp.dts
```

Status 0, 1 when the input is refused (said on stderr with its place: the
blob's offset, the source's file, line and column), 2 for the command
line.

## xfdtdump, xfdtget, xfdtput

```
xfdtdump [-d] FILE
xfdtget [-t TYPE] [-d DEFAULT] FILE NODE PROP...
xfdtget -p|-l FILE NODE...
xfdtput [-t TYPE] [-p] FILE NODE PROP VALUE...
xfdtput -c [-p] FILE NODE...    xfdtput -r FILE NODE...    xfdtput -d FILE NODE PROP...
```

`TYPE` is fdtget's: `s`, `i`, `u`, `x` or `r`, after `hh` or `b` (bytes),
`h` (16 bits) or `l` (32). A node is a path, each name matching with or
without its unit address, or an alias of `/aliases`. xfdtput writes the
blob back in dtc's layout, keeping its version, reservations and boot CPU;
libfdt places new strings elsewhere, so its blob's bytes differ from
fdtput's while the tree is the same.

Where they differ from the references, on purpose:

- A number is read as fdtput reads it, with sscanf: `i` and `u` decimal
  (`0x10` is 0, `020` is 20), `x` hex, whatever follows the digits
  ignored. But xfdtput refuses an argument with no digit at all; fdtput
  1.7.1 stores what its last parse left (`/ z abc` gives a cell of
  garbage, `0Xa g1` two cells of 10).
- xfdtput `-t h` writes each value as 16 big-endian bits; fdtput 1.7.1
  writes other bytes on this host (`1 65535` gives `<0x100ff00>`).
- An argument such as `-1` is a value for xfdtput; fdtput's getopt takes
  it as an option and stops.
