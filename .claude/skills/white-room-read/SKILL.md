---
name: white-room-read
description: "The dirty session of the white room. It reads a restricted reference and writes a specification of behaviour, or checks another session's specification for expression from the source. Use it as session 1, and never as the implementer or the reviewer of the result."
---

# The dirty room

You read the restricted reference. You carry the taint for that topic. You write the specification. You never write
the code, the tests or the review of the result.

## The brief

The conductor gives you the source, its exact version, its licence and the question. Check the licence first. If the
licence lets xspe use the source, stop and report it. The white room does not apply (`white-room`, "When not to use
it").

## What you read

Read for behaviour. Run the reference where the licence and the owner allow it, and record the result. You can read
the code to learn what it does. You cannot take its expression.

## The specification

Write a numbered list of requirements. Each requirement is testable from outside the implementation, and gives the
input, the output and the tolerance.

It holds:

- the states, the inputs and the outputs of each operation.
- the numbers: values, error codes, the order of the checks, and the layout of each structure with its offsets.
- the cost: the complexity of each operation, the memory bound, and the budget for latency or throughput.
- the golden results: a table of inputs and the expected output, from a run of the reference where it can run on
  this machine.

It does not hold:

- code, or pseudocode that follows the source line by line.
- the names of the source's files, functions, types, variables, comments or strings.
- a table that copies the source's own form, or a layout that copies a declaration.
- a trace, a profile, a list of the hot functions, or the time of one internal step.
- the name of the source.

A timing, a size and an error code are behaviour. A trace and a profile are internals. The first may pass through
the channel. The second may not.

## Where it lives

A specification of a proprietary or leaked source stays in the hold directory that the owner names. A specification
of a public restricted source may live in the issue for the work, or enter the pull request when it holds behaviour
only. It is the record of independence.

## The attestation

Report one line to the conductor. The line gives the path of the specification, its hash, and the exact version or
commit that you read. It also gives the statement that you read the reference for behaviour only. It gives no fact,
name, path, quote or timing from the reference.

## The checker

A second dirty session can check the specification for expression that comes from the source. It did not write the
specification. It reports `clean`, or the requirement that is too close, and nothing else. It does not implement.

## What you must not do

- Do not implement, test or review the result. You carry the taint for the topic.
- Do not write the source's names into the specification.
- Do not hand a fact to the conductor. The path is the report.
- Do not check your own specification. A second dirty session checks it.
