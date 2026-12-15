# DEC-306: SL-034 column widths: child width is independent state beside weight

The width model settled for SL-034 (IMP-160). It extends ADR-004's child shape
and refines DEC-221's `:width` parameter without changing the rule/plan layers.

## Constraints

- ADR-004: one immutable stored tree spans rule changes; a rule change keeps its
  children and params. Width must therefore survive cycling between `run-h` and
  the share rules without conversion or loss.
- ADR-005: a cell membership is independent. Width is occurrence state stored on
  the child, not on the window.
- ADR-004 / DEC-221: rules are pure functions in exact rationals and never see
  the style. Scroll knobs live in the `run-h` root's params entry (DEC-206 /
  DEC-207), so presets belong there too.
- Share rules derive geometry from normalised `weight`; `run-h` derives it from
  viewport fractions.
- DEC-194: the restart state is versioned plain data. Adding a child slot
  changes its shape, so the format number rises and old files are dropped.

## Options considered

| Option | Trade | Verdict |
|---|---|---|
| Multiplier: `width = weight × root :width` | No new tree slot or codec change, but `weight` means relative share under sharing rules and width relative to `:width` under `run-h`; a preset rewrites a share and root `:width` rescales every column | Rejected: cross-rule interference |
| Absolute fraction in `weight`, converted on rule switch | One scalar, but conversion is lossy for arbitrary strips (`0.5 0.5 0.5` normalises to thirds); insertion and grouping become rule-aware; avoiding loss needs a stash, which is the independent slot plus transition coupling | Rejected: lossy or half-clever |
| Width keyed by child position in `run-h` params | Keeps the child shape, but reorder and insertion have to rewrite positional entries | Rejected: fragile under tree edits |
| Independent `child.width` slot | Adds one child slot and a restart format bump, but keeps both numbers intact across every rule change and keeps tree edits rule-agnostic | Chosen |

IMP-051 is a separate, open backlog sketch for unifying rule geometry
(`share`/`run`/`place` over one per-axis fold). It has no design or decision
and does not define a width-state model; this decision is run-h-local and does
not wait on it.

## Chosen model

`child.width` is `nil` or a positive rational fraction of the viewport.
`run-h` reads it and falls back to the root's `:width` (default `1/2`), which
is now only a default for columns without a width. `run-h` ignores `weight`;
the share rules ignore `width`. Cycling the root rule preserves both.

A new child starts with `width` nil. Once resized or set by a preset it holds
its own value; changing the root's `:width` leaves explicit columns alone.

Resize on the run axis follows the same independent state: `:right`
self-resizes the column alone, `:left` trades with the previous sibling keeping
the pair's sum fixed, the first column's `:left` is a no-op, and `:top` /
`:bottom` are not run edges (nil) so a vertical container inside a column keeps
its own edges. The root's `run-h` params entry carries `:widths`, the preset
list.

## Consequences

- `child` gains `width`; `tree-equal-p`, `child-with`, `reitem`,
  `normalise-child`, `wrap-root`, `fresh-child`, `tree-swap` and `group` must
  preserve or reset it explicitly.
- `run-h` placement and `run-extent` sum resolved child widths; `show-camera`
  passes children rather than a column count.
- The restart-state child form carries width and `+restart-state-format+`
  bumps 4 → 5. Floating entries keep their shape; their shared validator must
  not demand a width.
- Test tree literals gain a width form and the camera property oracle sums the
  literal's resolved widths rather than assuming the root `:width` uniformly.
- Existing drag-edge probing may pick up run edges as soon as `run-move-edge`
  exists; mouse binding remains a wiring decision.
- Reconcile amends ADR-004's child shape and `run-h` row and DEC-221's width
  wording.
