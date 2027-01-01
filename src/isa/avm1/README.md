# src/isa/avm1: ActionScript 1/2 (AVM1)

Package `ISA.AVM1`. ActionScript 1 and 2 bytecode as a guest ISA, from [SWF19] chapters 4 and 5 (`docs/refs.md`).

## Files

| File | Contents |
| --- | --- |
| `optab.lisp` | The AVM1 ActionRecord opcode table (SWF 3 through SWF 7). |
| `state.lisp` | Tagged operand stack, 256 registers, call frames, constant pool, guest heap object model, normalized `defisa`/`defregs`/`defcontrol`/`defmem`/`defexceptions`. |
| `defavm1.lisp` | `defavm1` macro binding each opcode byte to its semantics. |
| `stack.lisp` | Stack manipulation, `ActionPush` (all 10 value types), `ActionConstantPool`, `ActionStoreRegister`. |
| `arith.lisp` | SWF 4 numeric and SWF 5+ typed arithmetic, bitwise operations, comparisons, strings. |
| `flow.lisp` | Branches, `ActionTry`, `ActionDefineFunction`/`ActionDefineFunction2`, calls and returns. |
| `object.lisp` | Variables, objects, arrays, and Flash host/timeline natives. |
| `exec.lisp` | Variable-length ActionRecord length decoder, executor, step and run loop. |
| `asm.lisp` | Compile-time AVM1 assembler and minimal `FWS` SWF wrapper for tests. |

## Gaps

- `ActionMB*` string actions handle UTF-8 code points (`0x00`..`0x10FFFF`); pre-SWF 6 legacy double-byte codepages are not decoded.
- `ActionTry` runs catch and finally blocks, including a throw across a function call. `ActionWith` runs its block with the object as the scope and refuses a prototype cycle. `ActionCastOp`, `ActionExtends`, `ActionDelete`, `ActionDelete2`, `ActionEnumerate*` and `ActionInstanceOf` run, and property lookups follow the prototype chain after checking the object table.
- Flash Player timeline, display, and host actions (`ActionTrace`, `ActionPlay`, `ActionStop`, `ActionGotoFrame*`, `ActionGetProperty`, `ActionSetProperty`, `ActionGetTime`, `ActionRandomNumber`) raise `:native` or `:unresolved` for `src/sys/flash`.
