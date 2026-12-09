# src/sys/cy175

The CDC Cyber 175: twenty PPs (src/isa/cdc12 pp170) and the 175's central processor (src/isa/cdc60 cyber175), 262144 words of central memory.
The machine is src/sys/cyber's (its README: what is described, how far it
runs); `model.lisp` here is this model's counts and channels.

    cmake -S . -B build-cy175 -G Ninja -DXSPE_MACHINE=cy175
    ninja -C build-cy175 kit
