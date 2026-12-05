# Review RV-044 — reconciliation of SL-009

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of SL-009 (stable ids) after PHASE-01..04, reviewed on the
primary working copy (jj, main worktree; no dispatch candidate). Code commits
b7f57120, 4709729a, 67dd9dda, eaed30c4.

Lines of attack:

- **Design conformance.** The source diff against design.md (locked, run rev
  45): the id slot and `rebuild-container` keeping it; `stamp-ids` pure and
  `eq`-preserving; `find-container`; the cell holding its minter and stamping
  at `make-cell` and `edit-tree` only; the WM owning one minter; window ids at
  `announce-window`; the bar key from the container id; the raise following
  the desired list; `render` computing the desired list once.
- **Invariants held.** `edit-tree` and `make-cell` are the only tree writers;
  no L1 edit calls a minter; `announce-window` is the only adder to
  `wm-windows`; nothing in src/ reads `window-id`; the exclusions of
  PHASE-04/EX-13 hold.
- **Mechanical evidence.** `slice conformance`, `slice verify-vt`, the gates
  (`just test`, `just lint`, `just integration`, `just style-independence`,
  `doctrine check gate`).
- **Ledger and governance.** commitment-ledger variances; the design's
  "Governance to revise at reconcile" table; follow-ups the design names.
- **Carried items** from the run notes: VT-6 keyword variance, C-108, RSK-011,
  the orphan runtime sheet.

## Synthesis

**Closure story.** SL-009 delivered what the locked design asked for, in four
phases, with every gate green at audit time on the primary working copy
(parent 4a17de7d): `just test` 3553 checks, 0 failures; `just lint` 0 warnings
(POL-001); `just integration` 444 checks, 0 failures; `just
style-independence` pass (POL-002); `doctrine check gate` green. verify-vt: 20
of 21 VTs pass; VT-6 is a keyword variance (F-3). Conformance: 20 paths
conformant, 0 undeclared, 1 stale undelivered selector (F-2). PHASE-04/EX-12
passed by the human's live look (VH-1, 2026-12-05).

The source diff was read against the design, not only through the phase
VAs. It holds the design's invariants: `rebuild-container` keeps the id and
returns its argument when nothing differs, so a no-op edit stays `eq` through
`stamp-ids`; `edit-tree` and `make-cell` are the only writers of the cell's
tree (`cell-%tree` is set in `edit-tree` alone); no L1 edit calls a minter, and
only `rebuild-container`, `stamp-ids` and `find-container` read
`container-id` outside chrome; `announce-window` is the only adder to
`wm-windows`; `bar-key` refuses nil; `raise-screen-chrome` follows the desired
list with no sort; `render` computes the desired list once. The production WM
(`connect`, src/session/session.lisp) gets the random minter from the slot
initform and its default cell from `initialize-instance :after`.

**Standing risks.**
- RSK-011 / F-5: a selection kept by `eq` across a stamping `edit-tree` goes
  stale if the edit makes a container. Latent; remedy is IMP-058.
- The one-occurrence contract on `edit-tree` results is documented, not
  checked (DEC-084). A hand-written edit function that duplicates a container
  would make two bars share a key.
- Bar-surface churn is bounded per state change, not per unit time (DEC-088,
  accepted by the user).

**Tradeoffs consciously accepted.** VT-6 stays a recorded FAIL rather than a
gamed keyword (F-3). `make-minter` holds mutable state in L1 (accepted with
the design; a closure, not a global).

## Reconciliation Brief

### Per-slice (direct edit)
- F-2 — `doctrine slice selector rm 9 t/layers.lisp` (load-bearing: what
  conformance reads). Mirror: design.md § Code impact (line "added to the
  export tests in `t/layers.lisp` where those pin the list") — say no pin
  lists a changed package, so the file needed no edit.
- F-4 — design.md § Verification → Helpers: the two ordinal-named tests were in
  `t/chrome.lisp` only; drop `t/properties.lisp`.
- F-6 — slice-009.md § Follow-Ups: list IMP-058, IMP-059, IMP-060 and RSK-011.

### Governance/spec (REV)
- F-1 — ADR-004 §1: the container shape gains the id → REV modify.
- F-1 — ADR-004 §6: "not an identity across plans" holds for the container
  entry; the container's id is an identity across edits → REV modify.
- F-1 — SPEC-002: container shape; the tree-edit table gains keep / mint /
  drop; the minter and stamping at the cell; remove the line that says a
  separate identity is needed → REV modify.
- F-1 — DEC-042: superseded in part by DEC-088 (the key is the container id;
  the raise follows the desired list; the ordinal pool is gone) → supersede
  or amend.
- F-1 — DEC-064: note that its alternative B (a stable container id) is now
  available → amend.
- F-1 — IMP-029: fulfilled by SL-009 → resolve (done).

## Reconciliation Outcome

User agreement: reply "agreed" (2026-12-05) to the drafted passages, the
SPEC-001 extension included.

### Direct edits applied
- Selector registry: `doctrine slice selector rm 9 t/layers.lisp`;
  conformance now 20 conformant, 0 undeclared, 0 undelivered (F-2).
- design.md § Verification → Policy: `t/layers.lisp` needs no edit (F-2
  mirror).
- design.md § Verification → Helpers: the ordinal-named tests were in
  `t/chrome.lisp` only (F-4).
- slice-009.md § Follow-Ups: IMP-058 / RSK-011, IMP-059, IMP-060; the done
  reconcile bullet removed (F-6).

### REVs completed
- REV-010 (`reconcile-sl-009`): done — ADR-004 §1 and §6, SPEC-002 (tree
  shape, container ids, plan identity line, source boundaries), SPEC-001 (the
  cell's minter and stamping). Covers F-1. Rationale in revision-010.md.

### Knowledge and backlog (outside the REV)
- DEC-042: dated note, superseded in part by DEC-088 (F-1).
- DEC-064: dated note, alternative B now available; IMP-058 (F-1).
- IMP-029: resolved (done), fulfilled by SL-009 (F-1).

### Withdrawn / tolerated / follow-up
- F-3: tolerated — VT-6 keyword variance; rationale in the disposition.
- F-5: follow-up — RSK-011 and IMP-058.
- F-6, F-7: fixed during audit.

Reconcile pass complete — handoff to /close.
