# Notes SL-016: Floating core: per-window fractional boxes above the tiles, published in the plan

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-07 · design/reviewing (run revision 60) · 982ec92b

### Produced

- DEC-180..DEC-192 (accepted); REV-018 (done; REQ-016 criterion 4)
- IMP-092, IMP-093, IMP-094 (new); IMP-091, IMP-052, IMP-004, IMP-090,
  QUE-004 (noted)
- RV-071 (the design review pass; opened on entering reviewing)
- design.md sections: Overview, State, The plan, Focus and commands, The
  toggle and placement, Stacking and render, Zoom, Membership, context
  moves and the pointer, The shadow, Verification, Code impact and
  governance (all eleven)

### Learned

- Drafting choices and Codex review dispositions: the dated sections below

### Open

- RV-071: F-2, F-4..F-8 verified. F-1 re-answered after Codex's contest
  (prose narrowed), awaiting the raiser's verify. F-9 is routed `control`:
  its criterion lives on the ledger; `/plan` transcribes it, and it is
  verified after `slice phases`.
- Runbook steps review.scope, review.selectors, review.passes are discharged.
  Left: the user's section reviews (all eleven), `review-disposed`,
  `design-accepted`.
- The plan should carry the two shipped bindings as a VA criterion (see the
  seventh-pass section below), and weigh deriving `style-with`'s slot list
  from the struct (RV-071 F-9).
- The older decision records (DEC-180, 181, 183, 185, 186, 187) are refined by
  later ones and by the review, and are not edited; the design states the
  refined form. Reconcile decides whether to amend the records. DEC-025 and
  ADR-004 section 4 are now in the reconcile list (RV-071 F-2).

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

