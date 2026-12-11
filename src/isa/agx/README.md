# src/isa/agx: Apple's GPUs (AGX)

The GPU of the Apple M1 and later, as the Asahi Linux driver shows it: the shader ISA, the command structures
of the firmware's queues, and the DRM uAPI of the kernel's driver. One package, `ISA.AGX`. A guest (a program's
DRM calls answered by a model of the device) and a raw host (a build's GPU, `XSPE_GPU=agx`).

**UNVERIFIED**: no part was run on Apple hardware. Each fact is from the source ([MESAAGX], [APPLEGPU] in
`docs/refs.md`). The loop below checks the guest against Mesa's own driver and compiler, not against the GPU.

## Files

| File | What it is |
| --- | --- |
| `package.lisp` | the package |
| `model/<name>.lisp` | a GPU (`XSPE_AGX_MODEL`, `g13g` by default): what `DRM_IOCTL_ASAHI_GET_PARAMS` gives |
| `gen/isa.lisp` | the ISA's encodings, from Mesa's `src/asahi/isa/AGX2.xml` (`tools/agxgen`) |
| `gen/cmds.lisp` | the command structures, from Mesa's `src/asahi/genxml/cmdbuf.xml` (`tools/agxgen`) |
| `defagx.lisp` | the forms of `gen/isa.lisp`, the decoder (`agx-decode-index`) and the encoder (`agx-word`) |
| `defcmd.lisp` | the forms of `gen/cmds.lisp`, a field's reader (`agx-cmd-field`) and the packer (`agx-cmd-pack`) |
| `kmd.lisp` | the uAPI's structs, request numbers and constants, over core's `defkmd-struct` |

## The generated tables

`tools/agxgen` reads the two XML files of the fork and writes `gen/`. Mesa's rules of `isa.py` apply: an
instruction is 2 to 12 bytes; its length bit (15 by default) picks the long form; a negative bit of an operand
counts from the end of the longest form. The decoder masks the word to the form's length and tries the most
specific instruction first. An element or attribute that agxgen does not know stops it, with its name.

To regenerate: configure with `-DXSPE_REGEN=ON -DXSPE_AGX_MESA_SRC=<checkout>`, then build `agx-regen`. The
test `agx_regen` compares a fresh run with the committed files.

## The loop through Mesa

Mesa is a test dependency only. Its source is not in git and the build does not fetch it. Give a checkout of
the fork at `XSPE_AGX_MESA_COMMIT` (`XSPE_AGX_MESA_SRC`) and its meson build (`XSPE_AGX_MESA_BUILD`). Without
them, the tests that need them skip with a message. The build that the tests were made with:

```
meson setup <build> <src> -Dbuildtype=debugoptimized -Dvulkan-drivers=asahi -Dgallium-drivers= \
  -Dtools=drm-shim,asahi -Dplatforms= -Dglx=disabled -Degl=disabled -Dopengl=false -Dgles1=disabled \
  -Dgles2=disabled -Dgbm=disabled -Dllvm=enabled -Dmesa-clc=enabled -Dvalgrind=disabled \
  -Dlibunwind=disabled -Dzstd=enabled -Dvideo-codecs= -Dbuild-tests=false
```

## Tests

`tests/isa/agx`: `agx_tables` (the decoder on the words that Mesa's compiler wrote for `vkfill.comp`, the
encoder back to the same words, the command structures), `agx_kmd_layout` (every size, offset, request number
and constant of `kmd.lisp` against the fork's `asahi_drm.h`, with the C compiler).
