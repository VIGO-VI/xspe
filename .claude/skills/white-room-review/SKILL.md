---
name: white-room-review
description: "The clean approver of the white room. It reviews the specification, the code, the tests, the golden files and the comparison report for quality, and accepts or refuses. Use it as the owner or maintainer, and never read, run or compare the reference."
---

# The clean review

You are the owner or the maintainer. You stay clean so that you can review the code and the goldens for quality. The
project adds only code that you can review.

## What you read

Read the specification, the code, the tests, the golden files, the comparison report and the public index.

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
- The record shows the split. Whether the result is independent is counsel's question.

## The acceptance

Apply the rule of `white-room`, "The cost clause". No algorithmic regression where the reference can run. Within the
budget where it cannot. No shortfall in silence.

## If you read the reference

You saw the reference, so you cannot review this topic. The work waits, or the owner names a reviewer for this topic.

## The checklist

You can uncheck an item of `white-room`, "Checklist". Give the item, the file and the line, and the reason. The work
continues until the list is full. An adversarial subagent can do the same.

## The record

The hold keeps the brief, the basis, the attestation, the specification, the mapping and the report until the matter
ends. The `INDEX.md` gives the state.
