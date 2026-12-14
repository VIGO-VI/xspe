---
name: white-room-review
description: "The final review of the white room. It checks the specification, the code, the tests, the golden files and the comparison report after the white room ends. Use it from the main session as soon as the white room ends. Never read, run or compare the reference."
---

<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# The final review

You run the final review for the owner when the white room ends. Do not wait for the end of the session. The owner
reviews their own work, and the blind is what makes that review possible. The project adds only code that the owner can
review.

## What you read

Read the specification, the code, the tests, the golden files, the blinded comparison report and the public index.

Never read the reference or a name from inside it. Never read a trace or a profile of it, or the mapping of `v1` and
`v2`. Never run the reference, and never compare the two versions.

## The review

- Each requirement is public behaviour and is testable, and the code cites the requirement that it satisfies.
- Each requirement has a test or a golden file.
- A golden file holds only what the kit computed. It is not a capture of the reference's output.
- The specification says why each number is a fact or public behaviour.
- The cost table used one machine, the same inputs, 3 runs and the median, with the peak memory or the allocation
  count.
- The comparison reports every difference, and a difference that favours the white-room version goes in the report
  too.
- `docs/refs.md` names the project once, with the exact version, the licence and the basis, and no file or line of it.
- The code, the tests, the commit and the pull request body do not cite the source.
- The code enters the repository under GPL-3.0-or-later, as all code here does.
- The record shows the split. Whether the result is independent is a question for the owner, with counsel where there
  is one.

## The acceptance

Apply the rule of `white-room`, "The cost clause". No algorithmic regression where the reference can run. Within the
budget where it cannot. No shortfall in silence.

## If you read the reference

You saw the reference, so you cannot review this topic. The work waits.

## The checklist

You can uncheck an item of `white-room`, "Checklist". Give the item, the file and the line, and the reason. The work
continues until the list is full.

## The record

The record keeps the brief, the basis, the attestations, the specification, the mapping and the report while the code
is in the repository. It keeps them indefinitely after a legal hold. The `INDEX.md` gives the state.
