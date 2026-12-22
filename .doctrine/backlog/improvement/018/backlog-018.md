# IMP-018: tree-cycle-weight: step a child's weight through a preset list

## Where it stands (2026-12-23)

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
