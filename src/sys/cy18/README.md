<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cy18: the CDC Cyber 18 (the 1700 line)

`XSPE_MACHINE=cy18`: the Cyber 18's processor (src/isa/cdc16, the model `cy18`: the 1700's
basic set and the enhanced set, [CY18HR]) runs a core image with the 1711/1713
teletypewriter on the A/Q channel ([C1700RM] section 5). `-DXSPE_CDC16_MODELS=cdc1700` builds a
1700 instead. The interpreter runs it; lle is the only mode; no display.

    kit [options] IMAGE

IMAGE is a core image: hexadecimal 16-bit words, anything else between them, `*` to the end
of the line a comment.

<!-- modes -->
Modes: `lle` (the only one: the program runs on the modelled processor and teletypewriter).

<!-- options -->
| Option | Default | |
|---|---|---|
| `--org ADDR` | 0 | the address of the image's first word |
| `--start ADDR` | `--org` | where the run starts |
| `--keys N` | 1 | the console's switches: 1 SELECTIVE STOP, 2 SELECTIVE SKIP, 4 PROGRAM PROTECT |
| `--input FILE` | none | the teletypewriter's keys: FILE's bytes |
| `--dump ADDR` | none | at the end: the 16 words from ADDR |

The run ends at a selective stop (an SLS with the switch on): the exit status is 0 and the
registers are said. An instruction refused (the Cyber 18's micro memory, ports, M05
devices: SIO, SPS, DMI, EMS) ends it as a fault with its P.

## The hardware

| Part | State | Source |
|------|-------|--------|
| Processor | the 1700's set and the Cyber 18's enhanced set, the 32K mode; interrupts taken by `<model>-interrupt` but no device asks for one yet | [C1700RM], [CY18HR] |
| Storage | 32768 words, the program protect bits | [C1700RM] 4-6 |
| Teletypewriter | equipment 1 (Q 0090 data, 0091 director): OUT types A's bits 6-0, INP reads `--input`'s next byte, the director status is Ready and Data (and Read mode when selected) | [C1700RM] 5-23 to 5-25 |
| Other equipment | none: its addresses answer with a Reject *(unverified: [C1700RM] names the device's Reject; the one for an address nobody answers is taken as the same)* | [C1700RM] 5-2 |

## Not done

- The teletypewriter's times (100 ms a character) and interrupts; a program that waits on
  the Data interrupt waits for ever. Read mode's Lost Data, EOT and Alarm.
- The 65K mode, the page registers' mapping, the micro memory.
- Disks, tapes, the 1728/1729 card reader, paper tape: MSOS needs a disk controller first
  (the 1733/1738 and the Cyber 18's MOS-era disks), and an MSOS disk image (local only).
- No OS image, manual or key goes into git; tests take them through `xspe_test_input`
  (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Tests

tests/sys/cy18 (a build with `XSPE_MACHINE=cy18`): `cy18_hello` (the enhanced set's LCA and
AR1 type "HELLO, CYBER 18!"), `cy18_echo` (INP and OUT echo a file's keys), `cy18_dump`.
