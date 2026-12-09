# src/sys/cdc6600

The CDC 6600: ten PPs (src/isa/cdc12 pp6000) and the 6600's central processor (src/isa/cdc60 cdc6600), 131072 words of central memory.
The machine is src/sys/cyber's (its README: what is described, how far it
runs); `model.lisp` here is this model's counts and channels.

    cmake -S . -B build-cdc6600 -G Ninja -DXSPE_MACHINE=cdc6600
    ninja -C build-cdc6600 kit
