# Notes SL-016: Floating core: per-window fractional boxes above the tiles, published in the plan

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · closed (RV-075 audited, REV-021 reconciled) · e599a6be

### Produced

- PHASE-01..09 completed by the /super-orchestrator run; code c5e7f33c,
  8f232aeb, 08248525, 0ab13645, 37a6fd41, 35423d37, 668bec29, 6d74fbcb,
  9d8fe507; Super+Alt+v rebind eb705d5f (user ruling, after the run).
  Per-phase evidence: § Implementation run; envelope decisions: § Autonomy
  log; charter log: orchestration.md § Run progress
- Gate at the last code commit (fresh nix develop): test 6791 / 0, lint 0,
  style pass, perturb 19 / 19; integration 967 / 0 at 9d8fe507 (not re-run
  after the keymap-only rebind)
- Plan adaptations: PHASE-03/EX-8 appended (fixture moved from PHASE-02)
- Ledger variances added: C-267 (contexts query in context-item, SL-015),
  C-116 and C-134 (Super+Alt+v)
- minted: IMP-097 — float style readers not on the orrery facade; CHR-022 —
  duplicated fixture setups (PHASE-05 Opus F8); CHR-023 — README
  attach-to-context keys disagree with the keymap (found after the run)

### Learned

- mem.pattern.orrery.pi-implement-brief-bounds — pi briefs name host-only
  recipes, forbid VCS, set an answer point
- mem.pattern.orrery.variance-never-amends-plan-criteria — a variance is
  read against an immutable plan criterion, never amends it (RV-075 F-2)

### Open

- Audit done: RV-075 (7 findings terminal, no blocker; gate 6791/0, lint 0,
  integration 967/0 after the rebind, style pass, perturb 19/19, VT 30/30).
  Reconciled: REV-021 done, RV-075 § Reconciliation Outcome; plan criteria PHASE-06/EX-5
  and VA-1 stay as written (read against C-116, C-134). The carried audit
  items are settled there: VA-1 layering F-5 aligned, VT-4 F-4 tolerated,
  Opus F3 → F-3, Super+Alt+v → F-2

## 2026-12-07: inquiry state before drafting

Design run `dr-01a24d1a-fc67-75b0-a2d3-42b827d36b3a`, revision 27, stage
inquiring. All 13 nodes are resolved (DEC-180..DEC-192). Governance-confirmed
and graph-reviewed are current. **The user has not yet given
`sufficiency-accepted`**: ask for it, record it, then draft.

A sufficiency review of the map added inq-9..inq-13 and settled them:

- DEC-188: layers bind directional focus and cycling only. `focus-last` and
  `switch-window` cross layers. Tree-edit commands do nothing on a float.
  Cycling among floats uses the floating list's stored order, not stacking
  order (recency), or `focus-previous` oscillates.
- DEC-189: a floating entry is a tree `child` (item, weight unused, marks).
  `show-floating` places items through a step factored out of `evaluate`'s
  `visit` (`src/model/plan.lisp:306-317`). No container path is built.
- DEC-190: adopt, attach and unfloat pass the same anchor, the cell's most
  recently focused tiled window, to the shared placement function.
- DEC-191: floats stay tiled to their client (`src/wm/wm.lisp:343`).
- DEC-192: the clamp stays; placement classes and the `plan-neighbour`
  off-screen filter leave the slice.

The draft must state the refined form of older decisions, whose records were
not edited:

| Older | Refined by |
|---|---|
| DEC-180: entry is `(window, marks)` | DEC-189: entry is a `child` |
| DEC-181: `show-floating` places windows | DEC-189: it places items |
| DEC-183: tiled anchor for unfloat | DEC-190: same anchor for adopt, attach |
| DEC-185: placement classes and filter | DEC-192: withdrawn |
| DEC-186: marks copied on toggle | DEC-189: the `child` moves with its marks |

The draft must also state:

- The invariant: a window occurs at most once per cell, as a tree leaf or a
  floating entry. DEC-180 implies it; IMP-004 depends on it.
- The departure from RFC-001's third thesis: the box is per window for now,
  read and written by `(cell window)`; per occurrence is the direction
  (REQ-016 as amended by REV-018, IMP-094).
- The size risk: 6–8 phases by the agent's estimate; shadows (DEC-184) are the
  most separable part.

Checked 2026-12-07: `river-window-management-v1.xml` has `get_decoration_below`
(line 687), `set_position` with negative coordinates (1317) and the decoration
z-order (1199). orrery calls only `get_decoration_above`
(`src/wm/chrome.lisp:241`).

Raised from this inquiry: IMP-092 (`swap-last` with floats and zoom), IMP-093
(floating containers), IMP-094 (per-occurrence boxes). IMP-091 (slice B) and
IMP-004 (hot-plug) carry notes. IMP-052 is no longer partly fulfilled here.

## 2026-12-07: drafting; early review by Codex (informal, chat only)

Run at revision 38, stage drafting. Sufficiency and governance are recorded.
Sections materialised: Overview, State, The plan, Focus and commands, The
toggle and placement. Still to draft: stacking and render; zoom; membership,
context moves and the pointer; chrome (shadow); verification; code impact and
governance. The run orders sections by id, so Focus prints before Toggle.

Codex's second pass (on revision 34) asked for two tightenings of § The plan,
both made: the `(0 0 1 1)` = maximised claim is qualified for negative
padding, and the no-area and failing-rule cases are specified (the merge is
skipped; the plan is empty; floats hide with the tiles). Finding 5 (pending
switch) is discharged in § Focus; finding 3's first-toggle case in § The
toggle.

Codex reviewed the 13 decisions and the first two sections. All five findings
were checked against the code and accepted:

1. **Empty tree.** `evaluate` emits no container entry for an empty tree;
   `show-zoom` and `plan-tree` both read the root entry
   (`src/model/plan.lisp:334,398`). Fixed in § The plan: a `tree` slot on the
   plan and `(padded-area area style)`. § Zoom must use them, and a test must
   run float → maximise → restore → unfloat in a one-window cell. Refines
   DEC-186.
2. **Hit test.** DEC-187's "last visible entry in plan order" would change
   which of two overlapping *tiles* a drag grabs (today: the focused one,
   then the earlier; `hit-tile`, `src/model/plan.lisp:362`). § The pointer
   must say: visible floats in reverse plan order first, then today's tile
   tie-break; grab, swap preview and drop all use that one hit, so a float
   blocks a swap into the tile under it. Refines DEC-187.
3. **Clamp margin.** Measured before the leaf step, 32 px leaves 25 px of
   window. Fixed in § The plan: the margin is measured on the placement rect
   and capped by the rect's and the area's extent. § The toggle must say the
   first toggle does nothing when the window has no placement with area.
   Refines DEC-185.
4. **Context moves.** `move-to-context` reads marks from a tree child and
   inserts through tiled placement (`src/wm/context.lisp:273`). State section
   gained `add-floating`. § Membership must specify both cases: a destination
   that does not hold the window gets the float and its marks; one that does
   keeps its own occurrence's layer and marks.
5. **Pending switch.** `seat-focus` reads the effective history (the switch
   candidate raised) while writers write the stored one
   (`src/wm/seat.lisp:37-84`). § Focus must say that placement anchor,
   stacking and the active layer all read the effective history, the one
   `plan-inputs` already reads, and test commit and cancel after an adoption
   during a float preview. DEC-190's "takes the focus as today" already
   includes this exception.

Also from the review: ADR-004 §7 and its diagram join the amendment list.

Choices made in drafting that the decisions did not fix:

- A stored box is never clamped; the clamp runs at every placement only.
- Two cell writers (`edit-tree`, `edit-floating`), not one over both.
- The pure layer receives `((child . box) ...)` as data, not a `box-of`
  function; the plan records it and `plan-current-p` compares it.
- `item-entries` is the step factored out of `evaluate` (DEC-189).
- `evaluate-cell` reads `(floating-input cell)` itself; `plan-inputs` is
  unchanged.
- Tree-edit no-ops (DEC-188) are one test, `float-focused-p`, in the five
  command helpers; no model function learns about floats. (It was
  `focused-tile` until Codex's third pass; see below.)
- The first box is lifted from the rule plan, so a zoomed tile lifts from its
  tile rect. The toggle clears the seat's selection and a hint naming the
  window.
- `focus-other-layer` falls back to the other layer's first window in order
  when none of its windows is in the history.

## 2026-12-07: Codex's third pass; Stacking and Zoom drafted

Run at revision 42. Codex's third pass (on revision 38) raised three points.
Each was checked against the code and accepted:

1. **Root edits without a focus.** A `focused-tile` guard would have stopped
   `cycle-rule`, `set-rule` and shaping from editing the root with no focus or
   no seat, which `t/commands.lisp` pins (`cycle-rule-without-focus-acts-on-
   the-root`, `shaping-without-a-focus-or-a-seat-reaches-the-root`). The guard
   is now `float-focused-p`: skip only when a float has the focus.
2. **No box from an empty padded area.** `valid-placements-p` checks only that
   rects are sendable, so a custom rule can place a visible tile while padding
   leaves the area no width, and `rect-fraction` would divide by zero.
   `lifted-box` now takes the placement and answers nil then. The claim that a
   focused, visible window always has a tile with area was false for a zoomed
   window; § The toggle now says the toggle does nothing in that case.
3. **Focus commands during a preview.** `focus-other-layer` uses `take-focus`
   like the directional and next/previous commands and does not cancel a
   pending switch; IMP-090 already holds that question for the family.
   `focus-sibling` tests for a float before discarding the switch.

Choices made in drafting § Stacking and § Zoom:

- The stack is one pure list, `raise-operations`, in `src/model/chrome.lisp`.
  `render-operations` loses `(:top focused)` and `raise-screen-chrome` is
  replaced by a one-key applier. DEC-182 asked only that the chrome raise be
  split in two.
- `active-occurrence` has a third rule DEC-186 did not state: with no history
  and an empty tree, the topmost float.
- One WM function, `edit-marks (cell window function)`, replaces the three
  inline `edit-tree` + `tree-set-marks` sites (`toggle-zoom`,
  `client-requests`, `move-to-context`).
- Finding 1's zoom half is discharged: § Zoom reads `plan-tree` and
  `padded-area`, and owes the one-window walk as a test.

## 2026-12-07: Codex's fourth pass; Membership and the pointer drafted

Run at revision 44. Codex's fourth pass (on revision 42) raised three points,
each checked against the code and accepted:

1. **Unsendable float.** A box scales with the area, the clamp only moves,
   and `sendable-rect` (`src/model/plan.lisp:426`) checks integer shape only.
   § The plan gained "A tile river cannot take": `show-floating` tests each
   clamped tile with `sendable-rect-p` and signals `unsendable-float`;
   `evaluate-cell`'s handler gives a warning and the empty plan. Chosen over
   hiding that one float: one failure path, and the case needs billions of
   pixels.
2. **Zoom ending with no room.** § Zoom gained "Ending a zoom with no room".
   The existing operation functions already give exit + hide, then propose +
   show + position once the area returns; the section states it and owes a
   test.
3. **Tile order.** River's stack is one for all contexts and show/hide keep
   node order, so "the tile raised last stays on top" was too strong.
   § Stacking now guarantees only bars, floats and outlines above every tile.

Choices made in drafting § Membership, context moves and the pointer:

- `cell-windows` lists floats in stored order, not bottom to top as DEC-187
  says: stacking needs a seat's history and membership must not.
- `window-arrived (wm seat window context)` is factored out of
  `place-in-context` (focus or remember, then tidy) for the floating arrival.
- `hit-tile` keeps its name; floats first, topmost first, then today's tile
  tie-break (early finding 2). `start-drag` and `drag-target` each refuse a
  float hit. `same-tiles-p` and `plan-current-p` carry liveness with no new
  code.
- Early finding 4 is discharged: both move cases plus destination-holds.

## 2026-12-07: Codex's fifth pass; The shadow drafted

Run at revision 46. Codex's fifth pass (on revision 44) raised three points,
each checked against the code and accepted:

1. **Hit boundary.** `hit-tile` reads the placement rect, and `align`
   (`src/model/geometry.lisp:61`) puts an oversized client at the rect's
   origin. § The pointer now says the boundary is the planned rect, for
   floats as for tiles; slice B inherits it.
2. **Float-only removal.** `tree-remove-windows` (`src/model/tree.lisp:447`)
   normalises even when it removes nothing. § State gained a pure
   `without-windows` that returns an untouched collection `eq`;
   `cell-remove-windows` writes only what changed.
3. **Recovery from an unsendable float.** `focus-other-layer` needs a focus.
   § The plan names `focus-window` as the path that always works, with a
   session test.

Also corrected: style values have no "row" in `scripts/perturb-defaults.lisp`;
the one perturbed style form sets them (§ The plan, § The toggle).

Choices made in drafting § The shadow:

- Strips, not DEC-184's two fills the size of the border box: per layer a
  right and a bottom strip. Same look on an opaque window; no darkening
  behind a translucent client; small buffers.
- One style value, `:float-shadow`, a list of `(offset colour)` layers, where
  DEC-184 named separate offsets and a colour.
- Key `(:shadow window layer edge)`; origin kind `:window-below`;
  `window-chrome-p` accepts shadow keys.

## 2026-12-07: Codex's sixth pass; last two sections; forward gate ready

Run at revision 51, still stage drafting; `drafting→reviewing` reports ready.

Codex's sixth pass (on revision 46, § The shadow) raised three points, each
checked and accepted:

1. **Input.** River counts a decoration's input region as its window's area
   (protocol, `pointer_enter`), and `give-chrome-role` clears the region for
   screen items only. `:window-below` surfaces get an empty region.
2. **Small boxes.** The strip formula was wrong when the offset reaches a
   dimension. It now uses `max`/`min`, with a worked table and a pure
   `shadow-strip-rects`.
3. **One colour.** River leaves the order of a window's below-decorations
   undefined, so `:float-shadow` is `(offsets colour)`: one colour, many
   offsets.

The user confirmed the intent of the shadow: two mostly overlapping fills 2-3
px apart, to feather the edge. The default `((3 6) "#00000014")` gives that.

Choices made in drafting the last two sections:

- § Verification names three tiers. "Through a headless session" in the
  other sections means the WM tier on `make-test-wm` unless the test is in
  the integration list (seven tests).
- The default bindings live in `src/commands/commands.lisp`, not
  `src/session/`; `README.md` lists the default keys and is a design target.
- River requests are generated from the protocol XML, so
  `get_decoration_below` needs only its name imported in `src/packages.lisp`.

Seen while committing: `src/commands/commands.lisp` and `flake.nix` are
modified in the working copy by another session; not touched here.

## 2026-12-07: Codex's seventh pass (on revision 51)

Run at revision 53, stage drafting, forward gate ready. Codex called the draft
ready for formal review and raised three items:

1. **Accepted: distinct symbols.** `orrery.commands` uses `orrery.wm`
   (`src/packages.lisp:311`) and `defcommand` expands to a `defun` of the
   name (`src/session/command-table.lisp:131`), so a WM function named
   `toggle-floating` would be redefined by the command. The WM operation is
   `toggle-floating-in-context`.
2. **Declined: a test of the two shipped bindings.** STD-001 has a test that
   only pins a default deleted, and the perturbation run empties the root
   keymap (`scripts/perturb-defaults.lisp:40`), so the test would fail
   POL-002. § Verification says so and makes the two bindings an
   agent-verified check at audit against the root keymap and `README.md`.
   The plan should carry that as a VA criterion.
3. **Accepted: REQ-038 spelled out.** § Code impact and governance now keeps
   `evaluate`'s tree-only contract word for word and adds a separate
   statement and criterion for the rule plan (`evaluate` then
   `show-floating`), covering a cell with an empty tree.

## 2026-12-07: RV-071 adjudicated; further review passes

All eight findings were checked against the code. Seven held and were
integrated (design revisions 56, 58). F-1 was contested; Codex's re-check
found the contest's prose too broad, since a same-sequence change that
clears a mark vetoes the drop when it lands first. The Liveness prose was
narrowed. Dispositions and verifies are on the ledger.

**Further passes (runbook review.passes).** No further hostile pass is
needed before lock. The formal pass and the re-check covered every section,
and the last re-check found only a wording overreach. A further pass would
probe two things, both better checked at plan time than in prose:

- whether the hint-on-anchor rule (DEC-190 against DEC-025) holds up when the
  anchor tile is hidden by a zoomed float;
- whether the phase plan carries F-9's control criterion and the shipped
  bindings' VA criterion.


## Implementation run

Seat: /super-orchestrator (Opus 5.5), started 2026-12-07. Eight charters, serial: C1 PHASE-01 · C2 PHASE-02 · C3 PHASE-03 · C4 PHASE-04+09 · C5 PHASE-05 · C6 PHASE-06 · C7 PHASE-07 · C8 PHASE-08; halt before audit (next: `/audit SL-016`). Charter plan, per-phase tiers and standing facts: `orchestration.md`.

User rulings (2026-12-07, tier 1): run in the repo root on the default line; SL-015 merged onto it (a0fc85d5) with the user's leave. Never merge, rebase or promote `main`/`stable`. Opus reviews PHASE-03, 05 and 08 only, plus one Opus diagnosis if PHASE-03's worked example `(489 301 942 508)` disagrees after a correct implementation; a wrong design there is an interrupt (park, push, halt). PHASE-08 failing after two attempts: park, push, halt; the morning report asks "cut the shadow to a follow-up slice, or retry?". RV-071, RV-072, RV-073 concluded; do not reopen.

Preflight:
- SL-015 on the line: a0fc85d5 (= main 4e34682e + SL-015 42c4adc0) is an ancestor of `@`.
- Premise sweep (Sonnet, read-only): every existing symbol design § Code impact names holds on the merged tree; no name SL-016 creates exists in src/ or scripts/; SL-015's exports clash with none. Test-helper clashes are only the two the plan already handles: `padded-area` (t/properties.lisp, deleted in PHASE-01) and `entry-position` (t/chrome-headless.lisp, renamed first in PHASE-09). The `window` defstruct (src/wm/wm.lisp) ends with SL-015's `attributes`; `floating-box` goes after it, with its docstring entry. `style-with` (src/model/style.lisp) lists slots by hand: PHASE-01 adds the three float values there. The contexts query is `context-item` (src/commands/queries.lisp); SL-015's `define-window-query` (`windows`, `orphans`) reaches membership through `window-contexts` and needs no edit. Ledger variance on C-267 (phase PHASE-02). Every plan `test_file` exists. Ledger highest id C-361.
- Keys: nothing bound to Super+v or Super+Shift+v (root keymap, other keymaps, README). Re-check at PHASE-05 and PHASE-06.
- Host gate command: `nix develop -c just <recipe>` from the repo root (test, lint, integration, style-independence, perturb). A fresh `nix develop`, not the inherited direnv env.
- Host baseline (pre-C1): `just test` 5976 / 0; `just lint` 0 warnings (run twice); `just integration` 903 / 0; `just style-independence` pass; `just perturb` exit 0, every row pass. Known noise: the `#:TEST-EXIT-RULE` warning after `just test`'s summary (pi called it "an error swallowed": it is the known compile-time noise, not a failure); ISS-008 (lint on a cold cache: run twice); occasional "Headless river did not start" in perturb (rerun once).
- pi jail (quotient, probed this session, no form change needed): read form has sbcl, just, rg, river, foot, wtype and now shellcheck; no jj, nix, direnv; root read-only. Write form: `just test` 5976 / 0 (equals the host); `just lint` now exits 0 in the jail (0 warnings) — a change from SL-014, where it exited 127; the Lisp half (`CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --eval '(require :asdf)' --load scripts/lint.lisp`) also 0 warnings. `river -version` (0.6.0-dev) and `foot --version` (1.28.0) run in the write form. integration, style-independence and perturb stay host-only. The jail shares `~/.cache/common-lisp` with the host: never run a host gate and a jail compile at once.
- Env: CLAUDE_CODE_DISABLE_BACKGROUND_TASKS unset (spawns run in the background; the parent is woken by a notification); CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH unset (Sonnet/Opus spawns available). Permission mode: no `defaultMode` in any settings file; the session's launch mode is not visible to the seat (inference: auto; the project CLAUDE.md grants third-party providers "in auto mode"). If a child's prompt surfaces here while the user sleeps, the run stalls.
- Other writers at preflight (`jj st`): `flake.nix` (modified), `.doctrine/slice/017/notes.md`, `.doctrine/knowledge/decision/193*` (three files), one observation record. Never touch or commit them. Other jj workspaces (backlog-wins, nanoid, render-proto, sl-013, sl-015-attributes, sl015-p1/p2/pre) are not this run's.
- Push: the user pushes. `stable@origin` is now tracked; pushing needs `--allow-empty-description` (empty commit e4d8f560 in SL-015's history) unless the user rules otherwise.

### PHASE-01 (C1, 2026-12-07) — completed, code c5e7f33c

- Flipped in_progress before any test. Sheet by the sub-orchestrator; ledger quotes copied (43 rows, all verbatim; ledger not stale).
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria, a byte-exact regression capture, the F-9 control): t/geometry.lisp (`scale-rect`, `rect-fraction`, `clamp-offset`: four edges, margin capped by rect and by area), t/plan.lisp (`padded-area`, `plan-tree` of an empty tree, `plan-with` keeps both slots, `plan-current-p` floating currency, `item-entries`, the regression table `evaluate-gives-the-same-plan-on-every-named-tree`: 16 literal rows captured from the pre-refactor code), t/style.lisp (defaults, storage, refusals, `style-with` keeps the three values), `float-style` in t/fixtures/styles.lisp; `padded-area` deleted from t/properties.lisp (VA-1). Red: 44 failures, all undefined function / unknown keyword / new arity / `plan-tree` nil for an empty tree. No existing test edited beyond the `plan-current-p` call sites (all in t/plan.lisp); no existing test expected nil from `plan-tree` of an empty tree.
- Code (pi `implement`, ~$0.09; ran out its 900 s wall clock while starting `just style-independence`, host-only; the code and its tests were done): geometry helpers, `padded-area`, `item-entries` (evaluate's visit moved into it; `evaluate` is `item-entries` on the root in `padded-area`), plan `tree`/`floating` slots, `plan-with`, `same-floating-p` + `plan-current-p` (callers in src/model/drag.lisp, src/wm/drag.lisp pass `'()`), style values with checks D1–D3, `style-with`, `default-style`, perturbed style, exports.
- Regression: the scratch capture (`.doctrine/state/slice/016/p01-capture.lisp`; 8 trees × 6 styles × 2 areas × 2 histories = 192 cases: windows literal, container forms and contents) byte-identical before and after.
- Review (pi `judgement`, ~$0.07): Q1 clean (one placement path; `style-padding` read only by `padded-area`). Fixed: two currency tests added (an equal but not EQ child; the input reordered); docstrings of `clamp-offset` (integers only for integer inputs) and `make-style` (zero style keeps float defaults). Deferred: float style readers missing from the `orrery` facade → IMP-097. Accepted unfixed: `item-entries`-of-a-container test is near-tautological now (the regression table is the guard); the lone-window test evaluates a one-child container; `style-slots-have-no-writer` does not list the new slots (read-only is declared); no zero-extent caveat on `rect-fraction` (design § The first box owns the nil case).
- Negative control (RV-071 F-9 / EX-6), the three float lines dropped from `style-with`: `just test` 10 failed (7 in `style-with-an-unrelated-slot-keeps-the-float-values`, 3 in `style-with-changes-each-float-value-and-keeps-the-rest`); restored.
- EX-8, host gate (fresh `nix develop`): `just test` 6137 / 0 (6139 / 0 after the review tests); `just lint` 0 warnings (twice, and after the docstring fixes); `just integration` 903 / 0; `just style-independence` pass; `just perturb` exit 0, every row pass (style row with the three perturbed values).
- `doctrine slice verify-vt 16`: PHASE-01 VT-1..VT-3 PASS (later phases FAIL / UNATTRIBUTABLE as expected). record-delta `--commit c5e7f33c`. VA-1: `rg` over t/ finds no helper named like `padded-area`, `item-entries`, `scale-rect`, `rect-fraction`, `clamp-offset` or `plan-floating`.

### PHASE-02 (C2, 2026-12-07) — completed, code 8f232aeb

- Flipped in_progress before any test. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/016/p02-spec.md`); ledger quotes copied (65 rows, all verbatim; ledger not stale: design.md unchanged since 5c2fae6a).
- Reader sweep (sub-orchestrator; 30 grep sites of `tree-windows`, `cell-holds-p`, `cell-tree`, `window-contexts`, `window-cells`, `tree-child`): no reader outside the design's rule. Membership → `cell-windows`: `cell-holds-p` (followers `window-contexts`, `window-cells`, `orphans`, `adopt-new-windows`, `click-focus`, `focus-window`, `app-windows`, `place-in-context`, `detach-from-context`, `move-to-context`'s checks), `context-blank-p`, `remove-context`'s count, `context-item`. `client-requests` → `edit-marks`. Tree: `focus-in-tree-order`, `change-selection`, `focus-sibling`, drag, tab labels, model/direction, model/plan.
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria with three negative controls depending on them): t/tree.lisp 12, t/cell.lisp 15, t/context.lisp 7; fixtures `make-test-wm :floating`, `floating-form`, `floating-list-of`/`floating-list-form`, `cell-with-floats`, `add-floats`, `boxed-window`; `membership-state` gains the floating form, `window-in` searches `cell-windows`. Red: 71 failures, all undefined functions (`floating-input`, `cell-windows`, `(setf floating-box)`, the pure edits); ~36 existing tests red through the extended `membership-state`/`window-in`, same cause, green after code.
- Code (pi `implement`, ~$0.05, 2 min): as spec. Refactor (sub-orchestrator): the four "write each collection only when changed" copies → `store-collections`; the two local float-spec helpers (`float-entry` in t/cell.lisp, `floats-in-box` in t/context.lisp, same default box) → one `floats-in-box` + `*float-box*` in t/fixtures/wm.lisp (VA-1, STD-003).
- Review (pi `judgement`, ~$0.05): Q1 writers of the floating slot clean (`edit-floating` only, via `store-collections`); Q2 `floating-box` pair the only namer of the slot, src and t/; Q3 contracts met; Q4 readers as the table. Fixed: stale docstrings of `click-focus` and `detach-from-context`; the only-float context test now supplies its tree (STD-001). Rejected: "unfloating with no entry passes a wrong `unfloated`" (the absent window `z` would be inserted: tree not EQ). Accepted: vacuous weight check after unfloat; `occurrence-marks`/`floating-entry` without a src caller yet (PHASE-04/09). Deferred to PHASE-09: `move-to-context` of a window that floats in the source signals (`child-marks` of nil) where it refused before; unreachable until the toggle (PHASE-05), and PHASE-09 rewrites `move-to-context`.
- Negative controls (`just test`): (a) `cell-windows` = tree windows only → 17 failed, incl. `a-context-whose-only-window-floats-is-not-blank-and-survives-tidying`; (b) `cell-remove-windows` rebuilds the tree unconditionally → 1 failed, `cell-remove-windows-drops-a-floating-windows-entry-and-leaves-the-tree-eq`; (c) `add-floating` without the box check → 2 failed, `add-floating-refuses-a-window-with-no-box`. Restored byte-identical.
- EX-11 host gate (fresh `nix develop`): `just test` 6273 / 0; `just lint` 0 warnings (twice); `just integration` 903 / 0; `just style-independence` pass; `just perturb` exit 0, 19 rows pass.
- `doctrine slice verify-vt 16`: PHASE-01 and PHASE-02 VT-1..VT-3 PASS. record-delta `--commit 8f232aeb --force` (the default range swept in a foreign commit, ce0a695e IDE-020).

### PHASE-03 (C3, 2026-12-07) — completed, code 08248525

- Flipped in_progress before any test. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/016/p03-spec.md`); ledger quotes copied (50 rows, all verbatim; design.md unchanged since 982ec92b, ledger not stale).
- Tests (Sonnet `capsule-worker`; reason: contract transcription with the byte-exact worked example and hand-computed clamp rows the controls depend on): t/plan.lisp suite `floating-plans` (leaf-insets odd/even gap, worked example, full box = maximised, negative-padding exception, four edges, two fractional clamp rows with the wrong-order values in comments, capped margins, size kept, proportional resize, hidden float, show-floating with no input, stacking order, empty-tree float plan, unsendable-float); t/cell.lisp (merge, no area, failing rule, unsendable float: warning, empty plan, no :propose); t/drag-session.lisp (box change and cleared float mark end a running swap drag; mark cleared ahead of the release vetoes the drop; flag-only request lets it act). Fixtures: `evaluated-plan :floating` (EX-8) over `boxed-floating-input`, `floated-tile-form`, `worked-float-style`, `grab-ready-wm :floating`. Red: 27 failures, all new tests (undefined `floating-tile`/`show-floating`/`leaf-insets`/`unsendable-float`; evaluate-cell not merging; liveness blind to the floating input). Three new tests passed before code (no-area and failing-rule fallbacks, flag-only drop): they guard behaviour that must not change.
- Worked example `(489 301 942 508)` matched first time; Sonnet re-derived it by hand (y edges 294.5 / 815.5 round half to even to 294 / 816). No Opus diagnosis needed.
- Code (pi `implement`, ~$0.05, 92 s): `leaf-insets` (values top right bottom left; `leaf-placement` reads it), `floating-tile`, `unsendable-float`, `show-floating` (stable sort on a copy, never-focused keyed `most-positive-fixnum`; records the input in stored order), `evaluate-cell` merge inside its handler, `drag-live-p :floating`, `drag-live-in-p` / `drag-start-site` pass `floating-input`. Refactor (sub-orchestrator): dropped a redundant `nth-value` and `drag-live-p`'s `'()` default.
- Negative controls (`just test`, each restored byte-identical): (a) clamp before rounding → 6 failed (`the-clamp-rounds-the-tile-first-…`, `the-clamp-never-changes-a-tiles-size`); (b) clamp on the tile, before insets → 17 failed (edge, fractional, capped-margin and negative-padding rows); (c) unstable sort (SBCL vector `sort`) → 2 failed (`floats-follow-the-tiles-…-in-stored-order`); (d) `drag-live-in-p` without `:floating` → 11 failed (all four VT-3 tests, the fixture drag never live); (e) pointed variant, liveness trusting the plan's own floating input → 2 tests failed (the two cleared-mark tests). The worked example cannot detect clamp order (its offset is (0 0)); the clamp rows carry controls (a)/(b). The box-change test survives (e) through `same-tiles-p` (design: "two existing checks"), so the cleared-mark tests carry the liveness control.
- Review (Opus `capsule-worker`, read-only; reason: user ruling — the slice's correctness core). No blocker or major; 200k-case fuzz of `floating-tile` found the margin guarantee and size kept. Fixed: F1 no test pinned `plan-floating` in stored order (history now reorders the stack; a `:floating ordered` mutant fails); F2 `the-stored-box-is-never-rewritten` was unfalsifiable (rect slots read-only) → replaced by a cell test: the same box clamped in two areas, `floating-box` EQ and unchanged; F3 duplicate helpers → `window-form` moved to t/fixtures/plans.lisp (`planned-form` deleted), `add-floats` loops over `boxed-floating-input`; F4 dropped the tautological `leaf-placement-is-the-rounded-tile-inset-by-the-leaf-insets` (the leaf-insets values test and the regression table stand); F5 `floating-tile` docstring "integer for an integer AREA". Accepted: F6 the `(and positions …)` guard.
- EX-7 host gate (fresh `nix develop`): `just test` 6355 / 0; `just lint` 0 warnings (twice); `just integration` 903 / 0; `just style-independence` pass; `just perturb` exit 0, 19 rows pass.
- `doctrine slice verify-vt 16`: PHASE-01..03 VT pass (VT-3 after record-delta; see below).

### PHASE-04 (C4, 2026-12-07) — completed, code 0ab13645

- Flipped in_progress before any test. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/016/p04-spec.md`); ledger quotes copied (38 rows, verbatim, generated by `quotes.py`; design.md unchanged since 982ec92b, ledger not stale).
- Tests (Sonnet `capsule-worker`; reason: contract tests from criteria that the controls depend on, SL-013 tests to stay byte-unchanged): t/zoom.lisp suites `zoom-across-layers` (active occurrence in either layer, no-history fallbacks, maximised float in an empty-tree plan = lone tile, fullscreen float hides every other entry and container, float focused over a maximised tile shows no zoom, maximised tile hides floats, empty-tree plan without floats, no-room exit and restore operations, no rings on a fullscreen float) and `zoom-of-floats` (toggle-fullscreen and toggle-maximized on a float inform its client; a client request clears the fullscreen mark on a floating occurrence here and a tiled one in another context). Fixtures: `marked-plan :floating`; `marks-in-cells` and `mark-in-cell` over both layers (`occurrence-marks`, `edit-marks`). Red: 20 failing checks, all new (undefined `active-occurrence`, show-zoom blind to floats, toggles editing the tree only). Four new tests passed before code by design (client-requests already used `edit-marks` from PHASE-02; hiding others and the restore operations are existing behaviour): regression guards.
- SL-013 zoom tests untouched: t/zoom.lisp diff is a pure append, t/plan.lisp not in the diff. `*corner-float*`'s four drag tests green unchanged (a, not the never-focused f, is the active occurrence by rule 1).
- Code (pi `implement`, ~$0.04, 103 s): `active-occurrence` (exported), `zoom-placement` over the padded rect, `show-zoom` reads the active occurrence and `padded-area`, `toggle-zoom` through `edit-marks`. Refactor (sub-orchestrator): rule 2 as `(active-leaf (plan-tree plan) plan)`, rule 3 as the last window entry's floating child, `padded-area` computed only under a zoom.
- Review (pi `judgement`, ~$0.08): Q1–Q4, Q6, Q7 clean (no-float plans give the old walk's window; maximised pixels identical since `leaf-placement` rounds its input; no layering breach). Fixed: F-1 rule 3 never reached show-zoom (the maximised-float test now has no history); F-2 docstring says a hand-built plan with no tree has no tiled occurrence; F-3 unused `:float-marks`; F-4 duplicate of SL-013's no-window test deleted; F-5 duplicate assertion dropped; F-8 local `child` renamed `occurrence-of`. Accepted: F-6 (four regression guards, noted above); F-7 (stored vs stacking order cannot differ under rule 3: a float with an entry in the history is rule 1's).
- Negative controls (`just test`, restored byte-identical): (a) `active-occurrence` looks windows up in the tree only → 13 failed (either-layer, fullscreen float, float over maximised tile, rings, both toggles); (b) maximised rect from the root container entry → 2 failed (maximised float in an empty-tree plan, no-room exit); (c) `toggle-zoom` through `edit-tree`/`tree-set-marks` → 5 failed (both float toggles).
- VT-2's keyword: the toggle test gains a `floating-form` assertion (f still floats, its entry marked), squashed into the phase commit.
- EX-5 host gate (fresh `nix develop`): `just test` 6399 / 0; `just lint` 0 warnings (twice); `just integration` 903 / 0; `just style-independence` pass; `just perturb` exit 0, 19 rows pass.
- `doctrine slice verify-vt 16`: PHASE-01..04 VT pass. record-delta `--commit 0ab13645 --force` (the default range swept in SL-017's ee3ae054).

### PHASE-09 (C4, 2026-12-07) — completed, code 37a6fd41

- Flipped in_progress, then task 1 before any test: the t/chrome-headless.lisp helper `entry-position` renamed `entry-index` (10 sites); `rg entry-position t/ src/` empty before the model function existed. Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/016/p09-spec.md`); ledger quotes copied (26 rows; ledger not stale).
- Tests (Sonnet `capsule-worker`; reason: contract transcription of the entry-position and context-move tables, red-first signalling): t/focus-history.lisp 3 `recent-tile` tests; t/context.lisp 18 (entry-position: focused tile, tile before a float, float with no tile ever focused → `:last`, hint on the anchor applies in both tile cases and lapses-and-is-taken otherwise, no seat → `:last` (review F-2); adoption with a float focused lands after the most recent tile, in the tree, focused; `window-arrived` current / other / trailing context; float move to a context not holding it (box, marks, remembered), to the current context (focused), to one holding it as a tile (keeps that occurrence's marks); attach of a window floating elsewhere enters the tree unmarked; a float move whose arrival signals leaves the window in the source only). Fixture: `make-test-wm :contexts` plists take `:floating`. Red: 15 failing checks, all new (undefined `recent-tile` / `entry-position` / `window-arrived`; the float move signalled reading a tree child that is not there). Already green by design, regression guards: the to-a-tile-holder move, the plain attach, the signalling contract (today's code signalled earlier), and the two tile-focused entry-position rows.
- The float-signalling test provokes the arrival's signal by clearing the source float's box (`add-floating` refuses a boxless window before writing); pi review judged it sound: the broken invariant is in the source only and no assertion depends on it.
- Code (pi `implement`, ~$0.04, 105 s): `recent-tile` (src/model/tree.lisp; `recent-window` over it), `entry-position`, `window-arrived`, `place-in-context` over both, `move-to-context` per the design's table, `cell-floating` reader. Sub-orchestrator fix: pi also ran `window-arrived` after the tile branch (which `attach-to-context` already ran): now only the floating arrival calls it. Exported `recent-tile`, `entry-position`, `window-arrived` (test hooks); test references unqualified.
- Review (pi `judgement`, ~$0.05): one arrival tail and one position rule confirmed (`policy-position`'s only caller is `entry-position`); table rows, marks for both layers and the per-window box correct; `recent-tile` agrees with the old `recent-window` search; no tile behaviour change. Fixed: F-1 `hint` and `policy-position` docstrings say anchor, not focus; F-2 no-seat test; F-4 one floating lookup in `move-to-context` (the float arrives as `fresh-child` of its entry); F-6 `window-arrived` exported like `entry-position`. Accepted: F-3 a move tidies twice (idempotent, as the tile path already did); F-5 two "as today" rows are regression guards; F-7 control substitutions are recorded here, not in scratch. Rejected: F-8 (`phase-09-quotes.md` exists in the state dir the spec names).
- Negative controls (`just test`, restored byte-identical): (a) detach before the floating arrival → 2 failed (the signalling test; the float move warns "now in no context"); (b) anchor on `seat-focus` instead of `recent-tile` → 5 failed (the four float-anchored entry-position tests, adoption); (c) floats moved as tiles → 10 failed (the three float-move tests).
- C2's deferral settled: `move-to-context` of a window floating in the source no longer signals; it reads marks from the occurrence in either layer.
- EX-7 host gate (fresh `nix develop`): `just test` 6461 / 0; `just lint` 0 warnings (twice); `just integration` 903 / 0; `just style-independence` pass; `just perturb` exit 0, 19 rows pass.
- `doctrine slice verify-vt 16`: PHASE-01..04 and PHASE-09 VT pass. record-delta `--commit 37a6fd41 --force`.

### PHASE-05 (C5, 2026-12-07) — completed, code 35423d37

- Flipped in_progress before any test. `Super+v` re-checked unbound (every `defkeymap` in src/commands/commands.lisp, README.md, ~/.config/orrery/init.lisp). Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/016/p05-spec.md`); ledger quotes copied (58 rows, `quotes.py`; design.md unchanged since 982ec92b, ledger not stale).
- Tests (Sonnet `capsule-worker`; reason: contract transcription the controls depend on, host-only integration tests): t/plan.lisp (`lifted-box` round trip on six rows incl. the design example `(2/239 8/521 1/2 1)`, right and bottom edges and a corner, pre-clamp; nil cases; `leaf-outset` gaps 5, 8, 0 with a ring), t/commands.lisp 12 toggle tests on real windows (`toggle-floating-wm`, `is-toggle-refused`), t/zoom.lisp the EX-8 five-step path and EX-9 unsendable-float recovery, t/context-headless.lisp (criterion 1; criterion 4 by a live `set-style` of the padding, box EQUALP and rect re-placed, re-toggle keeps the box; left-edge overhang), t/zoom-headless.lisp (fullscreen float and back). Fixtures: `floatable-wm`, `shown-plan` moved from t/zoom.lisp to t/fixtures/wm.lisp, `bare-float-style`, `shown-rect` and `tile-two-windows` (t/headless.lisp). Red: 20 failures, all undefined `lifted-box` / `leaf-outset` / `toggle-floating(-in-context)`; no test passed before code.
- Code (pi `implement`, ~$0.06, 204 s): `leaf-outset` over `leaf-insets`, `lifted-box`, `rect-moved` (geometry; `floating-tile` uses it), `clear-hint` (extracted from `cell-remove-windows`), `fresh-plan` and `plan-inputs` take a cell, `toggle-floating-in-context` (src/wm/context.lisp), `toggle-floating` command, `Super+v`, README row.
- Integration first run: 1 failure, a test fault: the fullscreen-and-back test expected the floating entry without marks, but ending a fullscreen stores `:fullscreen :off` (`with-mark`). The assertion now checks the window is the float, not its marks.
- Negative controls (`just test`, restored byte-identical): (a) toggle without `clear-hint` → 1 failed (`floating-the-hints-target-clears-the-hint-…`); (b) `leaf-outset` with its own arithmetic (floor of half the gap plus the ring on every side) → 1 failed (`leaf-outset-undoes-the-leaf-steps-inset-for-odd-and-even-gaps-and-a-ring`); (c) after review F2, a refused toggle clearing the hint first → 3 failed (both refusal tests).
- Review (Opus `capsule-worker`, read-only; reason: user ruling — the toggle joins state, plan, zoom and entry-position). No blocker or major. Fixed: F1 `lifted-box` signalled on a nil area (guard, plus a "no area" row); F2 `is-toggle-refused` now checks a hint on the window and the seat's selection survive; F6 `fresh-plan` docstring (the thread guard runs only without CELL). Deferred: F8 duplicated fixture setups (`tile-two-windows`, the windows-by-name `ecase`) → CHR-022; F3 an unsendable float elsewhere in the cell blocks floating any tile (one failure path, by design) → Autonomy log for reconcile. Accepted: F4 the rule plan reads the primary seat's history (what is on screen); F5 non-current context and nil seat untested (probes pass; the command always passes the current context); F7 the selection test reads the slot (the design requires the clear); F9 `orrery.wm::window-node` in a headless test (precedent: 6 `::` uses in t/*headless*).
- VA-1 (Sonnet, reading): PASS on all four items — root keymap `("Super+v" toggle-floating)`, no other binding, README row agrees with the docstring, design § Bindings and § The toggle agree, no test reads the binding.
- EX-12 host gate (fresh `nix develop`, after the review fixes): `just test` 6561 / 0; `just lint` 0 warnings (twice); `just integration` 936 / 0 (+33); `just style-independence` pass; `just perturb` exit 0, 19 rows pass.
- `doctrine slice verify-vt 16`: PHASE-01..05 and PHASE-09 VT pass. record-delta `PHASE-05 --commit 35423d37 --force`.

### PHASE-06 (C6, 2026-12-07) — completed, code 668bec29

- Flipped in_progress before any test. `Super+Shift+v` re-checked unbound (every `defkeymap`, README.md, ~/.config/orrery/init.lisp). Sheet and spec by the sub-orchestrator (`.doctrine/state/slice/016/p06-spec.md`); ledger quotes copied (43 rows, `quotes.py`; design.md unchanged since 982ec92b, ledger not stale).
- Tree-edit command table (sub-orchestrator, in the spec): every command design § "Tree-edit commands on a float" names reaches the tree through one of the five helpers (move/grow/shrink/swap-*/promote/demote/rotate/mirror/equalise/cycle-rule without target → `edit-through-seat-selection`; group, swap-last → `edit-focused-window`; split → `split`; select-* → `change-selection`; sibling focus → `focus-sibling`). Unguarded by design: `cycle-root-rule` and `set-rule`/`cycle-rule` with an explicit target (`edit-command-container`), the zoom toggles (`edit-marks`), `toggle-floating`, membership commands, drags (PHASE-07 EX-3). No finding; no consult.
- Tests (Sonnet `capsule-worker`; reason: contract transcription the controls depend on): t/neighbour.lisp 9 (layer rule from a tile and from a float, overlapping floats, `window-layer`, `plan-layer`, stored order ≠ stacking, `other-layer-window` rows); t/commands.lisp 22 (focus-next/previous in layer order, focus-other-layer round trip / first-of-layer / empty / nothing focused / an unsendable float while the plan is empty, focus-last across layers, five guard tests via commands, cycle-root-rule, swap-last with a float either side, switcher-preview cases, closing the focused float, adoption during a preview). `focus-in-tree-order` test renamed. Red: 20 failed checks, undefined functions or missing behaviour. Green before code by design (regression guards): focus-next among tiles, focus-last, cycle-root-rule, closing the float, adoption during a preview, overlapping floats, both swap-last tests (`tree-swap-items` leaves the tree for a window outside it, DEC-188), and three guard tests (group, select-parent, focus-next-sibling without a switch: the model functions are already no-ops for a float).
- One test row fault found at green: `other-layer-window` from g with history (g c b a f) expected b; the most recent tile is c. Corrected.
- Code (pi `implement`, ~$0.11; hit its 60-request ceiling after wandering into jj/orchestration files, code done): `window-layer`, `layer-windows`, `other-layer-window` (src/model/tree.lisp), `plan-layer` (src/model/plan.lisp), `plan-neighbour` layer condition, `float-focused-p` at the top of the five helpers, `focus-in-layer-order`, `focus-other-layer`, `Super+Shift+v`, README rows. Sub-orchestrator fix: `focus-other-layer` bound `cell` in a parallel `let` (→ `let*`). No explicit tile check in `swap-last` (the guard and `tree-swap-items` suffice; docstring says so).
- Review (pi `judgement`, ~$0.07): Q1–Q4 clean (guard only in the five helpers; cell not plan; effective focus; model-pure; geometry unchanged). Fixed: F-1 (major) three guard tests could not fail without their guard → two helper-contract tests added, an edit through `edit-focused-window` and a selection change through `change-selection` that ignore the focus (control (d) below); `focus-sibling`'s guard is carried by the pending-switch test. F-4 in part: `layered-wm` uses `windows-by-name`. F-7: `focused-neighbour` docstring names the layer; README file table lists `focus-other-layer`. Rejected: F-4 `reap-window` → `report-closed-through-river` (needs a protocol proxy; keyword-named windows signal NO-APPLICABLE-METHOD; tried, reverted, docstring says why). Accepted: F-2 (swap-last float-focused case is the edit-focused-window guard's, now tested), F-3 (two one-line `(mapcar #'car (plan-floating plan))`), F-5, F-6 (small n), F-8 (overlapping-floats test is the design's bullet; absent → `:tiled` is the design's "else").
- Negative controls (`just test`, restored byte-identical): (a) `split` without its guard → 1 failed (`splitting-sets-no-hint-…`); (b) `focus-other-layer` reading tree and floats from `fresh-plan` → 2 failed checks (`focus-other-layer-reaches-an-unsendable-float-…`); (c) `plan-neighbour` without the layer condition → 2 failed (both layer-rule tests); (d) `edit-focused-window` and `change-selection` without their guards → 2 failed (the two helper-contract tests). `edit-through-seat-selection` (swap-next) and `focus-sibling` (pending switch) tests were red before code.
- VT-2 keywords: the guard helper asserts `float-focused-p` on its fixture; the unsendable test is named for it; squashed into the phase commit.
- VA-1 (Sonnet, reading): PASS on all five items — root keymap `("Super+Shift+v" focus-other-layer)` after `Super+v`, no other binding, README `Shift+v` row and `n / p` row agree with the docstrings and design § Bindings, no test reads the binding.
- EX-6 host gate (fresh `nix develop`): `just test` 6691 / 0; `just lint` 0 warnings (twice); `just integration` 936 / 0, `just style-independence` pass, `just perturb` exit 0, 19 rows pass (these three ran before the review fixes, which touched tests, docstrings and README only).
- `doctrine slice verify-vt 16`: PHASE-01..06 and PHASE-09 VT pass. record-delta `PHASE-06 --commit 668bec29 --force`.

### PHASE-07 (C7, 2026-12-07) — completed, code 6d74fbcb

- Flipped in_progress before any test. Spec by the sub-orchestrator (`.doctrine/state/slice/016/p07-spec.md`); ledger quotes copied (42 rows, `quotes.py`; design.md unchanged since 982ec92b, ledger not stale).
- Tests (Sonnet `capsule-worker`; reason: contract transcription and precise multi-file rewrites of existing expectations, EX-5): t/chrome.lisp VT-1 (10 tests incl. the no-float regression row, a literal: focused tile, bars in desired order, selection, swap; rings never), t/drag.lisp VT-2 (7), t/drag-session.lisp VT-3 (2), t/chrome-applier.lisp VT-4 (`raise-chrome` + 3 order tests), t/pointer-headless.lisp VT-5 (click over a float). Fixtures: `tiled-plan :floating`; `layered-wm`, `focused-name` moved t/commands.lisp → t/fixtures/wm.lisp; `primary-seat-focus`, `await-interaction-with` moved t/bindings.lisp → t/fixtures/pointer.lisp (load order). Red: 45 failed checks, all missing functions, the arity change or the missing float behaviour; 3 green by design (regression guards: `same-tiles-p` with floats, hidden float never hit, tile tie-break with a float in the plan).
- Code (pi `implement`, ~$0.05, 115 s, 36 requests): `raise-operations` (src/model/chrome.lisp, exported), `render-operations (plan live size-of)` without FOCUSED and the final `:top`, `hit-tile` floats first, `drag-target` nil on a float, `start-drag` no site on a float, `raise-chrome` replacing `raise-screen-chrome`, `send-raise-operation`, `render` sends the raise list after `apply-chrome`. Sub-orchestrator fix: test helper `plan-with-float` mixed `&optional` and `&key` (lint warning).
- **EX-5 moved expectations (9 assertions; none weakened, each asserts the same fact through `raise-operations` or `send-raise-operation`):**
  1. t/plan.lisp `arrange-and-render-make-nothing-of-an-empty-plan`: before `(null (render-operations (make-plan) nil (sizes-of) 'a))` → after `(null (raise-operations (make-plan) nil 'a))`.
  2. t/plan.lisp `render-follows-plan-order`: before `'((:show a) (:position a 0 0) (:hide b) (:hide c) (:top a))` from `render-operations … 'a` → after the same list without `(:top a)` from `render-operations`, plus `'((:top a))` = `(raise-operations plan nil 'a)`.
  3. t/plan.lisp `render-raises-the-focused-visible-window-last` (renamed `the-focused-visible-window-is-raised-and-render-raises-nothing`): before `is-operations` with a final `(:top b)` → after `is-operations` without it, plus `'((:top b))` = `(raise-operations plan nil 'b)`.
  4–7. t/plan.lisp `render-raises-nothing-that-is-not-visible-and-planned` (renamed `nothing-is-raised-that-is-not-visible-and-planned`): before four `render-operations` calls with FOCUSED `'b` (hidden), `'c` (zero area), `nil`, `'z` (not planned), each expecting no `:top` → after one `render-operations` expectation (unchanged list) plus `(null (raise-operations plan nil F))` for each of the four.
  8. t/plan.lisp `render-shows-and-positions-the-zoomed-window-and-hides-the-others`: before a final `'(:top a)` → after the list without it, plus `'((:top a))` = `(raise-operations shown nil 'a)`.
  9. t/chrome-applier.lisp `raise-follows-the-desired-chrome-order`: before `(orrery.wm::raise-screen-chrome wm desired)` → after `(raise-operations (make-plan) desired nil)` sent through `send-raise-operation`; expected requests (bar-m, bar-b, strip-top, strip-left; ring and lost bar skipped) and fixture unchanged.
  Arity-only edits (FOCUSED dropped): t/plan.lisp 11 calls, t/zoom.lisp 2 calls; t/zoom.lisp's now-dead `(remove :top …)` dropped (review F-7). Unchanged byte for byte: the five hit-tile tie-break tests in t/plan.lisp; recorded-request WM tests t/cell.lisp `render-sends-each-operation`, t/context.lisp `a-to-b-to-a-…` pass unchanged (zero style: no chrome, the order is the same).
- Negative control (VT-5, integration): `raise-operations` without its float `:top`s → `just integration` 943 / 2, both checks in `a-click-where-a-float-lies-over-a-tile-focuses-the-float` (no window_interaction for the float; focus stayed on the tile); restored byte-identical (`cmp`). VT-1..VT-4 controls are the red-first run.
- Review (pi `judgement`, ~$0.06; hit its 45-request ceiling, continued with "answer now"): no blocker or major. Fixed: F-4 the zoom rows could not fail → a row with the tile the float's zoom hides focused (no tile raised); F-5 VT-4's "adopted" test adopts nothing and replays render by hand → renamed `the-focused-tile-is-raised-before-the-bars-and-the-floats-after-them` (variance below); F-6 `key-item` fixture forked `sample-item` → removed, `raised` builds `sample-item`s; F-7 dead `remove :top`; F-8 two misnamed tests renamed; F-9 comment reworded. Accepted: F-1 (correct; kinds `:bar`/`:selection`/`:swap` are exactly the old `:screen`-origin items), F-2 (rule 1 has no focus exception, per design), F-3 the float test in `start-drag` (design § The pointer places it there; it reads the pure `plan-layer`), F-10 (`same-tiles-p` test is a regression guard by design).
- EX-6 host gate (fresh `nix develop`): `just test` 6749 / 0; `just lint` 0 warnings (twice); `just integration` 945 / 0 (+9); `just style-independence` pass; `just perturb` exit 0, 19 rows pass (integration, style and perturb ran before the review fixes, which touched tests only).
- `doctrine slice verify-vt 16`: PHASE-01..07 and PHASE-09 VT pass. record-delta `PHASE-07 --commit 6d74fbcb --force`.

### PHASE-08 (C8, 2026-12-07) — completed, code 9d8fe507

- Flipped in_progress before any test. Spec by the sub-orchestrator (`.doctrine/state/slice/016/p08-spec.md`); ledger quotes copied (36 rows; design.md unchanged since 982ec92b, ledger not stale).
- Tests (Sonnet `capsule-worker`; reason: contract transcription of the strip tables and the WM/integration tiers): t/chrome.lisp VT-1 (three small-box rows, each also checked pixel for pixel as the moved box less the border box; per-layer strips from the border box; none for tile, hidden, no area, nil shadow, no style; zoom on that float, another float, a tile; origin follows client size; desired order ring → shadow → bar; shadows never raised), t/chrome-applier.lisp VT-4 (`get-decoration-below` on the window's proxy, region requests before the first commit, float/tile creates/removes `:shadow` keys, `destroy-window-chrome` takes live and unmapped shadows), t/chrome-headless.lisp VT-2, t/pointer-headless.lisp VT-3. Fixtures extended: `tiled-plan :style :zoom`, `bare-float-style &rest keys`, `item-position` learns `:window-below`, `click-at` (used by `click-window`), `*chrome-role-requests*` / `*role-destroys*` / `window-strip-objects` include below decorations, so the existing sync/commit and null-attach checks cover shadows. Red: 18 checks, all undefined `shadow-*` functions.
- Code (pi `implement`, ~$0.05, 128 s, 37 requests): as spec; `client-origin` extracted and shared with `window-ring-strips`. pi found two test faults, both confirmed and fixed by the sub-orchestrator: `make-window` argument order in the VT-4 #1 test; the never-raised test expected `()` though floats are raised (now: shadow keys leave the raise list unchanged).
- No protocol error in any run. Request order (create surface → `get_decoration_below` → create/set/destroy region → `set_offset` → attach, damage, sync, commit) checked by the VT-4 test and by Opus.
- Negative controls: strip formula without max/min → 4 (both small-box rows); `shadow-strips` ignoring the zoom → 3; `window-chrome-p` ring-only → 3; `:window-below` without `clear-input-region` → unit 2 and **integration 965 / 2** (the shadow-pixel click went to the float, confirming design § As chrome). Restored byte-identical (`cmp`).
- Review (Opus, user ruling): no blocker. F-1 (test-style inherited make-style's default float-shadow) fixed: `test-style` binds `:float-shadow nil` unless given; F-2 headless test now tiles the window again and checks the shadows' null attaches and session liveness; F-3 `give-chrome-role` names each kind's input region positively, `make-decoration` takes the request; F-4 shape check dropped; F-5 docstrings.
- EX-5 host gate: another writer's uncommitted edits (src/commands/commands.lisp, src/packages.lisp `#:pick-command`, t/seat.lisp, t/layers.lisp) failed perturb in the shared tree (PICKERS-LEAVE-A-STICKY-MODE… in SEAT) and raced the fasl cache. The PHASE-08 commit was made without their hunk (a diff-editor script dropped the two foreign export lines) and the gate ran in a temporary jj workspace at 9d8fe507, fresh `nix develop`: `just test` 6789 / 0; `just lint` 0 warnings (twice); `just integration` 967 / 0 (+22); `just style-independence` pass; `just perturb` exit 0, 19 / 19.
- EX-6 / VA-1 (Sonnet, slice diff of the nine SL-016 code commits): nothing under src/river, src/foreign, src/session; no impure model function (~55 new or changed). One flagged violation, design-sanctioned: src/wm/drag.lisp `start-drag` drops a float's site (`plan-layer`), as design § The pointer places it (PHASE-07 review F-3 accepted it). Borderline routing, each a design placement: `toggle-floating-in-context` and `move-to-context` (src/wm/context.lisp) pick a path by layer; the `float-focused-p` guard in the five command helpers (design: the guard lives in the helpers); `window-chrome-p`'s kind list and the `:window-below` input region (design § As chrome names both in src/wm/chrome.lisp). For audit to weigh, not fixed.
- `doctrine slice verify-vt 16`: every VT of PHASE-01..09 passes. record-delta `PHASE-08 --commit 9d8fe507 --force`.

## Autonomy log
- preflight | C-267 realisation variance: the contexts query change lands in `context-item`; SL-015's `define-window-query` follows `window-contexts` with no edit; `floating-box` slot goes after `attributes` | premise sweep on the merged tree; scope kept | decided
- PHASE-01 | float style checks: float-offset two integers of either sign; float-margin a non-negative integer; float-shadow nil or (offsets colour), offsets a non-empty list of positive integers, colour stored as an integer like every other colour slot (default stored `((3 6) #x00000014)`) | design gives defaults and "checked as rings are" only; local clarification, scope kept | decided
- PHASE-01 | regression guard = a committed 16-row table over the named trees plus the empty tree, and an uncommitted 192-case differential | "every existing plan fixture" read as the named-tree catalogue under the fixture styles; the existing evaluate tests stay as they were | decided
- PHASE-01 | Sonnet for the tests | contract transcription, byte-exact capture, F-9 control | decided
- PHASE-01 | float style readers not re-exported through the `orrery` facade → IMP-097 | curated public API, not named by the design | deferred
- PHASE-02 | reader sweep run by the sub-orchestrator, not Sonnet | 30 grep sites, cheaper than a brief; every reader classified by the design's table or its tree rule, no consult point | decided
- PHASE-02 | `evaluated-plan :floating` (EX-10) moved to PHASE-03 | no rule plan merges floats before `show-floating`; a fixture now would fake one | decided
- PHASE-02 | invariants 2 and 3 enforced by signalling in `add-floating` / `float-window`; `store-collections` shared by the four cell writers; float-spec fixture `floats-in-box` + `*float-box*` | local realisation, scope kept | decided
- PHASE-02 | `move-to-context` signals for a source float (reads `tree-child` marks) → left to PHASE-09, which rewrites it | unreachable before the toggle; PHASE-09 owns move-to-context | deferred
- PHASE-03 | `leaf-insets` answers (values top right bottom left), `inset-rect`'s order | design names the function, not its shape; local realisation | decided
- PHASE-03 | Sonnet for the tests; Opus for review | contract transcription with hand-computed rows; user ruling for the review | decided
- PHASE-03 | negative-control targets corrected: clamp order is caught by the clamp rows, not the worked example (offset (0 0)); liveness-ignores-floating is caught by the cleared-mark tests, while the box-change test also fails through `same-tiles-p` only in the blunt variant | the controls still go red; the named test could not detect them by construction | decided
- PHASE-03 | Opus review F1–F5 fixed in tests/fixtures/docstring; F6 accepted | minor/nit, no scope change | decided
- PHASE-04 | Sonnet for the tests | contract transcription the controls depend on; SL-013 tests byte-unchanged | decided
- PHASE-04 | shared fixtures `marks-in-cells`, `mark-in-cell` read and write either layer; `marked-plan` gains `:floating` | fixture extension, existing callers' results unchanged (STD-003) | decided
- PHASE-04 | review F-4: the spec's "show-zoom on a plan with no window" test is SL-013's existing t/plan.lisp test; the duplicate is dropped | one test per behaviour | decided
- PHASE-09 | Sonnet for the tests | contract transcription of two tables and red-first signalling | decided
- PHASE-09 | test helper renamed `entry-index`; `make-test-wm :contexts` take `:floating`; `cell-floating` reader added in src/wm/cell.lisp | rename first (clash); fixture extension (STD-003); one reader for the internal list | decided
- PHASE-09 | C2's deferral (`move-to-context` of a source float signalled) resolved by the design's table: layer and marks read from the occurrence in either collection | PHASE-09 owns move-to-context | decided
- PHASE-09 | `recent-tile` lives in src/model/tree.lisp (beside `policy-position`), its tests in t/focus-history.lisp as VT-1 names | it reads a tree; plan names only the test file | decided
- PHASE-09 | float-signalling test provoked by clearing the source float's box | no natural signal on the floating arrival; reviewed sound | decided
- PHASE-05 | Sonnet for the tests and VA-1; Opus for review | contract transcription and host-only integration tests; VA-1 by charter; review by user ruling | decided
- PHASE-05 | `fresh-plan` and `plan-inputs` take an optional cell; `clear-hint` extracted from `cell-remove-windows`; `rect-moved` shared with `floating-tile` | one rule-plan path, one hint-clearing step, one move helper; scope kept | decided
- PHASE-05 | fixtures `floatable-wm`, `bare-float-style`, `shown-rect`, `tile-two-windows`; `shown-plan` moved to t/fixtures/wm.lisp | STD-003, second user | decided
- PHASE-05 | integration test fault fixed: a fullscreen ended stores `:fullscreen :off`, so the test checks the layer, not the marks | test expectation wrong, behaviour per design | decided
- PHASE-05 | Opus F1, F2, F6 fixed; F4, F5, F7, F9 accepted | minor/nit, no scope change | decided
- PHASE-05 | Opus F8 duplicated fixture setups → CHR-022 | the fix edits existing tests outside the phase | deferred
- PHASE-05 | Opus F3: an unsendable float in a cell makes `fresh-plan` empty, so no tile there can float until the float is tiled; design § "A tile river cannot take" could say so | drift-free consequence of the one failure path; for reconcile | deferred
- PHASE-06 | tree-edit command table drawn by the sub-orchestrator, not Sonnet | the five helpers and every caller were already in context; one file | decided
- PHASE-06 | Sonnet for the tests and VA-1 | contract transcription the controls depend on; VA-1 by charter | decided
- PHASE-06 | `swap-last` gets no explicit tile check | a float focused hits the `edit-focused-window` guard; a float previous leaves the tree (`tree-swap-items`, DEC-188); both tested | decided
- PHASE-06 | review F-1: helper-contract tests through `orrery.commands::edit-focused-window` / `change-selection` added beside the command tests | the commands' model functions are already no-ops for a float, so only a focus-ignoring edit shows the guard; precedent `orrery.commands::edit-selected-container` in t/context.lisp | decided
- PHASE-06 | test row fault corrected (`other-layer-window` from g, history g c b a f → c) | the design's "most recent of the other layer" | decided
- PHASE-06 | VT-2 keywords reached by a fixture assertion (`float-focused-p`) and a test name (`unsendable-float`) | behaviour-stating, no comment keyword | decided
- PHASE-07 | Sonnet for the tests | contract transcription and the EX-5 rewrites, where close instruction-following matters | decided
- PHASE-07 | `render-operations` drops its FOCUSED parameter (unused once the final `:top` goes); every caller updated | design: it "answers show, position and hide, and nothing about order"; arity-only test edits, no expectation changed | decided
- PHASE-07 | one applier `send-raise-operation (wm operation)` beside `send-operation` | render and the applier test drive the list through one function; decides nothing | decided
- PHASE-07 | test-helper moves to fixtures (`layered-wm`, `focused-name`, `primary-seat-focus`, `await-interaction-with`) | second user / load order (STD-003) | decided
- PHASE-07 | VT-4 "a new tile adopted while floats exist" realised as a focused tile (built tiled, not adopted) with a live bar, the raise list sent through `send-raise-operation` rather than `render` (render with chrome needs real shm); render's ordering is covered by the two other VT-4 tests (through `render`, no chrome) and VT-5 | variance for audit; the order claim is tested, adoption itself is not | decided
- PHASE-07 | review F-3: the float test stays in `start-drag`, not `drag-start-site` | design § The pointer names `start-drag`; the predicate is the pure `plan-layer` | decided
- PHASE-08 | Sonnet for the tests and VA-1; Opus for review | contract transcription; VA-1 by charter; review by user ruling | decided
- PHASE-08 | `client-origin` shared by ring and shadow strips; `make-decoration` takes the request function | one origin rule, one decoration maker | decided
- PHASE-08 | two test faults from pi's report fixed (make-window argument order; never-raised expectation) | test bugs, behaviour per design | decided
- PHASE-08 | `test-style` casts no shadow unless given one (Opus F-1) | STD-001: floats under unbound test styles drew make-style's shipped shadow | decided
- PHASE-08 | headless shadow test also tiles the window again (Opus F-2) | design § The shadow's headless list; the riskier protocol path | decided
- PHASE-08 | gate run in a temporary jj workspace at the phase commit; commit excluded a foreign `#:pick-command` export hunk in src/packages.lisp | another writer's in-flight edits broke perturb in the shared tree and are not this phase's | decided
- PHASE-08 | VA-1: `start-drag`'s float check and the layer routing in src/wm/context.lisp flagged as decisions in src/wm/ | design places each there; for audit, not changed | deferred
- post-run | focus-other-layer rebound Super+Shift+v → Super+Alt+v (keymap, README); PHASE-06/EX-5, VA-1, design § Focus and DEC-181 still name the old key → reconcile; ledger variances on C-116, C-134 | user ruling 2026-12-07 | decided
