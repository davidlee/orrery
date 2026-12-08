# RFC-003 — identity and ownership audit

Commissioned as the next investigation after the first RFC-003 feasibility
report. Answers one question: **for each existing consumer of a cell or an
occurrence key, which identity does it actually require?**

Method: symbol census over `src/` and `t/` (rg, word-boundary counts), then
reading every consumer that cannot be classified from its signature alone.
Confidence: the symbol counts are exact; the per-consumer classification is
judgement, marked where it is arguable. Sizes are counts of *sites*, not lines.

Vocabulary in this document, after the RFC:

| term | meaning |
|---|---|
| **layout root** | a tree + its floating list: the thing a context owns |
| **mount** | a placement of a root in a cell (rect, order, mode) |
| **cell** | a presentation space, one per workspace per output |
| **context** | a task's membership and arrangement; internal, owns roots |
| **workspace** | the owner of cells; the user-visible grouping (bar) |
| **structural occurrence** | `(root . window)` |
| **realised occurrence** | `(cell . window)`, at most one per cell |

---

## 1. Headline: the coupling is in identity, and the code volume is in tests

Census of the 23 symbols that carry a cell or occurrence key:

| | source | tests |
|---|---|---|
| total sites | **≈ 300** | **≈ 1160** |
| heaviest | `occurrence` 60, `current-cell` 35, `cell-tree` 26, `seat-focus` 24, `context-cell` 23 | `current-cell` 286, `seat-focus` 188, `cell-tree` 154, `occurrence` 108, `plan-placement` 85, `hit-tile` 61, `seat-focus-history` 60 |

Two consequences that revise the first report:

1. **The source refactor is small.** ~300 sites, of which I classify ~70 as
   needing a changed key and ~25 as needing a changed *judgement* (below). The
   rest are mechanical or untouched.
2. **The churn is test churn, and it is concentrated.** Six files carry most of
   it (`t/commands` 55, `t/context` 47, `t/cell` 40, `t/drag-session` 27,
   `t/restore` 26, `t/seat` 15 for `current-cell` alone), and `t/fixtures/wm`
   centralises WM construction. Under STD-002 (tests state behaviour, not
   shape) most of that churn is avoidable by keeping behaviour-preserving
   readers; where it is not avoidable, behaviour genuinely changed.

The first report's "500 call sites, 9.5k checks" was the wrong frame: it
counted checks and summed source with tests, which hid where the work is.

## 2. The codebase already uses one word for two identities

This is the finding the audit starts with, because it is a rename, not a
redesign — and it must happen first, or every later discussion is ambiguous.

| symbol | file | identity it means |
|---|---|---|
| `occurrence-marks`, `with-occurrence-marks` | `model/tree.lisp:789,796` | **structural**: "WINDOW's occurrence in TREE or FLOATING" |
| `occurrence-zoom`, `active-occurrence` | `model/plan.lisp:153,245` | **structural**: a child's marks, the child whose zoom is shown |
| `occurrence` = `(cons cell window)` | `model/focus-history.lisp:15` | **realised**: "one window in one cell" |

`occurrence` in `model/*` means *a child in a structure*. `occurrence` in
`wm/seat` + `model/focus-history` means *a window in a cell*. Both are
load-bearing. The RFC's three-level model needs both, plus focus.

Proposed split, no behaviour change:

- structural → `child` / `leaf` (the code already says `child` everywhere else:
  `tree-child`, `child-item`, `child-marks`); rename the four `occurrence-*`
  helpers that mean structure.
- `occurrence` keeps its meaning as the **realised** pair.
- a new, explicit `root` accessor name where a cell's tree is used as a
  structure (`cell-root`, `plan-occurrence`).

Cost: 14 source sites (`occurrence-marks` 4, `with-occurrence-marks` 3,
`occurrence-zoom` 2, `active-occurrence` 5), doc changes only, plus ~110 test
sites that only rename a call.

## 3. The three keys, and the fourth the code needs

The RFC's table is right:

| identity | proposed key | survives with |
|---|---|---|
| structural occurrence | `(root . window)` | root identity (root = a container, already id-bearing via `stamp-ids`) |
| candidate presentation | `(mount . window)` | mount identity — see §7, probably not needed |
| realised presentation | `(cell . window)` | per-cell uniqueness, guaranteed by elision |

The code needs a fourth, unnamed today:

| **layer** | `(cell . window)` → `:tiled` / `:floating` | `window-layer`, `plan-layer` |

`layer` is currently derived by asking "is the window in the cell's floating
list?" (`window-layer`, `tree.lisp:744`) and it is used as a *judgement* in
commands (`float-focused-p`, `focus-in-layer-order`,
`other-layer-window`). Under mounts it becomes `(root . window) → layer`,
because floats belong to roots (§6). This is one of the 25 semantic sites.

**Elision is what preserves the realised key.** If two mounted roots both hold
window *W*, exactly one presentation is realised: the plan keeps one placement
and marks the other's windows as elided. That is not a fallback — it is the
mechanism that lets `(cell . window)` remain the realised key with no minted
occurrence ids, no change to the seat's focus history and no change to the
saved focus `(context-id . identifier)`. The structural occurrence of *W* in the
elided root still exists and `(root . W)` still names it, which is what a
command acting on a hidden structure needs.

So the audit's answer to "which occurrences survive" is: **both, and elision is
the bridge**. Without elision you would need occurrence ids; with it you need
none.

## 4. Classification of source consumers

Primary identity required, ~300 sites. Overlap is real (a drag needs structure
*and* realised geometry); the primary is what the signature must carry.

### S — structural membership (`(root . window)`, root-scoped)  ~90 sites

Writers are few and already take explicit targets; readers are many and
harmless.

- tree/floating edits, all of `model/tree.lisp`: `tree-insert`,
  `tree-remove-windows`, `tree-set-marks`, `tree-set-weight`, `tree-set-rule`,
  `tree-swap-items`, `tree-group`, `floated`, `unfloated`, `normalise`.
- `wm/cell.lisp` collection writers: `edit-tree`, `edited-tree`,
  `store-edited-trees`, `edit-floating`, `store-collections`, `float-window`,
  `unfloat-window`, `add-floating`, `edit-marks`. **Nine writers, three of them
  slot writes**, all in one 120-line region of one file.
- structural queries: `cell-windows`, `cell-holds-window-p`,
  `occurrence-marks`, `with-occurrence-marks`, `active-occurrence`,
  `active-leaf`, `selection-level`, `edit-through-seat-selection`,
  `change-selection`, `focus-sibling`, `split`, `toggle-zoom`, `move`,
  `edit-focused-window`, `drag-live-p` (`:tree`/`:floating` identity),
  `resize-tree`.
- membership by structure: `window-contexts`, `window-cells`,
  `context-blank-p`, `place-in-context`, `window-arrived`,
  `toggle-floating-in-context`, `detach-from-context`, `forget-cell-windows`,
  `move-to-context`, `move-container-to-context`, `carry-item`,
  `item-to-adjacent`.

### P — candidate presentation (derivation)  ~70 sites

Pure functions of (structure, area, history, style). Already root-agnostic;
they need a mount rect, not a new key.

`item-entries`, `evaluate`, `evaluate-cell`, `replan`, `fresh-plan`,
`fresh-plan` callers, `plan-inputs`, `show-floating`, `show-camera`,
`rule-placements`, `plan-with`, `render-operations`, `raise-operations`,
`shadow-strips`, `resize-edges`, `drag-target`.

### R — realised presentation / realised geometry  ~50 sites

Needs to know what the user actually sees, i.e. the cell's stored plan.

`plan-placement`, `plan-box`, `plan-layer`, `plan-zoom-of`, `plan-current-p`,
`same-tiles-p`, `hit-tile`, `hit-rect`, `click-focus`, `drag-start-site`,
`drag-finish`, `wm-desired-chrome`, `swap-tile-outline`, `outline-arrived`,
`window-size` (chrome and hit geometry), `plan-windows`,
`wm-rendered-cell`, `window-informed-zoom`.

### F — focus  ~60 sites

`occurrence`, `occurrence-cell`, `occurrence-window`, `history-in`,
`history-windows`, `history-append`, `history-drop`, `seat-focus`,
`seat-focus-history`, `(setf seat-focus)`, `take-focus`, `user-focus`,
`remember-window`, `previous-window`, `replace-stored-history`,
`forget-occurrences`, `commit-switch`, `focus`, `focus-in-context`,
`focused-window`, `focus-in-layer-order`.

### O — ownership (which entity holds a cell)  ~40 sites

`context-cell`, `cell-context`, `context-cells`, `current-cell`,
`initialize-contexts`, `add-context`, `remove-context`, `enter-context`,
`switch-to-context`, `find-context`, `trailing-context`, `tidy-contexts`,
`state-snapshot`, `built-focus`, `build-restore`, `install-restore`,
`context-item`.

## 5. The 25 sites where identity is *inferred from presentation*

These are the real refactor. Each currently derives a structural target from
"the current cell" or "the focused window", which is exactly what the RFC says
a command must not do.

| # | site | infers | needs |
|---|---|---|---|
| 1 | `plan-tree` as structural index: `active-occurrence`, `active-leaf`, `show-zoom` | root := plan-tree | plan's structural index |
| 2 | `window-layer`, `plan-layer`, `plan-box` | layer := in this cell's float list | `(root . window)` |
| 3 | `float-focused-p` (guard of 3 commands) | layer := current cell's floats | realised occurrence's root |
| 4 | `focus-in-layer-order` | layer order := cell's tree/floats | root's lists |
| 5 | `focus-sibling`, `change-selection`, `edit-through-seat-selection` | tree := current cell's tree | `(root . levels)` anchor |
| 6 | `selection` (`window levels tree history`) | anchor is a bare tree | root-bearing anchor |
| 7 | `plan-neighbour` | neighbour within one plan-tree | across mounts, by rect |
| 8 | `hit-tile`, `drag-start-site`, `click-focus` | cell := current, plan := stored | unchanged if mounts are disjoint or elided |
| 9 | `drag-live-p`, `drag-target`, `resize-tree` | tree/floats := current cell's | the drag's root |
| 10 | `cell-context` | cell → context (inverse) | cell → workspace, root → context |
| 11 | `context-blank-p` | blank := cell has no windows | blank := context's roots have no windows |
| 12 | `context-item` (queries) | "windows in its context" = cell's windows | context's roots' windows |
| 13 | `window-contexts` / `window-cells` | membership := holds in cell | membership via roots; realisation via cells |
| 14 | `forget-cell-windows`, `remove-context` | removing a context = emptying a cell | dismounting its roots |
| 15 | `move-to-context`, `move-container-to-context`, `carry-item`, `place-in-context`, `toggle-floating-in-context` | destination := that context's *cell* | destination := that context's *root* |
| 16 | `wm-desired-chrome`, `swap-tile-outline` | container outline := in plan-tree | structural index |
| 17 | `state-snapshot`, `built-focus` | saved unit := context → (tree, floats) | workspace → cells → mounts → roots |
| 18 | `initialize-contexts`, `add-context` | a context is born with a cell | a context is born with a root; a cell is born empty |
| 19 | `current-cell` | the current *context's* cell | the active cell = focused output's cell of the current workspace |
| 20 | `window-arrived` / entry policy | placement target = context's cell | context's root (admission stays as today) |

Note 11–13 are **membership-by-cell conflations**. The user's email scratchpad
example fails on all three today: a pad mounted over a context would make
`context-blank-p` report non-blank (tidy rules would keep the empty context),
`context-item` report the pad's windows as the context's, and
`window-contexts` claim the pad's window belongs to the context. That is not a
hypothetical; it is what those three functions say. They must become distinct
queries as the user proposes:

```
belongs-to-context?      window ∈ roots owned by context      (structural)
candidate-for-cell?      window ∈ roots mounted in cell       (presentation)
realised-in-cell?        window ∈ cell's stored plan          (realised)
through-which?           (root, child) — possibly elided      (structural index)
```

## 6. Floats belong to roots — this dissolves the float-layer fork

The first report asked "one float layer per cell, or one per mount?" and
recommended per-cell for cheapness. With roots owning arrangement, the answer
is neither: **the floating layer belongs to the root**, and today's cell is one
root, so nothing changes.

```
today      cell { tree, floats, plan, camera }
proposed   cell { mounts, plan, camera }        mount { root, rect, mode }
           root { tree, floats }
```

Consequences, all favourable:

- `cell-floating` becomes "the active root's floats" — a compatibility reader.
- A pad is a root with floats mounted in **floating mode**: independently
  positioned, stacked, over occupied space. Same evaluator (`item-entries`),
  same float step (`show-floating`), no recursion, and the pad keeps its own
  internal organisation — the user's point 3.
- Moving a root between presentations no longer loses its floats.
- Sticky windows (IDE-017) need no new mechanism: a persistent floating mount.
- The raise order (`focused tile → bars → floats → outlines`) gains one rung:
  tiled mounts, then floating mounts by mount order, then floats within each.

What is *not* free: `floating-windows`, `floating-entry`, `window-layer`,
`lifted-box`, `occurrence-marks` all assume a float's item is a window. Each
needs the container case (they already have one for tiled items). That is a
contained change in `model/tree.lisp` + `model/plan.lisp` — and it is the same
change that delivers "float a container" as a standalone feature, ahead of any
mount work. Worth prototyping alone.

## 7. Do mounts need minted ids?

Probably not, and avoiding it is worth a requirement.

A mount needs: a rect, an order in the cell, a mode (tiled/floating), and the
root it shows. If **a root mounts at most once per cell**, then the mount is
identified by its root's id — already unique, already minted by `stamp-ids`,
already persisted. No new minter use, no new id in the saved format, and
`(mount . window)` collapses to `(root . window)` for every purpose the audit
found.

Two mounts of one root in one cell (mirroring, "show the same structure in two
halves") is the only case that would need mount ids. I would forbid it in M1
and revisit only if mirroring is asked for; the RFC's own non-recursion
discipline suggests the same instinct.

## 8. Ownership: what a context owns, and what the saved format already implies

Today `context` = `(id ordinal name new-window-policy visited-p cell)` — six
slots, one of which (`cell`) is the whole presentation layer.

The saved format has already factored the two halves apart:

```
live-context    = context-facts (id, ordinal, name, policy, visited-p)
                + cell's TREE + cell's FLOATING          ; restart-state.lisp:58
saved-context   = context-facts + saved tree + saved floats
```

So persistence says: facts belong to the context, structures hang off it, one
structure pair per context. The inversion is exactly one level of nesting:

```
format 2   context → (tree, floats)
format 3   workspace → cell(per output) → mount → root(tree, floats)
```

That means three things the first report got wrong about cost:

1. **The saved format changes for mounts anyway.** Adding a list of roots per
   cell is a format bump regardless of whether a workspace entity exists. So
   "introduce the owner now" adds no extra format migration — it reuses the one
   you must pay for.
2. **The ownership inversion is ~40 source sites**, most of them the mechanical
   `context-cell` → `cell-of` shape, plus six functions that must decide which
   entity owns the sequence (`enter-context`, `switch-to-context`, `add-context`,
   `remove-context`, `tidy-contexts`, `trailing-context`).
3. **Doing it twice is the expensive option**, as the user argued. If the
   inversion is accepted in principle, M0/M1 should carry the thin workspace
   entity — 1:1 with context, no user-visible change, `desired-workspaces`
   reading workspaces instead of contexts.

The open question is not "is there product justification for composite
workspaces". It is: **which entity owns the sequence rules** — MRU order, the
blank-context invariant, tidy/collect, per-context new-window policy, the bar's
coordinates. Today those are all context properties (DEC-091/099/104). Under
the inversion they must be split, and the RFC does not say how. That is the
decision to make before M1, and it is a one-page answer, not a feature debate.

## 9. Cost model

| work | source sites | semantic (not mechanical) | tests affected |
|---|---|---|---|
| M0a vocabulary split (`occurrence` → child/leaf) | 11 | 0 | ~110 (renamed call only) |
| M0b roots as named structures (`cell-root`, root-bearing selection anchor) | ~25 | 8 | ~200 |
| M0c plan structural index (`plan-occurrence`, incl. elided; `plan-placement` stays) | ~20 | 5 | ~150 (`t/plan`, `t/properties`) |
| M0d membership vs presentation queries (belongs / candidate / realised) | ~12 | 3 | ~60 |
| M0e format 3 shape (workspace → cell → mount → root), no mounts yet | ~15 | 0 | ~40 (`t/restore`) |
| M1 mounts, 1:1, floats on roots | ~30 | 6 | ~120 |
| M2 multi-mount, elision, floating mounts, pads | ~35 | 8 | ~150 |
| M3 arranged mounts + cross-mount manipulation | ~25 | 10 | ~120 |
| M4 multi-output + global realisation arbitration | unknown | unknown | — |

Sizes are estimates from the census, not measurements. The pattern: **M0 is
most of the semantic work and none of the behaviour change**; M1–M3 are then
additive. That supports the user's staging, with the amendment that M0 should
carry the vocabulary split, the membership/presentation separation, and the
workspace entity, because all three are decisions that get *more* expensive
after mounts exist.

## 10. Where I still disagree with the review

**The compatibility reader for `cell-tree`.** Agreed as a migration technique,
disagreed as a destination: structural mutation must take roots (below). But
the evidence is better than "it is a shim": the writers are nine functions in
one file, and two of them (`edited-tree`, `store-edited-trees`) already take
explicit targets and return explicit values. The pattern exists; it needs
generalising from "two cells" to "any two roots". `cell-tree` can then remain a
*reader* indefinitely without implying "structural operations follow focus".

**Elision vs structure.** The user's point that two structural occurrences exist
even when one presentation is elided is right and important, and it is what
makes `plan-occurrence` necessary. It does not, however, require occurrence ids:
`(root . window)` distinguishes them, because a window occurs at most once per
root (REQ-037, unchanged).

**Link.** With roots first-class, `Link` is "attach this window to that root",
which already exists (`place-in-context`, `window-arrived`). The only new
operation the audit finds is **mount/dismount** (a root into a cell). I would
delete Link from the RFC as a distinct verb.

## 11. Open questions for the RFC author

1. Which entity owns the sequence rules (MRU, blank, tidy, per-entity policy)?
2. Does a root mount at most once per cell? (I recommend yes; it removes mount
   ids entirely.)
3. Is elision resolved by mount order (deterministic, first wins) or by
   recency (the most recently focused structural occurrence wins)?
4. Do floating mounts stack above *all* tiled mounts, and do their roots'
   floats stack above other floating mounts' roots? One order, or two lists?
5. Is a cell's camera per cell or per root? Today it is the cell's, and a
   scrolling strip is a root's rule — so per root, unless a mount inherits.
