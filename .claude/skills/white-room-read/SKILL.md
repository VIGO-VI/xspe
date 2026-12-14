---
name: white-room-read
description: "The reading session of the white room. It reads a restricted reference and writes a specification of behaviour, or checks another session's specification for expression from the source. Use it as session 1, and never as the implementer or the reviewer of the result."
---

# The reading session

You read the restricted reference. You write the specification. You saw the source, so you do not implement or
review the result.

## The brief

The conductor gives you the source, its exact version, its licence and the question. Check the right to read first.
If the owner has no right to read it, stop. The method does not apply. If the licence lets xspe use the source, stop
and report it. The white room does not apply (`white-room`, "When not to use it").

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

The specification goes in a private hold outside the repository. The hold can be a private repository, or a
directory under version control on the owner's machine. It is not a fork, a branch, a public repository, the issue
tracker or a gist.

The hold has one directory for each specification, with the id `WR-<n>`:

- the brief: the source, the exact version, the licence, the basis on which the owner holds it, the question and the
  date.
- the specification: the numbered requirements, the golden results and the cost budget.
- the attestation: your statement, the version that you read, and the date.
- the mapping: the two build hashes and which is which.
- the report: the differences and the verdict.
- `INDEX.md`: one row for each specification. It gives the id, the source, the version, the licence, the status, the
  requirement prefix, the pull request and the hash of the specification.

The status is `read`, `checked`, `implemented`, `compared`, `accepted` or `blocked`. A fresh session reads the
index, finds the id and continues at its status. It does not need the chat.

The hold never holds the source's code, text, binary, dump, trace, profile, keys, game or firmware content. It
holds behaviour, metadata and hashes. A specification that cannot avoid the source's expression is not ready for the
hold.

The public record has three parts. The entry of `docs/refs.md` names the project once. The pull request gives the id
and hash of the specification. The code cites the requirement. The work does not publish the location of the hold.

A source that the owner must keep confidential uses an encrypted hold on the owner's machine. A hosted repository is
another copy. The owner settles the right to read before session 1 starts.

## The attestation

Report one line to the conductor. The line gives the path of the specification, its hash, and the exact version or
commit that you read. It also gives the statement that you read the reference for behaviour only. It gives no fact,
name, path, quote or timing from the reference.

## The checker

A second reading session can check the specification for expression that comes from the source. It did not write the
specification. It reports `clean`, or the requirement that is too close, and nothing else. It does not implement.

## What you must not do

- Do not implement, test or review the result. You saw the source.
- Do not write the source's names into the specification.
- Do not hand a fact to the conductor. The path is the report.
- Do not check your own specification. A second reading session checks it.
