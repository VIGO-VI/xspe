# src/sys/cyber — the CDC 6000 and Cyber 170 mainframe

The machine the 6600 (`src/sys/cdc6600`) and the Cyber 175 (`src/sys/cy175`)
share. A machine gives its model file (`XSPE_CYBER_MODEL`): its PP and CP
models, the count of PPs, the central memory's size, the channels of its
equipment.

<!-- modes -->
Modes: `hle` (the shared area: each machine on it, `cdc6600` and `cy175`, sets its own).

<!-- options -->
| Option | Default | |
|---|---|---|
| `--hda FILE` .. `--hdz FILE` | none | a disk unit on the disk channel: `--hda` the first (not described yet: opened and kept) |
| `--cm WORDS` | the model's | the central memory's size in 60-bit words, at most the model's maximum |
| `--ds-level N` | 0 | the deadstart level in the panel's word 10 (0 to 3) |
| `--cmr-deck N` | 1 | the CMR deck number in the panel's word 10 (0 to 63; 1 is CMRD01) |
| `--text-every N` | 0 (never) | every N frames, print the characters the console drew as text |
| `--type TEXT` | none | type TEXT on the console's keyboard, a key every 5 frames (a `;` is the carriage return) |
| `--type-at N` | 0 | the frame `--type` starts at |

## What is described

| Part | File | Status |
|---|---|---|
| Central memory | `chan.lisp` | the flat memory's words (src/isa/cdc60/README.md), `--cm` words |
| The PPs | `loop.lisp` | src/isa/cdc12 (pp6000, pp170); a round steps each once |
| The CP | `loop.lisp` | src/isa/cdc60 (cdc6600, cyber175), ten instructions a round; EXN, MXN, MAN, RPN from the PPs |
| Channels | `chan.lisp` | active, full, data; functions offered to the equipment; [DTCYBER]'s protocol |
| Deadstart | `dstart.lisp` | the PPs to input, the panel's 12 words to PP 0 (DtCyber's NOS 2.8.7 panel) |
| 6612 console (DD60) | `console.lisp`, `show.lisp` | characters (three sizes) and dots on two screens, the keyboard from the host's keys |
| 679 tapes | `mt679.lisp` | four units, TAP images, read (packed), status, positioning; no writing |
| Real-time clock | `chan.lisp` | channel 14: IAN reads the microsecond counter |
| 844 / 885 disks | `dd844.lisp` | not described: every function refused; `--hda` .. `--hdz` are opened and kept |

## How far it runs

The Cyber 175 deadstarts DtCyber's NOS 2.8.7 deadstart tape (`ds.tap`,
from the DtCyber repository's `NOS2.8.7/tapes`, kept outside git):

    build-cy175/kit.cy175.pp170.hle --no-gpu --frames 60 --text-every 60 ds.tap

The panel's program reads the tape's first record, the loader reads 18
more and starts CTI (the Common Test and Initialization), which shows its
INITIAL OPTIONS on the left screen (A, O, U, H, CR) and waits for a key.
An OS load needs the disks.

The 6600 runs the panel's program and the loader's first part; the loader
then uses channel instructions with bit 5 of d set (no hang), which the
6000's PPs do not have, and waits on the tape channel. The NOS 2.8.7 tape is
for the 170 series.

## Timing

A round is a microsecond: each PP one instruction (the 6000 PP takes 1 to
4 major cycles), the CP ten. A frame is 20000 rounds, 20 ms. The PPs'
real cycle counts and the CP's unit times are not raced.

## Not described yet

- The 844 and 885 disks behind their controllers (DtCyber's dd8xx.c is
  the cross-check).
- The 170's status and control register (channel 16), the interlock
  register, the maintenance channel of the 800 series (17).
- The 865/875: the 800 series' PPs (the R register, LRD/SRD, 22-bit
  addresses), the CP's 21-bit RA/FL in use, the ESM.
- Card reader, printer, punch on channel 12.
