# IMP-018: tree-cycle-weight: step a child's weight through a preset list

## Done (2026-12-23)

Agreed sketch with the user, then built TDD:

- Presets are **shares**, not raw weights: `*share-presets*` (default
  `(1/3 1/2 2/3)`), distinct rationals in (0, 1). Command `cycle-share` on the
  selection (a run as one item, via `edit-selected-item`); pure
  `tree-cycle-share` in `src/model/resize.lisp`.
- The new weight is `s·O/(1−s)`, O the weight of the open siblings that divide
  the space (`weight-sharers-of`, shared with `trade-edge`), so only the item's
  weight changes.
- Applies only where weights divide the axis: `shares-by-weight-p` (an axis,
  not weightless, edges by `default-move-edge`). Strips, tabs, overlay,
  accordion and master-stack are left alone; strips have `cycle-column-width`.
- `preset-list-p` (tree.lisp) now backs both preset validators.
- Docs: `docs/layout.md` § The built-in rules, "Preset shares". No default key.

Follow-up, deliberately not built: a per-container `:shares` param, as `:widths`
is for strips. No demand yet; params are stored per rule, so it would be lost
from view on a rule cycle. Adding it later is one `getf` fallback in
`tree-cycle-share`. Master-stack side columns, whose windows do share by weight,
are also out of scope.

## Where it stood (2026-12-23, before the work)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** no `tree-cycle-weight` in `src` [read]; `tree-set-weight` exists (`src/model/tree.lisp:1135`) [read]. SL-034 done adds `tree-cycle-column-width` (`src/model/builtin-rules.lisp:379`), `*column-width-presets*` and `cycle-column-width` (`src/commands/commands.lisp:21,969`), tests (`t/commands.lisp:475`) [read].
- **Left:** Generic per-child weight/share cycling for any container; SL-034 only covers `run-h` widths.
- **Out of date in the text below:** last section stale: the config prototype was promoted as `cycle-column-width` with per-column `:widths`; the per-child preset case is now proven for strips (width param, not share/weight).

Raised by the user during the SL-003 design (2026-12-04).

A pure edit `tree-cycle-weight` that sets a child's weight to the value
after its current one in a list of presets, wrapping at the end, and
taking the first preset when the current weight is not in the list.

Open before this can be built:

- There is no way yet to define the set of presets (a documented variable,
  a rule trait or a container param are the candidates).
- Whether a preset is a raw weight or a share of the container. Weights are
  relative to siblings, so "half the container" is not a fixed weight;
  umbriel's `setHeightFraction` (`src/layout/master.cpp:1001-1021`) rescales
  a row's weight against the others to reach a target share.

Builds on SL-003's `tree-set-weight`.

## What the config prototype marks (2026-12-11)

Cycling a scrolling strip's column width needs none of this: `run-h` reads
`:width` from the root's own run-h entry and every column reads that one
number, so `strip-width-cycle` in `~/.config/orrery/init.lisp` steps the
**root's param** through `*strip-widths*` (1/5, 1/4, 1/3, 1/2, 2/3) and all
columns resize together. One preset list, one param write, no weights.

So the preset-list UX has a working form; what remains unproven is the
per-child case, where the list must express a *share* of the container rather
than a weight, and where the current weight may not be in the list (both open
questions above survive). A config prototype of that is cheap once the share
question is answered: `edit-tree` + `tree-set-weight`.
