# Review RV-265 — reconciliation of SL-042

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-042 after all nine phases completed (PHASE-07's VH-1
confirmed by the user 2026-12-19). Surface reviewed: the main checkout at
`41125f98` (SL-042 work landed on main; no dispatch, no candidate branch).

Lines of attack:

- Code against design.md, section by section: query fields (`windows`,
  `contexts`, `tree`), encoding (`:number`, `:params`, null `:symbol`), the
  `plan` query and `display-plan`/`zoomed-plan`, the held branch of
  `attach-window`, the plugin (manifest, request merge, leaf modules, rows,
  views, `preview`), packaging and docs.
- Every "Key tests" bullet and every Luau key case has a test.
- No `::` reach in `contrib/`; no orrery code depends on noctalia (DEC-223,
  REQ-047).
- `slice conformance`: every undeclared and undelivered path traced to its
  commit and phase.
- Commitment ledger: weak and deferred verdicts; deferred items are the
  reconcile brief.
- Autonomy-log decisions in notes.md flagged "for audit".
- Gate: `nix develop -c just gate` and `doctrine check gate`.

Evidence: two pi `judgement` read passes (Lisp; Luau/packaging), each claim
spot-checked by the auditor against the source; gate logs from this session.

## Synthesis

**Closure story.** SL-042 delivers what its design states. Two independent
read passes, spot-checked against the source, matched every claim in
§ Query fields, § Encoding, § The `plan` query, § Attach, § The plugin and
§ Packaging. Every "Key tests" bullet and every Luau key case has a named
test. `rg '::' contrib/` is empty, and `src/` gained no reach and no
noctalia dependency. Gate on the host (this session): `nix develop -c just
gate`: 23698 checks, 0 failed; Luau 61 passed; lint 0 warnings. `doctrine check gate`
in the dev shell is the same. PHASE-07 recorded `just perturb` green and the
user's live VH-1 (2026-12-19).

**What diverged, and why that is acceptable.** No code defect of substance.
The design is incomplete in three places, and reconcile corrects each:
- PHASE-01 kept DEC-304's event/query window parity and so extended the event
  stream and restart snapshot (F-1).
- The test files moved to the gate suite (F-2).
- Two Luau contracts were forced by Luau and by the leaf-module rule (F-4).
Two registry and naming slips were fixed during the audit (F-3, F-7).

**Standing risks.**
- A window's reported size is 0 after an orrery restart until the window
  resizes, so its preview is not cropped (F-6, ISS-057).
- The event window's size can lag a resize, because a resize alone sends no
  event (F-1).
- The `pick.luau` wiring is covered only by hand checks and a gitignored stub
  harness (F-9).
- DEC-388's accepted fixture drift between Lisp replies and Luau literals
  remains; VA-2 found no drift at PHASE-06.

**Tradeoffs accepted.**
- A preview of a hidden-floats context stacks its floats in stored order
  (F-5).
- A bad `prompt` in a request falls back to the default (F-8).

**Route for a human reader.** Picker key → `noctalia msg panel-open` →
`pick.luau` → `orrery --json windows|contexts|tree` (src/commands/queries.lisp)
and `preview box` → `orrery --json plan` → `display-plan` (src/wm/wm.lisp) =
`fresh-plan` through `zoomed-plan` (src/wm/cell.lisp), which `replan` shares.
Behaviour to know: `plan` serves what `arrange` would draw now, zoom included
(`plan-serves-a-fullscreen-window-as-drawn`, t/control.lisp). Its negative
control fails when `plan` uses `fresh-plan` alone.

## Reconciliation Brief

### Per-slice (direct edit)
- design.md § Query fields (`windows` and `orphans`) and § Code impact: the
  event stream's window object carries `identifier`, `width` and `height`,
  as DEC-304's parity rule requires. A resize alone sends no event. Add the
  code-impact rows for src/model/events.lisp, src/model/restart-state.lisp
  and src/wm/restore.lisp (F-1).
- Selector registry (load-bearing for conformance): `doctrine slice selector
  rm` t/control-headless.lisp. `doctrine slice selector add` (design-target)
  for src/model/events.lisp, src/model/restart-state.lisp, src/wm/restore.lisp,
  t/events.lisp, t/fixtures/events.lisp, t/fixtures/restart-state.lisp,
  t/context.lisp and t/pads.lisp. Mirror in design.md § Code impact: the test
  row names t/control.lisp, t/commands.lisp, t/context.lisp, t/pads.lisp and
  the fixtures, and drops "the shipped query tests are in
  t/control-headless.lisp" (F-2).
- design.md § Pure modules: `rows.params` lists keys alphabetically (a
  decoded object keeps no order); `ctx` also carries `hidden`, the panel's
  `tree.hiddenByMinimised` (F-4).
- design.md § Shape: while the floats tier is hidden, its floats are served
  in the floating list's stored order. That order may differ from the order
  they show in once the tier is shown (F-5).

### Governance/spec (REV)
- SPEC-001 (control interface): the new fields on `windows`/`orphans`
  (`identifier`, `width`, `height`), `contexts` (`recency`) and `tree` (eight
  fields); the `plan` query; the `:params` encoding with nil as `[]`; the
  event window's `identifier`/`width`/`height` (F-1; commitment C-242).
- DEC-096: amended by DEC-380 for the held-window case (C-102, C-243).
- REQ-007: an acceptance criterion for attaching a held window (C-102, C-244).
- DEC-117: its note that `focus-window` is deferred is stale; IMP-065
  shipped it (C-245).
- IMP-146, IMP-148: fulfilled; set status (C-246). IMP-139 and IMP-147: check
  what SL-042 fulfils of each.

Note for reconcile: the REV ids REV-046 and RV-262 are taken in another
workspace; do not reuse them.
