<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# The flattened devicetree (src/lib/fdt)

One devicetree in memory, read from and written to its two forms: the
blob a kernel is booted with ([DTSPEC] chapter 5, versions 16 and 17)
and the source people write ([DTSPEC] chapter 6, [DTC171-FORMAT]). A
machine that boots a kernel with a devicetree builds its tree here from
Lisp and hands the blob to the guest; the tools of
[tools/fdt](../../../tools/fdt/README.md) are lowered from the same code.
Package `LIB.FDT`, the list `XSPE_FDT` of `src/files.cmake`, loaded after
`XSPE_LIB` by what uses it (it is in no build by default).

What it writes is what dtc 1.7.1 writes, byte for byte: the layout of
the blob, the order of its strings and phandles, the source text of
`dtc -O dts`. Where the specification leaves a choice, dtc's is taken
and marked `[DTC171]` (dtc and its tools run as references, never read;
[docs/refs.md](../../../docs/refs.md)).

| File | What it holds |
|---|---|
| `tree.lisp` | the tree: nodes, properties, interned names, labels, reservations, as arrays; the arenas; lookups by path and label; phandles; a node's `#address-cells` and `#size-cells` |
| `out.lisp` | the output arena a blob or a text is made in |
| `dtb.lisp` | the blob read (every offset, size, alignment, name and token checked; a bad blob refused with its offset, never read past) and written |
| `dtsout.lisp` | the tree as source text; the guess of a value's type (strings, cells, bytes) |
| `dts.lisp` | the source read: labels, references, `/bits/`, expressions, `/include/`, deletions, merging, `/omit-if-no-ref/`, `/plugin/` overlays, `__symbols__`, `__fixups__`, `__local_fixups__` |
| `build.lisp` | a machine's tree made from Lisp |

Everything lives in arrays and two arenas taken once from the staging
area (`fdt-init`), so it runs in the static subset: no conses, no
strings at run time. There is one tree; `fdt-reset` empties it.

## A machine's tree

The builder's forms take a node, a property's name as a string literal
and its values; each returns the node or property, and an error (a
value that does not fit its cells, a table full) is said once on the
console and kept in `*fdt-err*` (`fdt-failed`). The tree of an arm64
board like QEMU's `virt`, with two CPUs, 128 MiB at 1 GiB, a GICv3, the
architected timer, a PL011 and a command line:

```lisp
(in-package :lib.fdt)   ; or a package that uses LIB.FDT

(defun virt-tree (ram ram-size cmdline cmdline-len)
  "the tree of a virt-like board -> NIL after an error"
  (declare (type u64 ram ram-size) (type u32 cmdline cmdline-len))
  (fdt-reset)
  (let ((root +fdt-root+))
    (declare (type u32 root))
    (fdt-prop-str root "compatible" "linux,dummy-virt")
    (fdt-prop-cells root "#address-cells" 2)
    (fdt-prop-cells root "#size-cells" 2)
    (fdt-prop-str root "model" "xspe virt")
    (let ((chosen (fdt-node root "chosen")))
      (declare (type u32 chosen))
      (fdt-prop-text chosen "bootargs" cmdline cmdline-len)   ; guest bytes, a NUL added
      (fdt-prop-str chosen "stdout-path" "/pl011@9000000"))
    (let ((mem (fdt-node-at root "memory" ram)))              ; memory@40000000
      (declare (type u32 mem))
      (fdt-prop-str mem "device_type" "memory")
      (fdt-reg mem ram ram-size))                             ; in the root's 2 + 2 cells
    (let ((cpus (fdt-node root "cpus")))
      (declare (type u32 cpus))
      (fdt-prop-cells cpus "#address-cells" 1)
      (fdt-prop-cells cpus "#size-cells" 0)
      (dotimes (i 2)
        (let ((cpu (fdt-node-at cpus "cpu" i)))
          (declare (type u32 cpu))
          (fdt-prop-str cpu "device_type" "cpu")
          (fdt-prop-str cpu "compatible" "arm,cortex-a57")
          (fdt-reg cpu i)                                     ; an address alone: #size-cells 0
          (when (> i 0) (fdt-prop-str cpu "enable-method" "psci")))))
    (let ((gic (fdt-node-at root "intc" #x8000000)))
      (declare (type u32 gic))
      (fdt-prop-str gic "compatible" "arm,gic-v3")
      (fdt-prop-cells gic "#interrupt-cells" 3)
      (fdt-prop-empty gic "interrupt-controller")
      (fdt-reg gic #x8000000 #x10000 #x80a0000 #xf60000)      ; distributor, redistributors
      (fdt-prop-phandle root "interrupt-parent" gic))         ; the GIC given phandle 1
    (let ((timer (fdt-node root "timer")))
      (declare (type u32 timer))
      (fdt-prop-str timer "compatible" "arm,armv8-timer")
      (fdt-interrupts timer 1 13 4 1 14 4 1 11 4 1 10 4)      ; 4 specifiers of the GIC's 3 cells
      (fdt-prop-empty timer "always-on"))
    (let ((uart (fdt-node-at root "pl011" #x9000000)))
      (declare (type u32 uart))
      (fdt-prop-strs uart "compatible" "arm,pl011" "arm,primecell")
      (fdt-reg uart #x9000000 #x1000)
      (fdt-interrupts uart 0 1 4))
    (fdt-memreserve #x48000000 #x10000))
  (not (fdt-failed)))
```

Then, once at the machine's start (the arenas: 64 KiB for names and
values, 64 KiB for the blob are plenty for a board):

```lisp
(fdt-init #x10000 #x10000)
(when (virt-tree #x40000000 #x8000000 cmd cmd-len)
  (let ((size (fdt-blob)))                ; the blob at *fdt-out*, version 17
    (guest-move dtb-ea *fdt-out* size)))  ; where the kernel is told to find it (x0 on arm64)
```

`fdt-dts-print` writes the same tree as source (at `*fdt-out*`,
`*fdt-out-len*` bytes), which is how to look at it. This tree is
`tests/lib/fdt/build.lisp`; `fdt_dtc_build` compiles its source with
dtc and gets the blob the builder made.

The forms:

| Form | Makes |
|---|---|
| `(fdt-node parent "name")`, `(fdt-node-at parent "name" addr)` | a child, or the one there; `-at` adds `@` and the address in hex |
| `(fdt-prop-empty n "name")` | a property with no value |
| `(fdt-prop-str n "name" "s")`, `(fdt-prop-strs n "name" "a" "b" ...)` | a string, a string list |
| `(fdt-prop-text n "name" ea len)` | the bytes of guest memory and a NUL |
| `(fdt-prop-cells n "name" v ...)`, `(fdt-prop-u32-set n "name" v)`, `(fdt-prop-u64-set n "name" v)` | 32-bit cells; one; a 64-bit value in two |
| `(fdt-prop-phandle n "name" target)` | `<&target>`: the target given a phandle when it has none |
| `(fdt-reg n addr size ...)` | `reg`, each address and size in the cells of N's parent ([DTSPEC] 2.3.5; a missing `#address-cells` is 2, `#size-cells` 1) |
| `(fdt-ranges n child parent size ...)` | `ranges` ([DTSPEC] 2.3.8): the child bus's address in N's cells, the parent's in its parent's; `(fdt-ranges n)` is the empty one |
| `(fdt-interrupts n v ...)` | `interrupts`, a whole number of specifiers of N's interrupt domain's `#interrupt-cells` ([DTSPEC] 2.4; the domain found through `interrupt-parent` or the tree) |
| `(fdt-memreserve addr size)` | a reservation ([DTSPEC] 5.3) |
| `(fdt-blob)` | the blob, version 17, at `*fdt-out*` -> its size, 0 after an error |

A value too wide for its cells, or a number of interrupt cells that is
not a whole number of specifiers, is refused, not cut.

## Reading and writing

- `(fdt-dtb-parse ea size)` reads a blob into a fresh tree -> T, or NIL
  after saying `fdt: malformed blob at offset 0x...: why`. It takes
  version 16 and 17 blobs (and later ones compatible with 17), checks
  the header's offsets and sizes against SIZE, the blocks' alignment,
  that every name ends inside its block, that the root's name is empty
  and no other is, no `/` in a name, no property or child named twice,
  no property after a child, the nesting and that FDT_END ends it;
  FDT_NOP is passed over.
- `(fdt-dtb-build)` writes the tree as dtc does, at `*fdt-out*`; the
  specials `*fdt-version*` (16 or 17), `*fdt-pad*`, `*fdt-min-size*`,
  `*fdt-align*`, `*fdt-rsv-extra*` and `*fdt-boot-cpu*` are dtc's `-V`,
  `-p`, `-S`, `-a`, `-R` and `-b`.
- `(fdt-dts-push-file path len)` or `(fdt-dts-push-text ea len name nlen)`,
  then `(fdt-dts-parse)`, read a source into the tree, references
  resolved, phandles given as dtc gives them (`*fdt-phandle-style*`:
  dtc's `-H`), with `*fdt-symbols*` (`-@`) and `*fdt-fixups*` (`-L`);
  an error is said as `file:line:column: error: why`. `#include` is
  cpp's: a source with it goes through cpp first, as Linux's build
  does.
- `(fdt-dts-print)` writes the tree as `dtc -O dts` does.

## Limits

32768 nodes, 262144 properties, 16384 distinct names, 8192 labels, 256
reservations, 65536 references in a source, 32 nested source files, 1024
levels of nodes: each refused with a message when it is reached.

## Tests

`ctest -R fdt` ([docs/tests.md](../../../docs/tests.md)): the builder and
the blob reader evaluated and lowered, the tools' goldens, and, where
dtc 1.7.1 and QEMU are installed, their blobs, sources and dumps held to
dtc's, fdtdump's, fdtget's and fdtput's, QEMU's virt trees, and Linux's
boards (`-DXSPE_FDT_LINUX=`).
