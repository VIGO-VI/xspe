---
name: white-room
description: "The white-room method for a restricted reference. One session reads the material and writes a specification of public behaviour. A second session implements from that specification alone. A blinded session compares the two versions for behaviour and for cost. Use it when a source is proprietary under a licence, or its licence does not allow a derivative here. Use it when the work is a component."
---

<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

# The white room

A restricted reference is a source whose code and text xspe cannot copy. Examples are proprietary material under a
licence. A copyright licence governs distribution. A contract can still govern access and use, and the basis decides
that. A derivative keeps the source's licence. The white room does not change a licence.

xspe reads the source to learn public behaviour. The behaviour enters xspe through a specification, and never through
the source. The implementation does not cite the source.

The method is the clean-room design of the software industry [CLEANROOM], as a legal practice describes it
[FINNEGAN]. It takes the public behaviour that the test needs and leaves the source's expression and structure. A
blinded comparison of two versions checks the result [BLIND]. The blinding follows blind analysis: the conductor
fixes the choice before anyone knows the value. It has three sessions (reader, implementer, comparer), one conductor, one
owner and a checker. The conductor is the session that the owner talks to.

The method serves the licence. xspe is GPL-3.0-or-later. Code that carries behaviour from a restricted source must
not carry its expression or structure.

## When the method applies

| Source | Method |
| --- | --- |
| A restricted source, a fact that one `facts-scout` report carries (a layout, an error code, an encoding, a NID, a register bit) | `facts-scout` reads it and reports the fact. No code, no text |
| A restricted source, a component: a function, a module, a table, a boot path, an ISA | This skill. The specification is the only channel |

The line is the unit, not the count. A fact is one item that a `facts-scout` report carries, and a second source can
confirm it. A component needs the method when a session can learn its behaviour only from the source. The specification
records the public behaviour that the test needs. It does not follow the source's file, module or function structure.

For source code, `CLAUDE.md` gives the licence rule. GPL-2.0-only is facts only. The permitted licences allow a port.
The white room is for a proprietary source.

## When not to use it

The method costs three sessions, one checker and one comparison. It is a fail condition to use it on a source that the
licence lets xspe use, or on a public document. Stop, and take the normal path.

Before the white room, look for an independent implementation of the same behaviour under a compatible licence. It is a
permitted source, and it can make the white room unnecessary. The basis is its own licence and its independent creation
[ALTAI].

Check its provenance: a project that copied the restricted source is not a permitted source, whatever its licence. The
upstream history, the licence file and a diff against the restricted source show it. Record them in the pull request.

A project with no clear licence, or one that uses the original's assets, is not a source for code. Read it for facts
only, as `docs/refs.md` says, and it can still inform the method.

| The thing read | The right path |
| --- | --- |
| An independent implementation under a compatible licence | Read, port and cite it. You may not need the white room |
| A project with no clear licence, or one that uses the original's assets | Read it for facts only. No code |
| Code under a permissive licence (MIT, BSD, Apache-2.0, ISC, zlib), GPL-3.0, GPL-2.0-or-later or LGPL | Read, port and cite the file and the commit. Keep the copyright line |
| A public manual, an API reference, a published header, a wiki | Read it and implement. Cite the page, the commit or the date. No split |
| A proprietary product with public documentation, for example Apple's Metal documentation | Read the documentation. The white room is for the code, not the manual |
| A restricted source, one fact | `facts-scout` |
| A restricted source, a component | This skill |

The licence of the artifact decides, not the vendor. A proprietary SDK can carry a public header, and a public manual
can describe a proprietary product. Read what the licence allows, and use the white room only for the part that it
forbids.

## The legal limit

The method separates expression, not the right to read, run or use. A source that the owner has no right to read, run
or use is outside the method. A court can allow a temporary copy to study a program for interoperability [SEGA92]
[SONY00], and it is fact-specific. Circumvention needs the conditions of 17 U.S.C. 1201(f): a lawful copy,
interoperability, information that is not readily available, and no infringement.

An independent implementation does not avoid a patent claim. The owner clears the patent, or designs around it, before
session 2.

It does not cure a breach of confidence [ALTAI]. It also does not answer a trademark claim. A fact can be a trade
secret. The owner decides whether the fact is public. The owner settles those questions, with counsel where the owner
has counsel, before session 1 starts.

This skill is a procedure. It does not decide whether a use is lawful. The owner decides that outside this repository,
with counsel where there is one.

The method is a reasonable effort to avoid a violation. It is not a guarantee. The record shows the effort: the basis,
the public source of each item, the check, the comparison and the owner's review.

## The roles

| Role | Reads | Writes | Never |
| --- | --- | --- | --- |
| The reader, session 1 | the restricted reference | the specification | code, or a second read |
| The implementer, session 2 | the specification | the xspe code and its test | the reference, and its names, strings, traces and timings |
| The comparer, session 3 | two versions, as `v1` and `v2` | the table of differences | the mapping of `v1` and `v2` to their sources |
| The conductor | the specification and the reports | the briefs, the mapping, the reports | the reference |
| The owner | the specification, the code, the tests, the goldens and the blinded report | the review and the acceptance | the reference, a name from inside it, the mapping, and a run of it |

The reader uses `white-room-read`. The conductor runs `white-room-review` for the owner when the white room ends. The
comparer uses `white-room-compare`.

The split holds only when the reader does not implement and the implementer does not read. A session that does both
has no white room, whatever its records say. The split controls the context, not the weights. The brief and the hold
record the model, and the owner decides the risk that its data carries before session 1.

The owner stays clean so that the owner can review the result for quality. The project adds only code that the owner
can review. The owner reads the specification, the code, the tests, the golden files and the blinded report, and never
reads the reference or the mapping. The conductor passes only the clean channel to the owner: a behaviour, a number, a
verdict. It never passes a file, a line, a function, a string or a trace of the reference.

The owner does not run the reference and does not compare the two versions. A session runs the comparison on the
machine, even when the machine is the owner's, and the owner reads the blinded report.

An owner who reads the reference saw it, and cannot review that topic. The work waits.

The conductor can also implement. When it does, it takes the rules of session 2, and a separate session holds the
mapping.

The reader and the implementer do not communicate. The specification is the only channel, and the conductor carries
it. A session that read the source saw it. It does not implement the topic, and it does not review that code.

## The channel

The specification is the only thing that session 2 receives. Session 1 reports one line to the conductor. The line
gives the path of the specification, its hash, and the exact version or commit that it read. It also gives the
statement that it read the reference for behaviour only. It gives no fact, name, path, quote or timing from the
reference. Session 2 attests that it read the specification only.

The conductor spawns session 1 with a brief that names the source, the licence, the right to read, run and use, and
the question. The brief holds the basis document, the person who decided and the date. A brief without that basis
stops session 1. The work names the source in the brief and in the entry of `docs/refs.md`. It never names a file, a
line, a function or a section of the source.

Do not use `facts-scout` as session 1. Its report is a fact, and the conductor would receive the fact.

Before session 2 starts, a second reading session runs `white-room-read` as the checker. It checks the specification
for expression, for trade secrets and for the source's structure. It did not write the specification. It reports
`clean`, or the requirement that is too close, and nothing else. The checker does not implement.

## The cost clause

A white-room implementation that gives the right numbers can still be far slower, and no one notices. Cost is a
property of the product in this tree (#1732, `xspe-profile`, `docs/cost.md`). The method therefore carries cost as
behaviour:

1. Session 1 records the complexity of each operation, the memory bound, and the budget for latency or throughput.
   Where the brief allows a run, session 1 records its measured numbers in the hold, never in the specification. It
   never records a trace.
2. The implementer receives the budget and the golden numbers. It never receives a timing from the reference.
3. The comparison of cost is not blind for the conductor or for the benchmark session, because each number needs its
   side. It is blind for the implementer, which sees a target, never the other version's time.
4. When the conductor implements the change itself, a separate session holds the mapping. The conductor then receives
   the verdict and the ratio only, never the reference's absolute numbers.
5. A new benchmark goes in Amberlith when possible (`.claude/rules/benchmarks.md`). A hardware cost probe goes through
   `tools/cost-manifest.lisp` (the test `cost_manifest`). Otherwise use `rec_bench`, the kit's summary, or the ctest
   that carries the case, and give the numbers in the pull request.
6. `white-room-compare` measures the two versions. It uses one machine, the same inputs and the same build options, 3
   runs and the median, and the peak memory or the allocation count.

The acceptance rule:

> No algorithmic regression against the reference where the reference can run. Within the tolerance of the
> specification's budget where it cannot. The pull request records a shortfall with its cost comparison and its
> reason. The team never accepts a shortfall in silence. Claim a speed win only from a measurement on the same machine
> and the same inputs.

## The blinded comparison

The two versions are the original and the white-room implementation. Where the reference cannot run, the original is
the previous xspe implementation. It can also be the golden results of the specification. The cost rule then falls
back to the budget.

1. The conductor builds both versions, and gives each a neutral name (`v1`, `v2`). It writes the mapping to a file in
   the hold, with the hash of each build. The mapping does not enter git. The conductor writes the acceptance
   thresholds at the same time, before anyone sees a number.
2. The comparison runs after session 2 commits the implementation. A number that arrives before it gives a target to
   tune to, and it biases the implementation.
3. The comparer runs `white-room-compare` and reports every difference.
4. The conductor unblinds the report and attributes each difference to a requirement of the specification. A
   difference that no requirement covers is a gap. Session 1 adds a requirement, the checker checks it, and the owner
   approves it.
5. Session 2 fixes the difference from the requirement alone. The comparison runs again with new labels.

The mapping is the record that makes the result defensible. Keep it in the hold, and give its hash in the pull
request. The hold is private, and the conductor produces it in litigation, under a protective order. The owner
authorises it.

## The end

The white room ends when a comparison reports no difference. The conductor runs `white-room-review` at that moment,
without a request from the owner. The owner is the reviewer, and the conductor is the initiator. The review does not
wait for the end of the session, because the context can compact.

## Records and licence

- The code enters the repository under GPL-3.0-or-later, as all code here does. The channel holds no code, comment,
  string, table or identifier from the reference.
- Add one entry to `docs/refs.md` for the read. It names the project, the exact version, tag or commit, the licence and
  the basis. It does not name a file, a line, a function or a section of the source.
- That entry also gives the words "read for behaviour only, no code or text taken", and the id of the specification.
  The entry records the instruction to read. It is not a citation by the result.
- The code and the tests cite the requirement of the specification that they satisfy, for example `WR-3`. They never
  cite the source.
- The specification does not name the source. It gives public behaviour, numbers and the cost budget only. The commit
  subject follows `xspe-pr`. The pull request body names the requirement and the specification id.
- For a confidential source, the public entry and the public index give a neutral id. The hold keeps the name. The
  owner approves the public text, with counsel where there is one.
- The record lives where `white-room-read`, "Where it lives" puts it: the issue for a public source, and the private
  hold for a confidential one. The public index is in the pull request. The mapping stays in the hold. The hold
  survives the loss of the machine.
- The owner holds the copyright. A model or tool is not an author or a copyright holder.
- A model is not a source. The specification is the source for session 2. The owner marks a fact from the model's
  memory *(unverified)*.
- Keep the record while the code is in the repository, and indefinitely after a legal hold. It holds the brief, the
  basis, the attestations of the reader and the implementer, the specification and the mapping. It also holds the
  report, the model, the session ids, the access log and the redacted transcript.

## Failure modes

| Symptom | The cause | The correction |
| --- | --- | --- |
| The specification holds the source's function names | A paraphrase of code | Write the behaviour in the words of the operation |
| The specification holds the source's internal order or output | The record is the structure | Keep public behaviour only, and justify each number |
| Session 1 also wrote the code | The split failed | Discard the code, and use a new implementer |
| The comparer knew the mapping | A gap in the brief | Blind again with new labels |
| The owner read or ran the reference | The blind broke | The work waits |
| The brief has no right to read, run or use | The gate has no basis | Stop session 1 |
| The implementation is correct and much slower | No cost clause | Add the budget, and compare the cost |
| The method ran on a permissive source or a public document | The licence allowed the direct path | Stop, and use the normal path |
| The two versions ran on different machines | No control of the input | Measure again on one machine |
| The pull request says "as in the reference" | The result cites the source | Remove it. Name the requirement |
| The refs entry names a file of the source | The entry cites a sector | Name the project and the version only |
| The code cites the source | The channel passed into the result | Cite the requirement of the specification |
| The specification sits in the issue or git for a confidential source | The record left the hold | Move it to the hold, and keep the public index |
| The hold lives on one machine only | A wiped device takes the record | Use a private repository, or an encrypted copy off the machine |

## Checklist

A reviewer checks every item. An uncheck names the item, the file and the line, and the reason. The work continues
until the list is full. An exception needs the owner's written approval, with counsel where there is one. It cannot
cover the basis, the trade-secret gate, the blind or the access record.

- [ ] The basis covers read, run and use, and the brief holds it.
- [ ] The brief and the hold record the model, and the owner decided the risk that its data carries.
- [ ] The owner's counsel reviewed the basis, where there is counsel.
- [ ] The conductor checked the licence, the upstream history and a diff against the restricted source.
- [ ] The licence of the artifact forbids the direct path. A permissive licence or a public document stops the method
  here.
- [ ] The work names the source in the brief and in the `docs/refs.md` entry only.
- [ ] Session 1 read the source under `white-room-read`. It wrote no code.
- [ ] The specification gives each requirement a number, the golden results and a cost budget. It holds public
  behaviour only, and it names no file, line, function or section of the source.
- [ ] The specification says why each number is a fact or public behaviour.
- [ ] A reviewer that read the source checked the specification for the source's expression.
- [ ] Session 2 read the specification only.
- [ ] The implementer attested that it read the specification only.
- [ ] The code cites the requirement that it satisfies, and not the source.
- [ ] `white-room-compare` compared behaviour and cost on one machine, with the same inputs.
- [ ] The two builds have neutral labels, and the mapping is in the hold.
- [ ] The conductor attributes each difference to a requirement, and compares the fixed version again.
- [ ] The owner reviewed the result under `white-room-review`, and read no part of the reference or the mapping.
- [ ] The final review ran when the white room ended, before the context compacted.
- [ ] The owner did not run the reference or compare the two versions.
- [ ] The public index is in the pull request, and the hold survives the loss of the machine.
- [ ] The record shows the reasonable effort: the basis, the public source of each item, the check and the comparison.
- [ ] `docs/refs.md` has the entry for the read, and the result does not cite the source.
- [ ] `xspe-profile`'s before and after table is in the pull request.
