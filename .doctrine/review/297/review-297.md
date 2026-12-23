# Review RV-297 — reconciliation of SL-050

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

<!-- Pre-reading + lines of attack: what this review is probing, the invariants
     it must hold the subject to, and where the bodies are likely buried. Seeded
     at `review new`; the reviewer fills it before raising findings. -->

Conformance audit of SL-050 (the picker's rows kind) at main 2f2e50c6, read
from jj workspace `.worktrees/sl-050`. Not a dispatched slice; no candidate
branch.

Lines of attack:

- Design sec-2/sec-3 against `lib/flow.luau` and the rows wiring in
  `pick.luau`: one input seam, busy/finished guards, tickets and `opens`,
  close, start failures, refresh, two-callback replies, list growth.
- The legacy kinds (EX-4 "behave as before") against PHASE-04's changes to
  `render`/`pendingId`, `finishRename` and `runAll`.
- Post-lock drift: DEC-454 edits to design sec-3/4/6, the design-run
  snapshot, the commitment ledger, sec-7 and the slice selectors.
- Implementation clarifications that design does not yet say (PHASE-01 D1,
  PHASE-03 D1-D5, the autonomy log's "flag for audit" lines).
- Evidence: `slice conformance`, `slice verify-vt`, `just gate`, the VT-2
  negative control (RV-288 F-9), the VA/VH records in notes.md.
- Config (sec-5) read against `~/.config/orrery`.

Invariants held: EX-5 (no change under `src/` or `t/`); DEC-388 (decisions in
leaf `lib/` modules, panel by hand); POL-001, POL-002; STD-002, STD-004.

Evidence gathered this pass: `nix develop -c just gate` green at 2f2e50c6
(30,677 checks; Luau flow 45, rank 5, request 28, rows 56; lint 0 warnings).
`slice verify-vt 050` all PASS. VT-2 negative control rerun in a scratch copy:
a `Rows.reply` that only decodes fails rows_test 4 and flow_test 3. A pi
(deepseek-flash) first pass over the seam; each of its claims was checked
against the code before it was raised here.

