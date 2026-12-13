# Review RV-147 — reconciliation of SL-029

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Mode: conformance. Subject: SL-029 as implemented in the `sl-029` jj workspace,
`b1e47324..ed372442` (14/14 phases; source delta `d7531964..bba3a91d` plus the
per-phase rows). Not a dispatched slice: reviewed in place, no candidate branch.

Lines of attack:

1. Path conformance (`doctrine slice conformance 29`): 3 undeclared
   (`src/model/{drag,neighbour,selection}.lisp`), 1 undelivered (`src/wm/mode.lisp`).
2. Design vs code, section by section: contexts outside the sequence, the display
   and its tiers, zoom, consumers, focus, commands, save/restore. Each claim the
   design makes about a named function is checked against the code.
3. Items the implementation run deferred to audit/reconcile (notes § Autonomy
   log): RV-130 F-4 (render hides what no tier places), RV-133 F-8 (stale
   occurrence kept), design.md:363 (selection's cell is `focused-cell`), RV-137 F-2
   (outlines raised above a fullscreen tier), RV-142 F-8/F-9/F-10 (refactoring
   candidates that reshape design-named functions).
4. The design's § Governance table: each record it says reconcile must change.
5. Gate, `just perturb` (POL-002), zero-warning lint (POL-001); STD-001/002/003 on
   the new tests.
6. Open human check: PHASE-11 VH-1 (the user's own pin/unpin run).

Invariants held: ADR-002 (WM thread owns state), ADR-003 (pure decisions in
`src/model`, thin appliers), ADR-004/005 (stored trees, derived plans; contexts ×
outputs). The display is composed when read and never stored.

Legwork delegated to quotient pi (`judgement` lanes); every finding raised here
was checked by the auditor against the code.

## Synthesis

**Closure story.** SL-029 delivers what its design promised. Every section of
design.md (§ Contexts outside the sequence through § Save and restore) was
checked claim by claim against the code, in three read-only pi lanes, and each
divergence was confirmed by reading. No behaviour contradicts the locked
design's intent. The divergences fall into three groups:

- **The design text lags the code** (F-2 to F-6). Each case is a deliberate
  execution decision recorded in the autonomy log: render hides what no plan
  places, a stale history occurrence stays, the selection outline belongs to
  `focused-cell`, `focused-cell` falls back to the presented cell without a
  seat, and `cell-tiers` is the one source of tier membership. Reconcile rewords
  the design. The commitment ledger now carries these as execution variances
  (F-11).
- **Bookkeeping** (F-1, F-11, F-12). The selector registry misses three files
  PHASE-06/07 touched and declares one never touched. The governance writes the
  design planned for reconcile are still due.
- **Structure the run deferred here** (F-8, F-9, F-10, from checkpoint 3's
  RV-142). F-8 and F-10 landed at audit. For F-9, removing the NIL-WM branches
  failed 251 tests: the branches are the pre-slice WM-free contract of seat
  history, so it is tolerated with that evidence. After the fixes: gate
  14500/14500, lint 0.

Evidence: `just gate` 14494/14494 and lint 0 warnings (POL-001; the
`COMMON-LISP:WARNING` lines in the log are vendored Wayland-binding
redefinitions, outside orrery's code). `doctrine check gate` is green.
`just perturb` reports `all: pass` (POL-002). `doctrine slice verify-vt 29`
passes every VT except PHASE-13 VT-2, which the plan waives. The commitment
ledger has 410 commitments: 336 proportionate, 21 deferred (premises, plus the
governance rows that F-12 carries), and the rest retired by plan variances.
Integration (1112/1112) and the REQ-023 timing with a pin (p95 1.4-2.1 ms
against 50 ms) come from the run's own final pass (notes.md, seat summary).
The audit did not rerun them.

**Standing risks.**

- F-7: a base selection outline can show above a fullscreen pin. It is
  reachable only with the keyboard in the base and a live selection under a
  fullscreen pin. It is owned by IMP-128's fullscreen half.
- F-13: PHASE-11 VH-1, the user's own pin/unpin run, is open. Nothing in the
  user's live session has exercised the feature yet. Stable (`2bc2b573`) does
  not contain SL-029.
- PHASE-08 format 3: the user's saved state resets once on the first start
  after landing (DEC-194). This is expected, but it is a visible effect of
  landing.
- Structs change layout. A running image cannot be reloaded across this slice,
  so a restart is needed.

**Tradeoffs accepted.** The per-phase reviews tolerated items with recorded
rationale (RV-127 F-7: O(windows × floats) layer reads; RV-134 F-4: no
per-arrange ownership cache; RV-138 and RV-143 to RV-146 tolerances). The audit
re-read the autonomy log's tolerated lines and found none that hides a design
contradiction. The ones that did were deferred here and appear above.

**Pi lanes.** Three `judgement` runs, $0.20 in all. Of 2 + 1 + 6 candidate
divergences, one was rejected on reading: the L1 claim that no test runs a swap
drag over a two-tier display. `t/drag-session.lisp:1105` does, and counts the
grabbed outline exactly.

## Reconciliation Brief

### Per-slice (direct edit)

- **Selector registry (F-1), load-bearing:** `doctrine slice selector add 29`
  design-target `src/model/drag.lisp`, `src/model/neighbour.lisp`,
  `src/model/selection.lisp`; `doctrine slice selector rm 29`
  `src/wm/mode.lisp`. Mirror in design.md § Code: add rows for neighbour.lisp
  and selection.lisp (PHASE-07: stepping passes over covered windows,
  `bar-destination`, a folded bar standing for its active window), and change
  the seat row to `src/wm/seat.lisp` only.
- design.md:373 (F-2): "...then hide every window of the given windows that no
  tier's plan places." design.md:465: "a window no tier's plan places is
  hidden; one any tier's plan places is not."
- design.md:537-540 (F-3): add "A window no cell holds any more is a stale
  occurrence and stays, as it does today."
- design.md:363 (F-4): "...a tier is given the focus only when it holds the
  focused window, the selection outline only when it is the tiles tier of
  `focused-cell` (a selection applies only under the focus it was made in,
  DEC-083; revisit with IDE-028), and the swap drag only when it is the tiles
  tier of the drag's cell."
- design.md:665 (F-5): "`focused-cell`, new: the second value of
  `keyboard-focus`, else the presented cell when there is no seat."
- design.md:384-385 (F-6): "`cell-tiers` answers the windows each of a cell's
  tiers holds, and composition, the zoom and `showing-cell` (through
  `held-windows`) all read it."
- design.md:364 (F-7): append "(the outlines are raised above a fullscreen tier
  too; IMP-128 owns the fix)".

### Code (landed at audit; not a reconcile surface)

- F-8: `drawn-tiers` (src/model/display.lisp, pure, exported, 4 tests) is
  `tier-chrome`'s fullscreen cover. `drag-start-site` keeps its own different
  rule (any shown cell fullscreen).
- F-10: `switch-occurrences` moved to src/wm/seat.lisp and exported.
- F-9: tolerated, not changed. The NIL-WM branches are the WM-free seam for
  251 unit tests (see the finding).
- Optional at reconcile: design.md § Code's `src/model/display.lisp` row may
  name `drawn-tiers`.

### Governance/spec (REV)

From design.md § Governance (F-12):

- DEC-115: "a click focuses its window in the current cell" → "in the cell that
  shows it" → REV modify.
- DEC-252: note that DEC-265 narrows which operations accept an overlay → REV
  modify (relation/note).
- DEC-256: DEC-267 amends it, and DEC-270 amends DEC-267 → REV modify.
- DEC-259: refined by DEC-271, which DEC-272/DEC-273 refine; drop its "a plan's
  zoom is one pair" consequence → REV modify.
- DEC-182: its note that `show-zoom` hides floats under a fullscreen tile now
  holds for fullscreen only → REV modify.
- PRD-001: pinned windows join its list of how a window stays reachable → REV
  modify.
- PRD-002: glossary gains *tier*: a cell and one of its layers (QUE-015,
  DEC-270) → REV modify.
- SPEC-001: its account of cells and focus assumes one shown cell; describe
  shown cells, tiers and the active cell → REV modify.

Backlog (status, not REV):

- IMP-128: maximised half done (DEC-271); fullscreen half stays open, now with
  F-7's note. Keep it open and update its "what is true today".
- CHR-032: closed by PHASE-07's command audit → `backlog edit --status resolved
  --resolution done`.
- IMP-114 (origin): its pinned-layer half is delivered and the pad slot is
  SL-030's. Review its status.
- REQ-017 (concerns): review whether pins advance it.

## Reconciliation Outcome

Reconciled 2026-12-14. The user agreed the proposal and added two items outside
the brief (PRD-002 *current context*, PRD-001 OQ-10).

### Direct edits applied
- Selector registry (F-1): added `src/model/drag.lisp`, `src/model/neighbour.lisp`,
  `src/model/selection.lisp` (design-target); removed `src/wm/mode.lisp`.
  `doctrine slice conformance 29`: 0 undeclared, 0 undelivered, 49 conformant.
- design.md § Code mirrors it: rows for `selection.lisp` (`sibling-step` passes
  over unowned siblings) and `neighbour.lisp` (`bar-destination`); seat row is
  `src/wm/seat.lisp` only, naming `switch-occurrences` (F-10); the display.lisp
  row names `drawn-tiers` (F-8).
- design.md F-2 (render-operations prose; WM tests list), F-3 (stale
  occurrence), F-4 (selection outline under `focused-cell`, DEC-083, IDE-028),
  F-5 (`focused-cell` fallback), F-6 (`cell-tiers`, `held-windows`), F-7
  (outlines above fullscreen, IMP-128): the brief's text, as given.
- Decision notes, dated 2026-12-14 (F-12, outside the REV as REV-030 did):
  DEC-115, DEC-252, DEC-256, DEC-259, DEC-182.

### REVs completed
- REV-031 (`reconcile-sl-029`): done. SPEC-001 gains § Shown cells, tiers and
  the active cell; manage step 4 and § Render sequence describe tiers. PRD-001's
  reachability invariant names pinned windows; OQ-10 resolved (DEC-252). PRD-002
  redefines *current context* and adds *pinned context*, *tier*, *active cell*.
  Covers F-12 and the user's two additions. `doctrine spec validate` clean.

### Backlog
- CHR-032: resolved (done); note cites design § Commands and notes.md.
- IMP-128: stays open; "What is true today" rewritten (maximised done,
  fullscreen open, F-7's note kept).
- IMP-114: stays `started`; note records the pinned half delivered, pad slot to
  SL-030.
- REQ-017: no change. Pins share the non-sequence context a scratchpad will use,
  but none of its acceptance criteria (toggle, spawn, show in any context) is
  met; it stays `pending` for SL-030.

### Withdrawn / tolerated
- F-9: tolerated (the NIL-WM branches are the WM-free seam for 251 tests).
- F-8, F-10: code landed at audit; F-11 in the commitment ledger; F-13 VH-1 passed.

Reconcile pass complete — handoff to /close.
