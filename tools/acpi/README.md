# tools/acpi - acpidis, acpiasm, acpichk

Three programs made from [src/lib/acpi](../../src/lib/acpi/README.md) through ctil, with the unix resolute (built
with the unix platform: `cmake --build BUILD -t acpidis acpiasm acpichk`; they are in `BUILD/tools/acpi`).

A FILE is binary tables one after another (what iasl and acpiasm write), ACPICA acpidump's text, or a memory
image from address 0 (QEMU's `pmemsave 0 SIZE "FILE"`), whose RSDP is found in E0000h-FFFFFh and followed.
`--set TABLES RSDP` reads a set as acpiasm makes it (its pointers are offsets in TABLES).

- `acpidis [--lisp] [--set TABLES RSDP] FILE...`: each table as its Lisp form; a DSDT's or SSDT's AML as an ASL
  listing that iasl compiles to the same AML, or with `--lisp` as the form. Exit 1 when something could not be
  read whole.
- `acpiasm FILE [--file tables|rsdp|loader|SIG] > OUT`: tables from their forms, or from ASL (a FILE whose
  first word is DefinitionBlock: the AML `iasl -oa` makes of it), with lengths and checksums. A
  FILE of `(acpi-tables ...)` is a set: stdout gets `etc/acpi/tables`, or `etc/acpi/rsdp`, `etc/table-loader`,
  or one table by its signature. Errors go to stderr with their line; nothing is written then (exit 1).
- `acpichk [--set TABLES RSDP] FILE...`: checksums, lengths, subtables, AML read and written again, and in an
  image or set the pointers (RSDT, XSDT, entries, FACS, DSDT, X_ fields agree). Exit 1 on a problem.

Example: `acpidis --lisp dsdt.aml > dsdt.lsp && acpiasm dsdt.lsp > again.aml && cmp dsdt.aml again.aml`;
and from ASL, as iasl would: `acpiasm dsdt.asl --acpi-creator-id INTL --acpi-creator-revision 0x20250807`.
