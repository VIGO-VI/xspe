---
name: white-room
description: "The white-room method for a restricted reference. One session reads the material and writes a behaviour specification. A second session implements from that specification alone. A blinded session compares the two versions for behaviour and for cost. Use it when a source is proprietary, leaked or under a licence that forbids translation. Use it when the work is a component, not one fact."
---

# The white room

A restricted reference is a source whose code and text xspe cannot copy or translate. Examples are proprietary
material, a leaked document, and code under a licence that forbids translation. GPL-2.0-only is one such licence.
xspe reads the source to learn behaviour. The behaviour enters xspe through a specification, and never through the
source. The implementation does not cite the source.

The method is the clean-room design of the software industry [CLEANROOM], as an IP practice describes it [FINNEGAN],
with a blinded comparison of two versions. The blinding follows blind analysis in the experimental sciences [BLIND]:
the conductor fixes the choice before anyone knows the value. It has three sessions and one conductor. The conductor
is the session that the owner talks to.

The method serves the licence and the law. xspe is GPL-3.0-or-later. Code that carries behaviour from a restricted
source must be independent of that source.

## When the method applies

| Source | Method |
| --- | --- |
| A restricted source, a fact that one `facts-scout` report carries (a layout, an error code, an encoding, a NID, a register bit) | `facts-scout` reads it and reports the fact. No code, no text |
| A restricted source, a component: a function, a module, a table, a boot path, an ISA | This skill. The specification is the only channel |

The line is the unit, not the count. A fact is one item that a `facts-scout` report carries, and a second source
can confirm it. A component is behaviour that needs the order and the structure of many such items. A component is
a translation if its implementation follows the source's structure. The white room exists for that translation.

A licence that forbids translation makes the source restricted even when the source is public. Check the licence
first (`CLAUDE.md`, "License"). ScarletNX, Eden, PCSX2 and Play! allow a port. RPCS3, AnyPS5 and Atmosphère do not.
shadPS4 allows one by its licence, but `docs/refs.md` reads it for facts only.

The method separates expression, not access. It does not make a leak lawful, and it does not cure a breach of
confidence [ALTAI]. It also does not answer a patent or a trademark claim. If the source came from a leak, an NDA or
a circumvention, the owner decides that question before session 1 starts.

This skill is not legal advice. A session that follows it as written keeps the copyright and licence position, and
the record shows how. The other legal questions stay with the owner.

## When not to use it

The method costs three sessions and one comparison. It is a fail condition to use it on a source that the licence
lets xspe use, or on a public document. Stop, and take the normal path.

| The thing read | The right path |
| --- | --- |
| Code under a permissive licence (MIT, BSD, Apache-2.0, ISC, zlib), GPL-3.0, GPL-2.0-or-later or LGPL | Read, port and cite the file and the commit. Keep the copyright line |
| A public manual, an API reference, a published header, a wiki | Read it and implement. Cite the page, the commit or the date. No split |
| A proprietary product with public documentation, for example Apple's Metal documentation | Read the documentation. The white room is for the code, not the manual |
| A restricted source, one fact | `facts-scout` |
| A restricted source, a component | This skill |

The licence of the artifact decides, not the vendor. A proprietary SDK can carry a public header, and a public
manual can describe a proprietary product. Read what the licence allows, and use the white room only for the part
that it forbids.

## The roles

| Role | Reads | Writes | Never |
| --- | --- | --- | --- |
| The reader, session 1 | the restricted reference | the specification | code, or a second read |
| The implementer, session 2 | the specification | the xspe code and its test | the reference, and its names, strings, traces and timings |
| The comparer, session 3 | two versions, as `v1` and `v2` | the table of differences | the mapping of `v1` and `v2` to their sources |
| The conductor | the specification and the reports | the briefs, the mapping, the reports | the reference |
| The owner | the specification, the code, the tests, the goldens and the report | the review and the acceptance | the reference, a name from inside it, and the mapping |

The split holds only when the reader does not implement and the implementer does not read. A session that does both
has no white room, whatever its records say.

The owner stays clean so that the owner can review the result for quality. The project adds only code that the
owner can review. The owner reads the specification, the code, the tests and the golden files, and never reads the
reference or the mapping. The conductor passes only the clean channel to the owner: a behaviour, a number, a
verdict. It never passes a file, a line, a function, a string or a trace of the reference.

An owner who reads the reference becomes tainted for that topic. Another clean maintainer must review it, or the
project does not add it.

The conductor can also implement. When it does, it takes the rules of session 2, and a benchmark role holds the
mapping.

The reader and the implementer do not communicate. The specification is the only channel, and the conductor
carries it. A session that read the source stays tainted for that topic. It does not implement the topic, and it
does not review that code.

## The channel

The specification is the only thing that session 2 receives. Session 1 reports one line to the conductor. The line
gives the path of the specification, its hash, and a statement that it read the reference for behaviour only. The
statement gives the exact version or commit that it read. It does not give a fact, a name, a path, a quote or a
timing from the reference.

The conductor spawns session 1 with a brief that names the source, the licence and the question. The work names the
source in that brief and in the entry of `docs/refs.md`. It never names a file, a line, a function or a section of
the source.

Do not use `facts-scout` as session 1. Its report is a fact, and the conductor would receive the fact. A reader
session writes a file and reports the path.

Before session 2 starts, a third party checks the specification for expression that comes from the source. The
checker did not write the specification. It is a reviewer that read the source, and not the author of the
specification. It reports `clean`, or the requirement that is too close, and nothing else. The checker does not
implement.

## The specification

Write the specification as a numbered list of requirements. Each requirement is testable from outside the
implementation, and it gives the input, the output and the tolerance.

It holds:

- the states, the inputs and the outputs of each operation.
- the numbers: values, error codes, the order of the checks, the layout of each structure with its offsets.
- the cost: the complexity of each operation, the bound on memory, and the budget for latency or throughput.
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

## The cost clause

A white-room implementation that gives the right numbers can still be far slower, and no one notices. Cost is a
property of the product in this tree (#1732, `xspe-profile`, `docs/cost.md`). The method therefore carries cost as
behaviour:

1. Session 1 records the complexity of each operation, the memory bound, and the budget for latency or throughput.
   Where the reference can run on this machine, session 1 records its measured numbers. It never records a trace.
2. The implementer receives the budget and the golden numbers. It never receives a timing from the reference.
3. The comparison of cost is not blind for the conductor or for the benchmark role, because each number needs its
   side. It is blind for the implementer, which sees a target, never the other version's time.
4. When the conductor implements the change itself, a separate benchmark role holds the mapping. The conductor
   then receives the verdict and the ratio only, never the reference's absolute numbers.
5. Run both versions on the same machine, with the same inputs and the same build options. Run each case 3 times
   and give the median (`xspe-profile`, "Rules for a measurement"). Record the peak memory or the allocation count
   with the input that produced it.
6. A new benchmark goes in Amberlith when possible (`.claude/rules/benchmarks.md`). A hardware cost probe goes
   through `tools/cost-manifest.lisp` (the test `cost_manifest`). Otherwise use `rec_bench`, the kit's summary, or
   the ctest that carries the case, and give the numbers in the pull request.

The acceptance rule:

> No algorithmic regression against the reference where the reference can run. Within the tolerance of the
> specification's budget where it cannot. The pull request records a shortfall with its cost comparison and its
> reason. The team never accepts a shortfall in silence. Claim a speed win only from a measurement on the same
> machine and the same inputs.

## The blinded comparison

The two versions are the original and the white-room implementation. Where the reference cannot run, the original
is the previous xspe implementation. It can also be the golden results of the specification. The cost rule then
falls back to the budget.

1. The conductor builds both versions, and gives each a neutral name (`v1`, `v2`). It writes the mapping to a file
   in the hold directory, with the hash of each build. The mapping does not enter git. The conductor writes the
   acceptance thresholds at the same time, before anyone sees a number.
2. The comparison runs after session 2 commits the implementation. A number that arrives before it gives a target
   to tune to, and it taints the implementation.
3. The comparer receives the two builds, the inputs and the report format. It does not receive the mapping, a
   source name, or a description that tells the two apart. The brief gives no expected result.
4. The comparer runs the same inputs on the same machine, for behaviour and for cost, and reports each difference
   with its input and its size. It reports every difference. A difference that favours the white-room version goes
   in the report too.
5. The conductor unblinds the report and attributes each difference to a requirement of the specification. A
   difference that no requirement covers is a gap in the specification, and session 1 answers it with a new
   requirement.
6. Session 2 fixes the difference from the requirement alone. The comparison runs again with new labels.

The mapping is the record that makes the result defensible. Keep it beside the specification in the hold
directory, and give its path and its hash in the pull request. Do not publish it.

## Records and licence

- The implementation is GPL-3.0-or-later and independent. No code, comment, string, table or identifier comes
  from the reference.
- Add one entry to `docs/refs.md` for the read. It names the project, the exact version, tag or commit, and the
  licence. It does not name a file, a line, a function or a section of the source.
- That entry also gives the words "read for behaviour only, no code or text taken", and the id of the
  specification. The entry records the instruction to read. It is not a citation by the result.
- The code and the tests cite the requirement of the specification that they satisfy, for example `WR-3`. They
  never cite the source.
- The specification does not name the source. It gives behaviour, numbers and the cost budget only. The commit
  subject follows `xspe-pr`. The pull request body names the requirement and the specification id.
- Keep a specification of a proprietary or leaked source in the hold directory that the owner names. A
  specification of a public restricted source may live in the issue for the work, or enter the pull request when it
  holds behaviour only. It is then the record of independence. The mapping never enters git.
- Keep the record for the life of the release. It holds the brief, the attestation, the specification, the mapping
  and the comparison report. They are the answer to a question about provenance.

## Failure modes

| Symptom | The cause | The correction |
| --- | --- | --- |
| The specification holds the source's function names | A paraphrase of code | Write the behaviour in the words of the operation |
| Session 1 also wrote the code | The split failed | Discard the code, and use a new implementer |
| The comparer knew the mapping | A leak in the brief | Blind again with new labels |
| The owner read the reference | The taint reached the reviewer | Another clean maintainer reviews, or the work stops |
| The implementation is correct and much slower | No cost clause | Add the budget, and compare the cost |
| The method ran on a permissive source or a public document | The licence allowed the direct path | Stop, and use the normal path |
| The two versions ran on different machines | No control of the input | Measure again on one machine |
| The pull request says "as in the reference" | The result cites the source | Remove it. Name the requirement |
| The refs entry names a file of the source | The entry cites a sector | Name the project and the version only |
| The code cites the source | The channel leaked into the result | Cite the requirement of the specification |
| The specification sits in git for a proprietary source | The source is proprietary or leaked | Move it to the hold directory, and keep the hash in the pull request |

## Checklist

- [ ] The licence forbids translation, or the source is proprietary. The method applies.
- [ ] The licence of the artifact forbids the direct path. A permissive licence or a public document stops the
  method here.
- [ ] The owner, or another clean maintainer, reviewed the result and the goldens, and read no part of the
  reference or the mapping.
- [ ] The work names the source in the brief and in the `docs/refs.md` entry only.
- [ ] Session 1 read the source and wrote the specification. It wrote no code.
- [ ] The specification gives each requirement a number, the golden results and a cost budget. It names no file,
  line, function or section of the source.
- [ ] A third party checked the specification for the source's expression.
- [ ] Session 2 read the specification only.
- [ ] The code cites the requirement that it satisfies, and not the source.
- [ ] The two builds have neutral labels, and the mapping is in the hold directory.
- [ ] The conductor attributes each difference to a requirement, and compares the fixed version again.
- [ ] `docs/refs.md` has the entry for the read, and the result does not cite the source.
- [ ] `xspe-profile`'s before and after table is in the pull request.
