# IMP-076: Move and swap the raised selection

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Prototype, in the config (2026-12-30)

Built and awaiting the user's trial; promotion follows that. It is the directional swap, the
last part of this item, and it covers `IMP-145` (the same for one window) with one command per
side. The code is in `~/.config/orrery/commands.lisp` ("Swap in a direction"): `swap-left`,
`swap-right`, `swap-up`, `swap-down`, over `swap` and `swap-partner`. The keys are in
`bindings.lisp` under "Move": `Super+Ctrl+Shift+arrows`.

**No new neighbour lookup was needed.** The text below says `plan-neighbour` takes one window.
It now takes a run of them, and `group` already uses it for a selection (`neighbour-on`).

Behaviour, agreed with the user 2026-12-30:

- A window swaps with the window `focus-<side>` would go to; a container with the largest
  container on that side that does not hold it, else the window there.
- The places keep their weights and widths. Focus and outline stay on what moved.
- With no neighbour, nothing, and nothing is said.
- A swap crosses no edge of a float or an embed.

Chosen while building, not yet put to the user in use:

- A folded container (in an accordion) is swapped with whole, so that the focused window does
  not go into the fold.
- A run of several siblings swaps with the one neighbouring window. Its windows share that
  place's weight, loose in the container there.
- A whole embed moves as a container does. A window beside an embed passes over it, to a
  tile of its own tree beyond it, if any.

**Checked** in a scratch image on the test fixtures, with `just check-config` clean: across
columns and back, nested containers, a container with a window, tabs, accordion, strip,
master-stack, weights, a run, the root selected, no neighbour, a float, and in, out of and with
a whole embed. Nothing was loaded into the live session, and no key was pressed.

**Gaps it marks** (DEC-223). Exported by no package: `define-side-commands`,
`edit-selected-item`, `neighbour-on`, `focused-cell`, `selected-run`, `selected-run-windows`
and `selected-embed`, all of `orrery.commands`. Exported by its layer, but not by the `orrery`
facade: `fellow-windows` (`orrery.wm`); `tree-swap-items`, `lineage`, `item-in-tree` and
`container-p` (`orrery.model`).

**For the promotion:** `swap` and `group` start with the same lookup (cell, windows, fellows,
neighbour), so share it. REQ-014's criteria say only that a window can be swapped "with its
neighbour": append one for the direction. Retire the config's copy and its rows, and resolve
`IMP-145` with this item.

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** SL-014 delivered selection move/swap: `edit-selected-item` (`src/commands/commands.lisp:558`), `travel-selection` (`src/model/direction.lisp:483`), `tree-swap-items` exists (`src/model/tree.lisp:1024`). `plan-neighbour` remains window-addressed (`src/model/neighbour.lisp:192`); no directional selection-with-container swap exists. [read]
- **Left:** Container-level neighbour over the published plan and directional swap of the selection with a container elsewhere.
- **Out of date in the text below:** Earlier paragraphs are stale: SL-012 is `done` (not "ready, 0/9"), and `tree-swap-items` exists; the 2026-12-07 narrowing note is correct. [read]


Found in the navigation survey (2026-12-06). `select-parent` / `select-child`
raise a selection and the selection outline is already drawn by chrome
(`outlined-container`, DEC-081), but the only verbs that act on a selection
are `set-rule` and `cycle-rule`. Every structural verb — `move-*`, `swap-next`,
`swap-previous`, `promote` — takes the *focused window*. So the i3 idiom "focus
parent, then move or swap the container" cannot be expressed: the user can
select a pane and look at it, but cannot move it.

Two halves, one design:

1. **Move.** `move-*` names the container the selection stands for when one is
   outlined, else the focused window. `tree-move` already accepts a container:
   `tree-window` excludes only NIL and `:root`, and it starts from
   `(rest (lineage tree item))`. The change is the resolver, not the edit — and
   the resolver must **not** be DEC-073's `edit-through-selection`, whose
   level-0 rule ("a selected window stands for the container holding it")
   would silently turn `move-left` into "move the whole pane". `outlined-container`
   is the right predicate: non-nil only at level 1 and above.
2. **Swap with a sibling.** Free. `tree-swap` given a container goes through
   `edit-holder`, so it swaps *that* container among its siblings, weights
   kept (verified 2026-12-06).
3. **Swap with a container elsewhere.** Not free, and the interesting half:
   `plan-neighbour` (`src/model/neighbour.lisp`) is window-addressed, so a
   directional container swap needs a container-level neighbour over the plan's
   entries, plus a place-and-weight swap of two arbitrary items — which SL-012's
   `tree-swap-windows` (DEC-124) would give if authored over `child-item`
   rather than windows. **Action for SL-012 PHASE-07: make it
   `tree-swap-items`** (SL-012 is `ready`, 0/9 phases; DEC-124's two-`replant`
   construction is already item-agnostic).

Extending the verbs rather than adding `move-selection-*` commands is
deliberate: it needs no new root bindings (already 49) and the selection
outline — already drawn — becomes the "this is what will move" affordance.

Owning requirement: REQ-014. Criteria must be appended (append-only ids); the
slice that takes this also needs a DEC for the fallback and the outline
semantics.

Related: IDE-007 (selection extension across neighbours), IDE-008 (directional
*focus* at the selection's level), IDE-011 (selection-steered insertion),
IMP-048 (insertion hint as a selection kind), IMP-058 (selection survives tree
edits by id).

Note 2026-12-07 (SL-014 close, C-193): narrowed. SL-014 delivered the sibling
half: move, swap, promote, demote, grow and shrink act on the outlined
container (DEC-158, DEC-177). What remains is the directional swap of the
selection with a container elsewhere, which needs a container-level neighbour
in the published plan (`plan-neighbour` is window-addressed).

## The user's trial so far (2026-12-31)

"Current keys seem ok. Not 100% yet, don't use much." Not yet a verdict: the prototype stays
in the config.
