# IMP-051: Geometry algebra: one per-axis fold with share/run/place rules; named layouts as presets over it

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Groundwork in place (not this item):** Mechanical pieces exist: `split-weighted` (`src/model/geometry.lisp:52`), `share-h`/`share-v` via `shared-extents`/`split-weighted` (`src/model/builtin-rules.lisp:45-80`), `run-h` and camera (`builtin-rules.lisp:360`, `plan.lisp:1080`). `master-stack` still splits rects by hand (`builtin-rules.lisp:239-252`); no `place-axis` fold or rule-as-data presets; tests only unit-check `split-weighted`. [read]
- **Left:** Build the unified per-axis share/run/place fold, named layout presets, and per-rule property tests.


From `docs/GLIVER-VS-ARGEN.md` §5.14, re-read against the tree as built.

The geometry core is one algebra. `split-weighted` (`src/model/geometry.lisp`)
divides a span in proportion to weights; `share-h` / `share-v` are wrappers over
it; `master-stack` splits rects by hand and recurses into `share`; `overlay` and
`tabbed` hand-place. Three of the four layouts still to be built are the same
algebra again — columns (REQ-011) is `share-h`, grid 2×2 (REQ-012) is `share-v`
of two `share-h`, master-stack is a preset over both — and each will otherwise
arrive as another hand-rolled rule with its own resize and direction-handler
copies. Only scrolling (REQ-013) needs something new.

The two rules that are missing, from the note:

```
place-axis(rule, parent-extent, children) -> [(offset, extent)]
  share : total = Σw; extent = w/total × parent; offset = prefix sum
  run   : extent = own length; offset = prefix sum + gaps, then − camera
  place : extent = own; offset = own, clamped to parent
```

`run` is `share` whose sum is no longer bounded, so the parent stops being a
bound and becomes a viewport; that single change is what forces a camera. A
scrolling strip is then `run` on the main axis with a camera, `share` across it
— not a separate algebra. Grid's spare cells are the note's *spacer child*: a
child that consumes a share without holding a window (REQ-025 collapses empty
containers, so the rule must place three children into a four-cell grid itself).

Work this item proposes:

- one per-axis fold, with the rule named as data and the three rules implemented
  once, in L1;
- property tests per rule — `share` children exactly cover the parent, `run`
  children tile a strip that may exceed it, `place` children sit inside it;
- named layouts as presets: attach policy, rule per axis, camera target;
- keep the named rule symbols so `set-rule`, `cycle-rule` and the direction
  traits (`:step`, `:beside`, `:entry`) address layouts as they do today.

What it costs, stated plainly in the note: one node type with three rules risks
becoming three algebras in a hat, with rule-specific invariants (`Σw = 1` for
share, camera clamp for run, usable clamp for place) checked in one place.
Property tests are the answer; complexity is relocated, not reduced.

Not in scope here: pane capacity and master layouts as composed trees, which is
IDE-003 and needs an ADR revision for persistent empty panes. This item changes
the rule vocabulary, not the container model.

Trigger: before REQ-011, REQ-012 or REQ-013 is designed. After them it is three
copies to reconcile.

## Relations

- `after` IMP-026 — its F-21 (`rect-span`/`rect-with-span`, `master-stack` via
  `split-weighted`) is the mechanical first step of the same job.
- `after` IMP-023 — more param-taking rules make the shared-key hazard worse.
- References IDE-003, REQ-011, REQ-012, REQ-013, SPEC-002, ADR-004.

## Closed as obsolete (user, 2026-12-28)

The item was to land before the scrolling, columns and grid layouts, so that they would not
each arrive as a copy. Read against the code:

- `share` divides by weight, and `master-stack` splits its columns with `split-weighted`;
  `run-h` gives children their own widths, with a camera; `placed-along` places for both.
- `place` and presets are not built, and no layout needs them.
- The master-stack defects tied to it (ISS-064, ISS-067) come from how edits set
  `:left-max`, not from geometry.

What is left lives elsewhere: axis accessors in IMP-026, the grid in IMP-256.
