# Review RV-279 — reconciliation of SL-046

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of the landed trunk (source at 69a12ea8, the default checkout), by
a session that did not write the code. No independent review of the source had been
made, so the handover's claims are tested here, not repeated. Lines of attack:

- the source diff against `design.md` and DEC-413 (the behaviour table for move and join)
- the closing suites, run again
- the design's invariants on random trees wider than the slice's own tests
- the deliberate breakages ("controls") of PHASE-05 to PHASE-07 on the final code
- which tests of the old suite fail on the new source, against the edits made to them
- choices the implementation made alone; files outside the declared selectors
- what governance still says

## Synthesis

**The slice does what its design and DEC-413 say.** No finding is a blocker, and no
defect was found in what the slice added.

A move and a join run through one function, `tree-travel` in
`src/model/direction.lisp`. They differ in one call, to `pass-sibling` or
`join-sibling`. For example, a joining b in `a b | m | c d` (a master-stack, m the
master) gives `[b a] | m | c d`: `shared-container` stacks the two, `slots-merged` puts
the stack in the earlier slot, and `master-stack-refit` lowers `:left-max` to 1 so that c
and d stay on the right. `joining-and-leaving-puts-every-window-back-in-its-column` and
`a-join-in-a-side-column-moves-no-other-window` bear on it.

| Evidence, 2026-12-22 | Result |
|---|---|
| gate, integration, whole perturbed run | green: 28 769 unit checks, 1318 integration checks, 0 lint warnings, `all: pass` |
| `verify-vt` | every criterion passes |
| random single-window edits, nested, with bars and embeds | 640 560: no error, no lost leaf, no move that enters a container, no uninvolved window changing column within its master-stack |
| random edits of several windows | 105 464: five cases of a window changing column, all F-7 |
| controls of PHASE-05 to 07 | 49 caught; 4 no longer match the final code |
| three controls written here, for two of those four and for "P is not the root" | caught |
| the old suite on the new source | 49 tests fail; each was edited, replaced, or reads a table that was |
| the eight join keys | resolve to their commands in the default keymap |

The two unmatched controls not rewritten have a counterpart in PHASE-06's set (no refit,
weight in the slot). After the docstring commit b24f8977, unit tests, Luau tests and lint were
run again and are green; integration and the perturbed run were not repeated.

**Not done.** The nested-river run was not repeated: its 60 of 60 is the implementation
run's claim. The controls of PHASE-01 to PHASE-04 were not run again. No key was pressed.

**Risks that stand**

- Embeds inside tabs or an overlay can count as minimised (F-7, ISS-068).
- A run with the master in it can still move other windows inside its own master-stack
  (ISS-064) or when it is floated (ISS-067). Both are older than the slice.
- Restart format 12: an older build refuses the file and starts fresh.

**Tradeoffs accepted.** Once `:left-max` has become `:all`, new windows go left until the
count changes (DEC-413 detail 5). A kept run carries its old container's params unseen
until its rule changes back, as a floated run does (F-4).

Evidence scripts: `.doctrine/state/sl-046/evidence/audit/` (gitignored).

## Reconciliation Brief

### Per-slice (direct edit)

- **Selectors (F-3).** `doctrine slice selector add 46 --intent design-target
  src/model/side.lisp src/wm/drag.lisp t/fixtures/drops.lisp t/fixtures/rules.lisp`. This is
  the change that clears conformance. Mirror it in `design.md` § Code impact, with
  `item-leaves` in the `tree.lisp` row. `notes.md` needs no selector.
- **`design.md` § Master-stack keeps the other windows in place (F-4).** Add: when the
  master's container is left empty, the window that left it is the master and the left
  count shown stays. A `refit` handler is called with `:exit` and must accept keys.
- **`design.md` § Several windows at once (F-4).** Say that every kept run takes its old
  container's params, and give the example of a run whose stack merges into the container above.
- **`design.md` § Shipped tests that change (F-4).** Add the two restart-state tests, and the
  changed result of `l | m | [r1 r2]`, m joining right: `l | [r1 m r2]`.

### Governance/spec (REV)

F-5:

- **SPEC-002** § Rule handlers: `overlay` has a step handler that answers nil; the default
  policy is `:last`; a rule with no axis and `tabbed` across its bar place a newcomer after the
  most recent open child; `cross-rule`; the `refit` contract. § `master-stack`: entry is first
  from every side, the master swaps with the most recent window, and `:left-max` follows an
  edit. The `run-h` row: `:column-rule`. § Tree edits: `tree-join`, `tree-move`,
  `travel-selection`. § Insertion and grouping: the column rule. § Directional movement: a move
  passes, a join enters or stacks, `overlay` is left on every side. § Verification: the
  handler-fallback line. The text on the entry policy: it governs join.
- **SPEC-004** § Format: 12, formats 8 to 12 read, the history of 11 and 12, and a param that
  holds a saved rule.
- **SPEC-005**: exports `join`, `join-left`, `join-right`, `join-up`, `join-down`,
  `*column-rule*`, `rule-traits-cross-rule`; the policies table; what `*entry-policy*` governs.
- **REQ-014** criterion 3: a move passes a neighbouring container; add join. Criterion 7 limits
  the wrap to a root with an axis, which DEC-175 as revised no longer does: older drift, and
  overlay's change makes it matter.
- **REQ-035** criterion 5: `tree-move` passes what a step names; `tree-join` asks what it is.

F-6, a dated note in each, pointing to the later ruling:

- **DEC-024** (DEC-400, 401, 403, 404), **DEC-026** (DEC-410, 411), **DEC-030** (DEC-412),
  **DEC-175** (join wraps as move does), **DEC-221** (DEC-410), **DEC-392** (DEC-400).

Settle with them: ISS-036, ISS-060, IMP-162.

## Reconciliation Outcome

The user approved all of it on 2026-12-22 (reply "yes").

### Direct edits applied
- Selectors: `side.lisp`, `drag.lisp`, `drops.lisp` and `rules.lisp` are design targets (F-3).
- `design.md` § Code impact: those four files and `item-leaves` (F-3).
- `design.md` § Master-stack keeps the other windows in place, § Several windows at
  once and § Shipped tests that change: the results the design was silent on (F-4).

### REVs completed
- REV-051 (`reconcile-sl-046`): done. SPEC-002, SPEC-004, SPEC-005, REQ-014 and REQ-035
  amended (F-5). Beyond the brief: REQ-014 criterion 6 names join, SPEC-004 shows the saved
  form of an embed, and SPEC-005 names the functions `move` and `join`, not the four
  join commands, which it leaves to the command table.
- Dated notes in DEC-024, DEC-026, DEC-030, DEC-175, DEC-221 and DEC-392 (F-6), which a
  revision's rows cannot name.

### Settled
- ISS-036 and ISS-060: resolved, fixed. IMP-162: resolved, done.

### No write needed
- F-1, F-2: fixed during the audit. F-7: follow-up, ISS-068. F-8, F-9: aligned.
