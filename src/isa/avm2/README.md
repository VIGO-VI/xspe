# src/isa/avm2: ActionScript 3 Virtual Machine (AVM2)

Package `ISA.AVM2`. ActionScript 3 (ABC v46.16) bytecode as a guest ISA, from [AVM2] chapters 2 through 5 (`docs/refs.md`).

## Files

| File | Contents |
| --- | --- |
| `optab.lisp` | The AVM2 opcode table (`#x01`..`#xF3`) and operand shapes. |
| `state.lisp` | Tagged frame/operand stack, scope stack, object model in the collected heap of `src/lib/gcheap.lisp`, normalized `defisa`/`defregs`/`defcontrol`/`defmem`/`defexceptions`. |
| `vtab.lisp` | Trait tables of classes, scripts and domains, class records, type tests and interfaces. |
| `conv.lisp` | Conversions between ActionScript values, numbers and text. |
| `defavm2.lisp` | `defavm2` macro and ABC operand readers. |
| `stack.lisp` | Stack operations, constant pushes, locals, debug no-ops. |
| `arith.lisp` | Arithmetic, bitwise, comparisons and ECMA/AS3 conversions. |
| `flow.lisp` | Branches, `lookupswitch`, frame return, exception delivery. |
| `object.lisp` | Scope stack, objects, arrays, slots, and runtime-resolved multiname/call boundaries. |
| `exec.lisp` | Variable-length AVM2 decoder, executor, step and run loop. |
| `asm.lisp` | Compile-time AVM2 assembler, ABC v46.16 builder, and `FWS` SWF wrapper for tests. |

## Gaps

- Runtime multiname resolution, class instantiation, closures, type checks, `callmethod` dispatch-id and `callstatic` method-index calls, and exception table delivery run through `src/sys/flash` and `flow.lisp`. A static method sees the scopes that `newclass` captured, without the class object. Each frame keeps the default XML namespace (`+link-dxns+`), and an object has one data word for the machine (`+avm2-obj-data+`). `dxns`, `dxnslate`, `esc_xelem`, `esc_xattr` and the Alchemy domain memory opcodes still raise `:native` or `:refused`.
- `avm2-deliver` searches exception tables across call frames and uses a one-byte offset adjustment for the caller instruction. Catch clause type matching is not done.
- `asm.lisp` builds test ABCs, including runtime multinames and exception tables.
