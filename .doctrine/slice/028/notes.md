# Notes — selection mode: a span of siblings groups into a container

Running log for the prototype run. A fresh agent reads this first; `design.md`
holds the decisions, `plan.md` the steps.

## Prior to any code (2026-12-11)

The sketch was checked against the model before anything was written: `tree-group`
on a container member, `arrived-selection`, `selection-outline`, the union of
item and strip rects, and `tree-sibling`'s missing `:wrap`. Findings are in
`slice-028.md` § Context and `design.md` § 7; the four that changed the sketch:

1. **The span can be a selection plus a range** (`design.md` § 2). It wraps the
   seat's selection instead of copying its four slots, so `selection-level`'s
   identity guard is reused verbatim and lifetimes stay separate (a selection
   persists, a span dies).
2. **The anchor is the selection, not the focus**, after the user's ruling on
   climbing: `Super+i` raises, then the mode spans the raised container's
   siblings while the focus stays put. That makes a raised selection a span of
   one member, and the mode opens with nothing new on screen.
3. **`< 2` gates the action, not the selection** (user, same turn): a one-member
   span is legal and silent at commit, because the same mode is where
   `split-neighbour` would later live.
4. **The preview is the selection outline** (user: "while spanning it'd be good
   to show the selection"), so `selection-outline` starts taking a rect and the
   container→rect step moves out of it.

Settled with the user before code: `Super+/` enters; a span inside a `tabbed`
parent is allowed (the tabs are the children) and inside `overlay` refused (no
bar, every child in the whole tile, so the span would be unseeable); leaving is
`leave-mode` via `Escape`/`space`/`Ctrl+g`, a click ending it through the same
stale-at-read guard; partial same-rule nesting allowed, its doubled gap judged
by the live look.

Not probed yet, deferred to code: whether the group's members move when the nest
carries gaps (`:inner-gap`, `:nested-gap` in the user's config), and how a span
inside a tab should look (member rects there are unpublished — the gap in
`design.md` § 6).

## Second review, before code (2026-12-11)

An outside review of the sketch raised three structural faults and two small
fixes. All five were reproduced here against the model before the sketch changed;
none was taken on assertion.

1. **`selection-level` is not a liveness test.** It answers `0` for a selection
   that applies at level 0, for a stale tree and for a stale history. The sketch's
   "wrap the selection and reuse `selection-level`" was therefore broken for the
   ordinary case, a window-level anchor. Extracted `selection-applies-p`; the span
   reads through it (`design.md` § 2).
2. **`arrived-selection` names the wrong container when the group sits inside a
   container of the same windows.** Probed, `(share-h () (tabbed () a b) d)` with
   both tabs spanned and committed to `share-v`:

       tree             (share-h () (tabbed () ((share-v () a b) 2)) d)
       arrived-selection  level 2 -> the tabbed
       the group          level 1 -> the share-v

   So the commit names the anchor's parent in the new tree instead. The sketch's
   earlier claim that `arrived-selection` "is exactly" the new group was true for
   the accordion witness and false in general.
3. **A mode swap bypassed `leave-mode`**, so a sticky keymap could outlive its
   span; and a click changed the focus history, killing the span at read while
   leaving the keymap up. `enter-mode` now leaves the mode first; the click path
   leaves it when a span is live. One clearer, in `leave-mode`.
4. `"Super+/"/` does not parse (`parse-key` answers nil); the binding is
   `"Super+slash"`.
5. `(mapcan #'tree-windows items)` signals on a leaf — `tree-windows` requires a
   container. Hit in this session's own probe script before the reviewer's note.

**Reshaped, not just fixed.** The reviewer's fourth point — a bounding box over
`a` and `b` in `(master-stack () a b c)` encloses unselected `c` — killed the
union preview. The span now draws **one box per member** under `(:span i edge)`
keys, so there is no bounding box, no `rect-union`, and no honest-layout test to
write. The seam a bounding box would have avoided is the cost, and the live look
is the judge.

**Also settled with the user in the same breath:** monocle is not refused
("expect the user to deal without visual feedback"); the coincident boxes claim
nothing false. A tab-bar highlight for the spanned tabs is a follow-up card, not
this cut.

**Narrowing** is now decided rather than left open: the arrow that points at an
end which is not the anchor pops it, so no extra state and no second meaning for
the arrows.

## Implementation (2026-12-12)

**Superseded in part** by the RV-119 and RV-120 rounds below: `%span`,
`start-selection`, `commit-span`, the six `span-<rule>` commands,
`styled-rect-outline`, `span-outline`, `span-key`, `container-outline-rect`,
`shown-window-rect`, `shown-container-rect` and `rects-bounds` no longer exist.
This section records what was built then, not what is there now.

Steps 1-5 of `plan.md` are done and green; step 6 is the user's live probe and
step 7 the harvest. `just gate` (unit suite, `lint: 0 warnings`), `just perturb`
(POL-002) and `just integration` (headless river, real foot windows) all pass.

**What landed.** `selection-applies-p` extracted in `src/model/selection.lisp` and
`selection-level` reading through it. `src/model/span.lisp`: `seat-span`
(selection + cursor), `run-between`, `span-anchor`, `span-items`, `span-extended`,
`span-grouped` — no second identity guard, and no state beyond the cursor. A
`seat-%span` slot with `peek-span`/`store-span` in `src/wm/seat.lisp`.
`tree-sibling` takes `:wrap` (default t, so every existing caller is unchanged).
`src/commands/commands.lisp`: `start-selection`, `span-forward`, `span-backward`,
`commit-span`, and the six `span-<rule>` commands from `define-span-groupings`
beside `define-side-commands`; `selection-mode`'s keymap and its
`"Super+slash"` binding in the root keymap. `leave-mode` clears the span (the one
clearer), `enter-mode` leaves a mode before entering the next, and the click path
leaves a live span. `tree-group`'s docstring stopped calling its members windows;
`already-grouped-p`'s too.

**The preview.** `chrome.lisp`: `styled-rect-outline` holds the style, width,
colour and no-room rules once, for one rect keyed by its caller; `selection-outline`
frames a container's entry rect through `container-outline-rect`, and `span-outline`
frames a list of member rects, owning the index for `span-key`. Members resolve through
`shown-item-rect`: a window to its item or folded strip (`shown-window-rect`), a
container to its entry rect or to the box of the strip it stands by
(`shown-container-rect`, `rects-bounds` in `geometry.lisp`). `desired-chrome`
takes `:span-items`, the run's items, and draws them in the selection's place.

**Where the code differs from the sketch, and why.**

- The container→rect step is `container-outline-rect`, not `visible-container-rect`
  (§ 5), and the shared shape is a third function, `styled-rect-outline`, rather
  than `selection-outline` taking a rect: the selection's four strips and a span's
  many boxes differ only in the key function, so the width, colour and no-room
  rules are written once — and the index a span needs stays in the span's own
  loop, not in the shared seam.
- **The value holds a cursor, not a list** (§ 2). The run is derived between the
  anchor and the cursor, so the step cannot splice a list into an inconsistent
  order and narrowing needs no rule beyond "move the end". `item-windows` was not
  needed: the commit and the preview take items.
- `desired-chrome`'s `:span` is the run's **items**, not its windows. That is what
  makes § 5's "a container: its visible entry rect, else the box of its strip"
  possible at all; flattening to windows first would have drawn one box per window
  inside a spanned container, which says "these windows" where the tree says "this
  container".
- `tree-group` needed **no** behavioural change: it already takes containers as
  members and as the anchor (`check-type tree-window` admits any non-nil,
  non-`:root` object). `a-span-over-two-containers-groups-them` pins it, so the
  raised-anchor path cannot regress into a window-only assumption.

**Facts worth keeping.** A style with `:selection-width 0` (as `test-style`'s zero
style and `barred-style` default to) draws no outline at all, so span witnesses
need `(barred-style :selection-width 2 :selection-colour *outline-colour*)`.
`equal` on rect structs is `eq`, so rect comparisons in tests go through
`rect-box`. `t/chrome-headless.lisp` already had a one-argument `item-box`; the
test helper here is `shown-box`. `scripts/perturb-defaults.lisp` now lists
`selection-mode` among the shipped keymaps it empties — and the two tests that
read the shipped bindings (`"Super+slash"` in the root map, the mode's letters)
were dropped, since POL-002 forbids a test that reads shipped config: a
misspelled key or target is caught by `defkeymap`'s load-time warning, and the
letters are the user's live look.

**Open for the live probe (step 6).** The seam between two members' boxes, where a
union would have been smooth; whether a spanned container member now reads as one
block (it should); a span inside a `tabbed` parent, where only the active pane has
an item rect; a span inside `overlay` (coincident boxes); a partial same-rule span
and its doubled gap; a one-item commit; `Super+i` first and a span at the raised
level; a click mid-span.

## The live probe, first finding (2026-12-12)

**The boxes were drawn and never seen.** `spans` items were keyed `(:span i edge)`,
a kind `raise-operations` did not name, so they kept whatever z-order creation
gave them: under the bar and ring surfaces. A bar's surface covers its whole
frame, so with `inner-gap 0` nothing showed at all; with gaps the boxes were cut
at every seam they shared with a bar. The user's reading — "render it in the same
layer as the `Super+i` selection, z above everything" — is the fix:
`raise-operations` now raises the selection's strips, then a span's boxes, then a
drag's, the interaction outlines sharing one raise priority. `a-spans-boxes-are-
raised-with-the-selection-outline` pins it.

Worth keeping: the selection outline is not merely "chrome appended last" — every
`desired-chrome` item is a shell surface, and bars deliberately own their seams
under unfocused rings, so ordering in the list buys nothing. What puts a strip on
top is the raise pass, and any new chrome kind that must be seen needs naming
there or it will be invisible by default.

## Code review (RV-119, 2026-12-12)

Two passes over the landed implementation, one on idiom and shape (`coupling`,
duplication, test helpers), one on edge cases, both read-only: eight findings, none
blocking (RV-119). Every claim was re-run here before disposition, and two did not
survive: the raised one-item fixture's stated cost was wrong (deleting the commit's
`(or kept selection)` fallback fails two tests in that file, so the fallback *is*
covered — only the one assertion was vacuous), and the root-nesting finding was
reproduced exactly.

**What the round changed.** `span-of` in the model replaces the five reads and the
re-test `start-selection` was built from, and it keeps the fallback to the focus
when the seat's selection is stale; `make-seat-span` and `seat-span-selection` are
private again. The outline seam is one style-aware single-rect renderer,
`styled-rect-outline`, with the span owning its index — `rect-outlines` and
`rect-selection-outline` both went. `define-span-commands` takes plain rule names
and interns in `orrery.commands` explicitly (the rule symbols are `orrery.model`'s,
so deriving the package from them would have defined the commands in the wrong
one). `desired-chrome`'s `:span` became `:span-items`, and `chrome-key-kind`'s
enumeration now names every kind in use. In `t/chrome.lisp` one key helper and one
span plan builder replace two of each; in `t/span-commands.lisp` the raised
one-item fixture raises from `b` and asserts the span started; `t/span.lisp` gained
the backwards-grown narrowing step and three `span-of` tests.

**Three responses were amended after the user's adjudication.** Root nesting stays
(F-1: no span-only no-op, the cost documented instead); the fixture raises from `b`
because raising from `a` selects the root, where the mode never starts (F-3); the
model factory is named `span-of` and the test helper becomes `wm-span`, since the
test package uses `orrery.model` (F-4).

## RV-120 fix round and close (2026-12-11)

All seven findings fixed in `48804164` and verified; gate, integration and
perturb green. The user closed the slice with the prototype kept in place. The
README is the durable document; `design.md`, `plan.md` and the notes above
record the run, under names the fix round retired (`span-outline`, `%span`,
`start-selection`, the six `span-<rule>` commands).

Behaviour the round changed: `start-selection` is `start-span`; span grouping
is `(group-span rule)`, not on the socket; a context switch leaves the mode of
a pending switch or span; a root-only rule is refused and the span stays.

## Review of the RV-120 round (2026-12-12, after the close)

Read `f1ac832f`, `48804164` and `a6274b29` against `design.md`, and re-ran the
gates on the committed tree: unit 12 857 checks, 0 failures; `lint: 0 warnings`;
integration 1 098 checks, 0 failures (84.1 s, over its 75 s budget — CHR-027);
`just perturb` `all: pass` (POL-002). No blocking fault found; the seven findings
are closed in the code as raised, and the dispositions hold.

Checked past the tests:

- **One outline kind is structural, not cosmetic.** `raise-operations` ends with
  `(raised '(:selection :swap))`, so the live probe's failure — boxes drawn and
  never raised — has no expression left: there is no second kind to forget.
- **`span-of` stores a `selection-of` for the anchor through the focus**, not the
  seat's own selection. One window, tree and history either way, so the guard's
  verdict is unchanged, and a raised selection still spans its container's
  siblings (t/span.lisp, t/span-commands.lisp).
- **Grouping at the run's first member is the same tree.** `group-children`
  inserts the group at the member child's index and sums the member children's
  weights, so for a contiguous run every member names one result.
- **`end-gesture` leaves a mode it does not serve up**: a resize or shape in
  progress survives a click, as it did before.

**One behaviour the round changed is pinned by nothing** (RV-120 F-5 said so): a
span member that is a window *inside a folded container* used to resolve to that
container's strip — the same box once per member — and now resolves to nothing,
which is what design § 5 asks (a member the picture does not show takes no box)
and what `a-member-the-picture-does-not-show-takes-no-box` pins for a buried tab.
The folded-window case wants a test in `t/span-chrome.lisp`; left for a quiet
tree, since the working copy was mid-refactor.

Small things left, none worth a change: `group-span` reads `(current-span)`
twice; `outlined-items` falls through to the selection's outline when a live
span's run reads nil (`span-items` and `outlined-container` share the guard, so
that branch cannot be reached in practice); `selection-outline` rebuilds
`plan-item-rects` per member inside the loop it was already in.
