# Review RV-329 — reconciliation of SL-058

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Surface: the `sl-058` workspace at 8907e169, the whole slice from 5c255043 (132 files). Governing intent, highest first: the
user's rulings in notes.md ("Implementation run"), design.md, the criteria of plan.toml.

Reviewers with separate mandates and files, by `audit-brief.md` beside the slice. Each finding was tried by someone who did not
raise it before it came on this ledger.

| thread | attacks | reader |
|---|---|---|
| C1 | displays coming and going: no window lost, doubled or stranded; the settling and its retry; the order of river's events | Opus; Codex (Sol) |
| C2 | the restart file: formats 14 and 15, what is refused, what is dropped, old files, saving | Opus; Codex (Sol) |
| C3 | commands, focus, moves, holds, pads, direction | Opus; pi |
| C4 | what is drawn and said: cutting at the edge, chrome, zoom, drags, queries, the feed | Opus; pi |
| T1 | tests of displays: would each fail if the behaviour broke | Opus |
| T2 | the other tests, above all assertions changed in tests older than the slice | Sonnet; pi |
| M1 | maintainability: repetition, coupling, cohesion, leftovers, machinery for cases nobody meets | Opus; pi |
| D1 | conformance: criteria, design, rulings, logged decisions, `slice conformance` | Sonnet |

Invariants held to: no window is lost by an unplug or a restart; with one display nothing changes but the commands; each
interaction rule is in one place; STD-001 to STD-005, POL-001, POL-002.

Not a finding: the trial on two real displays, which the user deferred until after the slice (CHR-063).

## Synthesis

**The slice does what its design says, and no window is lost.** No blocker was found. Two findings were major, and both are about
swapping displays. F-2: a display with nothing on it was forgotten, so it returned as an unknown one and could take over another's
layout. F-3: when both displays were on for a moment, a strip arrived on the empty one as a row of narrow shares. Both followed the
locked design, and the user ruled that the design should change (2027-01-02).

**How it was tried.** Eight readers with separate mandates, by running the code more than by reading it: about 10,200 sessions
on one display against the build before the slice (12 differ, each explained); about 790,000 states written and read back, none
refused; 1,600 files of the old build read; 3 million faults injected into the settling; some 335 mutants. Someone else then tried
each finding but F-7. A fresh reader read the repairs alone: 36,000 random sessions with two to four displays, and files read in
both directions between the repaired build and 8907e169. It found two faults that the repairs had brought in (F-1, F-3: both
repaired, a0e3c1d9 and 6dbffa55), then read those two commits as well: 72,000 more sessions at 6dbffa55, no fault.

**What changed.** 22 commits, fe8ae727 to 6dbffa55. The source is about 250 lines shorter than when the audit began: the forgetting
(F-2), `settled-references` (F-12) and the guards against files the WM never writes (F-13) are gone. The unit suite takes 3.3 s on
a quiet machine, where it took 21 s.

**Accepted:**
- A rule the user set on an empty layout is lost once that layout has been host to another display's windows (F-3; docs/outputs.md).
  The audit chose this over a record of the rule, which touched six places. The user was not asked beforehand.
- With both displays on for a moment, a shown pad ends hidden.
- F-4 to F-7 are described in docs/outputs.md, not changed: each follows from a rule of the design, and one command puts it right.
- Params that a root kept for rules it was not using go with that same reset.

**Risks that stay:**
- No real cable, dock or sleep has been tried (CHR-063). Every claim here is from headless displays and from pure sessions.
- ISS-103: one random run in 24,000 fails on a restart made while a display is not identified yet. By the reader's account the
  property test's check is too strict there, and the WM is right; part of that is by reading, not run. The suite can rarely fail on it.
- The user's `commands.lisp` was changed for the new signature (`context-embeds` in `embeds-current-p`). `just check-config` loads
  it clean, but it cannot catch a command that fails when it is called (ISS-101), and `ascend` was not run.

**A way in for a reader.** `settle-monitors` (src/wm/displacement.lisp) is the one place where displays are matched, windows go
home, and windows find a host; its docstring has the five steps. `displace` and `take-back` (src/model/displacement.lisp) are
the pure part. t/display-properties.lisp drives all of it with random sessions. docs/outputs.md says what the user sees.

### Checks at the audited head

At e4254582, which has the code of 6dbffa55; by the seat, on 2027-01-02:

| check | result |
|---|---|
| `just gate`, empty cache | green; unit 5,779 tests, 0 failed, 4.4 s of 5 s; lint 0 warnings |
| `just integration` | 256 tests, 0 failed; 30.0 s, over its budget of 25 s, on a machine with other work (21.2 s in an earlier run) |
| `just perturb` (POL-002) | `all: pass` |
| `slice verify-vt 58` | exit 1: seven rows, each a keyword that is no longer in its file; no behaviour that still exists lost its test (F-22) |
| `slice conformance 58` | 16 undeclared, 0 undelivered, 122 conformant (F-20) |
| `doctrine validate` | clean |

## Reconciliation Brief

The exact rows are in `.doctrine/slice/058/evidence-reconcile.md`, each with the sentence as it is and what it must say. It was
made in PHASE-17 and corrected by this audit; rows from the audit are marked "(RV-329 F-n)". Work from that list, not from this
summary.

### Per-slice (direct edit)

- design.md § 2 rule 3, § 3 step 4, §§ 6, 8, 9: no display is forgotten (F-2). List, part 3, rows "Every display met is remembered".
- design.md § 3 "Displacing a cell", § 9: a layout enters a blank host whole; a host left blank gets the default rule (F-3). List, part 3.
- design.md § 3 step 5: the keyboard takes a pin or shown pad in sight when the base is empty and a display came or went; the order of
  use is not written, nor by a restart (F-1). List, part 3.
- design.md § 5 (F-18, F-19), § 8 "Dropped" (F-12), § 9's river row (F-17). List, part 3.
- design.md, not on the list; one sentence each:
  - § 6: a window opened through an embed while the embed's display is away belongs to the host, so it leaves the embed when the display returns (F-4).
  - § 5 Moves: a window in two contexts, sent to another display in one of them and then carried to the other, is in that context's layout on both displays (F-5).
  - § 3: a window placed by hand in a host's layout still belongs to its own display (DEC-531), so it goes to the end again at each docking, until a command names a display (F-7).
- design.md, the other rows of the list's parts 2 and 3: the user's earlier rulings and the logged decisions.
- Selectors: `doctrine slice selector add 58 --intent design-target` for the undeclared paths that `slice conformance 58` prints, each
  explained in the finding F-20. The stale two are removed already.
- The plan's PHASE-12/EX-12 asks for the guards that F-13 cut. Plan criteria are not edited: it is superseded by F-13, and this line is the record.
- Seven keyword rows of `slice verify-vt 58` fail (F-22). They are plan criteria too, so they stay as written. To waive them is the user's act: ask before `/close` if it wants the verb green.
- commitment-ledger.toml: done. Eleven variances, phase "audit"; seven of them retire a commitment.

### Governance/spec (REV)

By the list's part 1: ADR-005 and the other ADRs; PRD-001 with REQ-008 and REQ-018 to active; PRD-002's glossary; SPEC-001 to
SPEC-006, SPEC-009, SPEC-010. From this audit:
- SPEC-003: responsibilities, Contexts, Attach (an addition), Window claims, Focus (`detach-minimised`; the keyboard after a display goes or comes) (F-1, F-18).
- SPEC-005 § Commands: `detach-minimised` (F-18).
- REQ-052: its criterion on focus is false; the cell is missing (F-18).
- SPEC-003, limits: the list's part 4, and F-4, F-5, F-7 above. In part 4 the line on the user's `commands.lisp` is done: leave it out.

### Decisions and backlog (a dated line in each; a REV cannot target a decision)

- DEC-335, DEC-345 (F-18). DEC-522: it holds for a window minimised on the display used last too, so another display that has it open does
  not show it until that one is focused (F-6).
- The others of the list: DEC-093 superseded; ASM-004 ended; IMP-102 and IMP-004 resolved.
- CHR-063 stays open. New, older than the slice or not its fault: ISS-102, ISS-103, ISS-104, CHR-065.

## Reconciliation Outcome

Every item of the brief is resolved, 2027-01-02. The user approved the design edits, REV-074, the two statuses, the
record changes and the waiver together (reply "y").

### Direct edits applied

- design.md: the rows of the list's parts 2 and 3 (F-1, F-2, F-3, F-12, F-17, F-18, F-19), a sentence each for F-4, F-5
  and F-7, and the Code impact table. They were committed before the user saw them, and approved with the rest.
- Eleven selectors added (F-20). `slice conformance 58` then listed none undelivered, and as undeclared only IMP-277's files,
  the notes and the plan.
- The locked design run was not touched, and `design adopt` was not run.

### REVs completed

- REV-074 (`reconcile-sl-058`): done. ADR-003 to 005, PRD-001, PRD-002, SPEC-001 to 006, 009 and 010, REQ-006, 014, 017,
  018, 039, 048 to 055 and 074 (F-1, F-3 to F-5, F-7, F-12, F-18, and the list's parts 1 and 4). REQ-008 and REQ-018 are
  active, with coverage recorded as an agent's attestation. SPEC-003 has a new chapter, Monitors.

### Decisions, and other records

- 34 decisions and CPT-001 have a dated amendment; REV-074's narrative lists them (F-6, F-18, and the list). DEC-525
  supersedes DEC-093.
- ASM-004 is invalidated. IMP-004 and IMP-102 are resolved. RFC-003 § 2.8 says that it is answered, and the memory on clip
  boxes no longer calls IMP-102 open.

### Waived and left open

- F-22: the seven keyword rows of `slice verify-vt 58` are waived by the user, by their flags in plan.toml. The criteria
  are as written. PHASE-12/EX-12 is superseded by F-13, as the brief says.
- F-3: what a blank layout that was host does with its rule is the audit's choice. The user was told again with this
  approval and has not ruled on it. SPEC-003 lists it as a limit.
- CHR-063, CHR-065, IMP-276, IMP-277 and ISS-102 to ISS-104 stay open.
- No code changed, so no suite was run.
