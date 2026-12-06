# Tree shaping commands

## Context

A navigation survey (2026-12-06) compared orrery's bound commands against i3,
sway and xmonad. Two findings shaped this slice.

**The selection has no structural verbs.** `select-parent` / `select-child`
raise a selection, chrome already draws its outline (`outlined-container`,
DEC-081), and DEC-073 already decides the semantics a container-level command
follows — "act on the selection's container, keep the selection, lower the
level by any lineage shortening". Two edit entry points implement that in
`src/commands/commands.lisp`: `edit-selected-container` (a container-to-container
function, used by `set-rule` / `cycle-rule`) and `edit-focused-window` (an item
inside its container, used by `move-*`, `swap-next`, `swap-previous`,
`promote`). Every *movement* verb has only the second. So i3's core pane idiom
("focus parent, then move or swap the container") has no equivalent: the user
can select a pane and look at it, but cannot move it.

**Whole families of cheap ordering verbs are absent.** The tree supports
reordering within a container (`move-child` with `:first`, `:last`, `:swap`),
but only `tree-swap` (siblings, no wrap) and `tree-promote` (to first) expose
it. There is no rotate, no mirror, no equalise, no wrap.

What makes this a slice and not a wish list: every candidate below is a pure
edit over primitives that already exist — `lineage`, `neighbour`,
`reorder-window`, `replace-children`, `edit-selected-container`, `edit-tree`,
`focus-window` — plus a nullary `defcommand`, as `swap-next` and `focus-next`
already are. The tree edits are already item-agnostic (verified by reading
`src/model/tree.lisp` and `src/model/direction.lisp` on 2026-12-06):

- `tree-window` excludes only NIL and `:root`, so a container passes as a
  target;
- `tree-move` starts from `(rest (lineage tree item))`, so given a container it
  moves that container among its parent's children and climbs beside it;
- `tree-swap` / `tree-promote` go through `edit-holder`, whose `fn` receives the
  holding container and the child struct whose item is the target, so given a
  container they swap or promote *that* container among its siblings.

So container movement needs no new tree edit at all. What is missing is the
resolve step — which item the command names — and the registrations.

## Scope & Objectives

1. **The raised selection takes the movement verbs.** `move-*`, `swap-next`,
   `swap-previous` and `promote` name the container the selection stands for
   when one is outlined, and the focused window otherwise. Two shapes:
   - **A. Extend the existing verbs** (preferred) — no new commands, no new
     root bindings; the selection outline, already drawn, becomes the "this is
     what will move" affordance. Costs a semantic change to four shipped verbs
     and a REQ-014 criterion.
   - **B. Add `move-selection-*`** — leaves the old verbs alone, but doubles the
     verb surface and needs four more bindings for the same idea.

   DEC-073 already decides the *category*: a container-level command acts on
   the selection's container and keeps the selection. But its level-0 rule —
   "a selected window stands for the container holding it", so levels 0 and 1
   reach the same container — is right for `set-rule` and **wrong for
   movement**: applied naively, `move-left` with no selection would move the
   whole pane instead of the window. The movement resolver must therefore read
   `outlined-container` (non-nil only at level 1 and above, and only with a
   focus) and fall back to the focused window, not reuse
   `edit-through-selection` (see OQ-1).
2. **Sibling focus stepping**: `focus-next-sibling` / `focus-previous-sibling`
   step focus among the siblings of the focused window's own container,
   wrapping. Today `focus-next` walks the whole tree depth-first and leaves a
   container at its ends, so a `master-stack`'s master and stack are not a
   cycle.
3. **Container shaping on the selection**: `rotate-forward` (first child to
   last), `rotate-backward`, `mirror` (reverse child order, which is also the
   cheapest route to a master on the right) and `equalise` (every child of the
   container to weight 1). These are container-to-container edits, so they go
   through `edit-selected-container` exactly as `set-rule` and `cycle-rule` do:
   DEC-073's semantics apply unchanged, level 0 reaches the container holding
   the focused window, and the root is reached with no focus.
4. **`demote`**: the focused window to last place, the mirror of `promote`.
5. **Wrapping sibling swap** (IMP-079): one `:wrap` keyword through
   `swap-position` and `tree-swap`, which `neighbour` already supports. Folded
   in unless design finds it muddies the verb semantics. It also removes a wart:
   `tree-promote` reaches first place by swapping with the second child when
   already first, so promoting twice toggles the top two.
6. **Default bindings** for every new command, per REQ-004's "every command is
   reachable from a key binding". Must not collide with SL-012's shipped
   pointer bindings or its `Super+Shift+Tab` (`swap-last`).

## Non-Goals

- **Directional window swap** (`swap-window-left/right/up/down` over the
  plan). It is cheap *once* SL-012 PHASE-07 lands `tree-swap-windows`: four
  registrations over `plan-neighbour` plus that edit. Deferred to keep this
  slice free of a dependency on an unstarted slice.
- **Swapping the selection with a container *elsewhere*** (a direction rather
  than a sibling). Swapping with a sibling is free — `tree-swap` given a
  container does exactly that — but a directional swap needs a container-level
  neighbour in the published plan, which today is window-addressed
  (`plan-neighbour`). That is IMP-076's other half.
- **Moving a container to another context** (IMP-077): context membership is
  per-window, and a container is cell-local structure. Real design.
- Tab stepping (IMP-032), weight presets (IMP-018), marked/named windows
  (IDE-002, IMP-058), master-stack master position and entry (IMP-080),
  urgent focus (IMP-078, blocked on river), floating (IMP-053), directional
  focus between containers at the selection's level (IDE-008), selection
  extension (IDE-007), selection-steered insertion (IDE-011).
- Changing what the selection outline looks like, or where it sits in the
  chrome stack.

## Affected surface

- `src/model/tree.lisp` — the new pure edits (`rotate`, `mirror`, `equalise`,
  `demote`, optional swap wrap); possibly an item-level swap.
- `src/model/selection.lisp` — reading the selected container as an edit
  target for structural verbs (currently only `edit-through-selection` and
  `outlined-container`).
- `src/commands/commands.lisp` — the nullary commands, the `define-side-commands`
  registrations where a family is directional, and `*root-keymap*`.
- `src/packages.lisp` — exports.
- `t/tree.lisp`, `t/commands.lisp`, `t/context.lisp` — behaviour tests;
  `t/fixtures/` if a fixture earns its place.
- `README.md` — the default key table.
- `scripts/perturb-defaults.lisp` — only if a new perturbation row is needed
  (DEC-125 argues the keymap-root row covers bindings).

## Risks and open questions

- **OQ-1 (the movement resolver).** DEC-073 settles the category but its
  level-0 rule would change what `move-left` means. Options: (a) a refinement
  decision — movement verbs read the outline only, level 0 is the focused
  window (recommended); (b) amend DEC-073 so container-level commands name
  their target policy; (c) restrict the change to level ≥ 1 and add
  `move-selection-*` for the rest (rejected: duplicates the surface). Whichever
  is chosen, a REQ-014 criterion is appended (criteria ids are append-only).
- **OQ-1b (shape).** A or B above. Recommendation: A.
- **OQ-2 (wrap default).** Does `swap-next` wrap unconditionally, or does the
  user choose? `tree-swap`'s "no wrap" is documented behaviour from SL-003.
- **OQ-3 (rotate and the active child).** In a `tabbed` or `overlay` container
  the visible child comes from focus history, not order; rotating changes the
  tab bar but not what is shown. Is that acceptable, or should rotate also move
  focus?
- **OQ-4 (equalise scope).** One container, or the whole subtree below the
  selection? Both are trivial; the second silently rewrites many weights.
- **OQ-5 (root behaviour).** With no focus `selected-lineage` yields the root,
  so container shaping reaches it for free — but moving the root is meaningless
  and must be a no-op that returns the same tree, not an error.
- **RSK (lineage *lengthening*).** RSK-011 is resolved and
  `selection-in-tree` handles the stale-tree stamp; `selection-shortening`
  handles a collapse. Neither handles the other direction: moving the selected
  container *into* a sibling container, or climbing beside it, changes the
  depth of the focused window's lineage, so the stored level no longer names
  the same container. `climb-beside` additionally rebuilds the ancestor, so the
  selection's container may be a subtree the edit replaced. This is the main
  correctness risk in the slice and deserves a test of its own: two consecutive
  presses must keep the same container selected.
- **Binding budget.** `*root-keymap*` holds 49 bindings. Six new commands need
  keys without colliding with SL-012's additions; the user's taste decides.

## Verification and closure intent

- Unit tests state behaviour, not shape (STD-002): a three-child `share-h`
  rotates to a given order; mirror twice is the identity; equalise makes the
  plan's widths equal; focus-sibling wraps from the last child to the first;
  moving a selected container leaves every leaf and every weight intact.
- No-op paths return the same tree by identity (`eq`), as every tree edit must.
- The selection survives two consecutive geometry-changing presses (RSK above).
- Binding tests: each new command is bound and reaches its command
  (REQ-004); SL-012's bindings are untouched.
- `just lint` with zero warnings (POL-001), `just test`, `just integration`,
  `just style-independence`, and the default-perturbation run green (POL-002).
- REQ-014 gains criteria for the new behaviour; REQ-025 is checked for the
  container-move criterion it may already imply.

## Summary

Cheap, self-contained, no new model concept: the selection finally gets
structural verbs, and four one-container ordering edits (`rotate` both ways,
`mirror`, `equalise`) plus `demote` and a wrapping sibling swap round out the
"reshape it by hand" surface PRD-001 §2 already promises. The interesting
question is only whether the selection verbs extend the shipped commands or
add new ones; the rest is a function and a binding each.

## Follow-Ups

- **SL-012 PHASE-07:** author the place-and-weight swap as `tree-swap-items`
  over `child-item`, not windows. DEC-124's two-replant construction is already
  item-agnostic; doing it now costs nothing and hands IMP-076 its directional
  container swap. Not a blocker for this slice.
- Filed from the survey: IMP-076 (selection takes move and swap), IMP-077
  (container to context), IMP-078 (urgent focus, blocked on river), IMP-079
  (wrapping sibling swap), IMP-080 (master-stack position and entry), CHR-018
  (DEC-011's keymap is stale).
- RFC-002 (navigation and manipulation ergonomics) sequences this slice against
  SL-012, SL-013 and the backlog items above.
