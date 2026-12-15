# Review RV-199 — reconciliation of SL-033

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Subject: SL-033 as implemented, source `78469e22..b8293233`, doctrine
tip `e9d11fa3`, 9 of 9 phases. Not a dispatched slice. The auditor was the seat of the
implementation run and wrote none of the source; both roles are driven by `--as`.

**Surface.** A clean jj workspace at `e9d11fa3` (`.worktrees/sl033-audit`). Every gate of the
run compiled the user's uncommitted `src/commands/commands.lisp` in; these do not.

Lines of attack:

1. Design against code, commitment by commitment (214 rows), and the stream's documentation
   against the code.
2. The departures the run declared, above all who `focus` says has the keyboard
   (design § The keyboard; notes § For audit).
3. Path conformance: six undeclared paths.
4. The commitment ledger: no variance from execution.
5. Findings closed over the verifier's objection: RV-186 F-9, RV-195 F-1.
6. Gate, integration and the default-perturbation run (POL-001, POL-002) on the clean tree.
7. What the design names for reconcile, and the open live check (PHASE-09 VH-1).

Invariants held: ADR-002 and REQ-027 (subscriber threads read immutable snapshots only),
ADR-003 (decisions in L1), DEC-196 and QUE-010 (a state subscriber returns at once, does no
I/O and no nonlocal exit).

Legwork went to quotient pi (`judgement`, six runs, about $0.62; three stopped at a ceiling and
were continued or narrowed). The auditor read every changed source file against the design, and
checked each worker's claim before accepting or rejecting it.

## Synthesis

**Closure story.** SL-033 delivers what its design promised: a program subscribes on the control
socket and gets a snapshot, then a line for each change. All 214 commitments were checked against
the final code. The code meets them but where F-1 and F-2 say; seven are the governance changes
of F-6, and one is the user's check (F-7). Of eight findings none is a blocker and none asks for a
change of code in this slice. Five ask for text: the design, its selectors and its commitment ledger
(F-1 to F-5). F-6 is the governance the design left for now. F-8 is older than the slice.

**The one that matters is F-1.** A focus change travels so:

1. `send-focus` (`src/wm/seat.lisp`) compares orrery's wish with what it last sent, sends river a
   request if they differ, and records it in the seat's `requested-focus`.
2. At the end of the sequence, however it ends, `settle-keyboards` applies `keyboard-window-after`,
   a copy of river's `manageFinish`: lock first, then an exclusive layer surface, then the request,
   then a non-exclusive surface.
3. `state-snapshot` reads the result through `keyboard-fact`, and `publish-state` hands old and new
   to each subscriber's queue. The subscriber's thread turns them into a `focus` line.

Tests: `the-window-with-the-keyboard-after-a-sequence-is-rivers` (`t/layer-shell.lisp`) covers the
pure rule over every case; `the-keyboard-follows-layer-surfaces-and-the-lock` (`t/restore.lisp`)
covers it through manage sequences. Remaining risk: the rule copies a river function. A river that
changes `manageFinish` makes `focus` wrong with no test failing.

**Evidence**, on a clean workspace at `e9d11fa3`, so without the user's uncommitted edits:

| check | result |
|---|---|
| `just gate` | 17480 of 17480, lint 0 warnings (but see F-8) |
| `just integration` | 1199 of 1199, 92.0 s |
| `just perturb` | `all: pass` (POL-002) |
| `slice verify-vt 33` | 27 of 27 |
| `slice conformance 33` | 0 undelivered, 6 undeclared (F-4) |

Not repeated here: the loops under load and the negative controls. notes.md records them.

**The two verdicts over the verifier's objection hold.** RV-186 F-9: what DeepSeek still named, a
`locked` flag one sequence late when an earlier item unwinds, is in the design (§ The lock) and has
a test. RV-195 F-1: what is left needs an interrupt by hand within a few instructions, and costs one
descriptor.

**Claims rejected**, from the workers: attributes compared by order (the record is kept sorted by
key); an event name outside the table encoded without its facts (nothing makes one); no test of the
shipped limit of 16 (STD-001 forbids reading it); the queue dropping a client at its 1024th change
(the design says so); `current` not following ordinals (it is the context last used, by design).

**Standing risks**

- F-7: nobody has watched the stream in the live session. Whether a window gets the keys after an
  unlock (ISS-039) is unknown.
- ISS-041: the keyboard can stay with a window of another context. The stream says so truthfully;
  the defect is in what orrery sends river.
- ISS-043: a second SIGTERM can cut a stop short, for the saver's last write as for `stopping`
  (inference for the saver: `main` stops it in the same cleanup).
- The unit suite takes 8.7 s against an advisory 5 s (CHR-027); it was 6.2 s before the slice.

## Reconciliation Brief

F-1 and F-2 change what the design promises. The user agreed on 2026-12-16, asked in these terms:
change the SL-033 design to match the code on F-1 (`focus` names the window river last gave the
keyboard) and on F-2 (`stopping` can be missing when river ends). That is the basis for F-5's `intent`
variances. They have not been asked about the governance changes below.

### Per-slice (direct edit)

- **F-1**, `design.md`:
  - § New facts, the keyboard's row: the source is the seat's `keyboard-window`, the context of
    `keyboard-focus`, the seat's layer state, and `wm-locked-p`.
  - § The keyboard, the paragraph before the table: the window is the one river last gave the primary
    seat's keyboard. The context is the one whose cell `keyboard-focus` answers, unless the window
    is not the one orrery wants: then the first context that holds the window, or NIL.
  - The table's third row: "the window river last gave the keyboard is among the snapshot's windows".
    The paragraph after it: an empty focus names no window once river has been sent `clear_focus`
    (ISS-041 is the exception).
  - New paragraph, "Who river gave it to": the `requested-focus` and `keyboard-window` slots,
    `river-locked-p`, and the five steps of `keyboard-window-after` (notes.md § Checkpoint 1
    repairs, third pass). Cite RV-186 F-1, F-7, F-8, F-9.
  - § The lines: `focus`'s `context` is null without a seat, and also when no context holds the window.
- **F-2**, `design.md` § Stopping: after "`stopping` is still the last line", add that a second
  SIGTERM during `main`'s cleanup can cut the stop short, and the client then sees only the
  connection close (ISS-043).
- **F-3**, `design.md`: § The keyboard, Known limits: late at a lock; the second layer surface.
  § Changes that send no event: a container promoted to root (IMP-165).
- **F-4**, the selector registry is the load-bearing change:
  `doctrine slice selector add 33 --intent design-target src/model/tree.lisp src/session/session.lisp docs/architecture.md`
  (check the verb's own help for its argument order). Mirror: rows for the three, and for
  `docs/control-socket.md`, in `design.md` § Code. § Changes that send no event and § Stability say
  README documents the stream: it is `docs/control-socket.md`.
- **F-5**, `commitment-ledger.toml`: append `intent` variances for the rows on the keyboard's source
  and context (C-013, C-022, C-025, C-026, C-027) and on the unwinding stop (C-143), citing the user's
  assent; `realisation` variances for C-193 (three seat slots, not one) and C-033 and C-034 (more
  limits). Then re-stamp `[[extracted]]` for the sections edited.

### Governance/spec (REV)

All from F-6.

- **SPEC-001**
  - § Manage sequence: the cleanup settles each seat's keyboard (`settle-keyboards`), then publishes.
  - § Shutdown: the control socket's stop ends each subscriber with what is queued and `stopping`,
    within one join floor; main stops it last.
  - § Control interface: `subscribe` is a reserved wire name; the two new error names; one connection
    at a time for request and reply, and a thread and a bounded queue for each of at most 16
    subscribers; the vocabulary is `*event-table*`, documented in `docs/control-socket.md`, and
    provisional (DEC-304).
  - § Verification: `t/events.lisp`, `t/subscribers.lisp`, `t/events-headless.lisp`.
  - § Concerns, Thread ownership: add the change queues and the server's list of subscribers.
- **ADR-002** and **REQ-027**, third criterion: the same two shared objects. A queue carries
  immutable snapshots only.
- **SPEC-004**
  - § Saving: the snapshot also holds titles, app ids, the keyboard and the run; `snapshot-equal`
    decides a publish, `same-saved-state-p` a write; the saver's subscriber skips the rest.
  - § Concerns: the second subscriber exists.
- **SPEC-006**: the seat's `layer-focus`, `requested-focus` and `keyboard-window`, who writes each, and
  that the focus `send-focus` sends did not change.
- **PRD-001**: OQ-8 settled by DEC-304. **REQ-026**: the evidence is `t/events-headless.lisp` and
  `t/subscribers.lisp`. Its status waits for F-7, and its second criterion names a bar that shows the
  context from the feed: `docs/control-socket.md` has the command, and no bar uses it yet.

### Decisions (dated note; a REV refuses DEC targets)

- DEC-121: one connection at a time holds for request and reply only (DEC-303).
- DEC-109: `subscribe` exists; its stream has no `ok`; `unknown-event`, `too-many-subscribers`.

### No write needed

- F-7: the user's check; instructions in notes.md § For the user. F-8: ISS-040.

## Reconciliation Outcome

2026-12-16. Every item of the brief is written. The user agreed to F-1 and F-2 before the pass,
and to the rest in it ("yes, agree"), shown REV-038, the three decision notes and F-3 to F-5.

### Direct edits applied

- **F-1**, `design.md` § New facts, § The keyboard, § The lines, § Code: as the brief says. Also
  § Refinements of the decisions, where DEC-300's line still spoke of the focused window.
- **F-2**, `design.md` § Stopping: `stopping` can be missing (ISS-043).
- **F-3**, `design.md` § The keyboard and § Changes that send no event: the three limits.
- **F-4**: three selectors added, and mirrored in § Code with `docs/control-socket.md`. Conformance
  now names only the other session's three paths.
- **F-5**, `commitment-ledger.toml`: 12 variances and 12 new rows, C-215 to C-226; fingerprints
  re-stamped. Where an edit changed quoted text, the row is retired for a successor, as the ledger's
  reference requires. So C-193 is an `intent` variance, not the `realisation` the brief named.
  C-070, C-099 and C-205 are rows the brief did not name.

### REVs completed

- REV-038 (`reconcile-sl-033`): done. SPEC-001, SPEC-004, SPEC-006, ADR-002, REQ-027 and PRD-001
  (F-6). It holds each passage before and after. Beyond the brief: SPEC-006 § Concerns said that only
  drags read the lock.

### Decisions noted

- DEC-121 and DEC-109 (F-6). Beyond the brief: DEC-297, whose choice takes the window from
  `keyboard-focus` (F-1).

### Still open

- **F-7**: the user's live check is pending panopticon's integration (user, 2026-12-16). It is neither
  done nor waived. REQ-026 stays `pending`, and ISS-039 has no live result.
- **F-8**: ISS-040, outside the slice.
