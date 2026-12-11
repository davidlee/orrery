# IMP-116: A bar for every window under a non-tabbed rule: opt-in per context, absent when fullscreen

<!-- Backlog item body — context, detail, links. This prose is free-form and is
     never structurally parsed (the storage rule). -->

## What it is

Today a bar exists only where a rule reserves one, and only `tabbed` does:
`tab-reserve` (`src/model/builtin-rules.lisp:150`) is the sole user of the
`:reserve` trait, so `master-stack`, `share-h`, `share-v`, `run-h` and every
config rule draw **no bar at all**. Their windows are bare tiles.

A container under those rules should be able to show a bar for the window it
shows — one bar per visible window, listing that window — as an **opt-in per
context** (some contexts want a bare surface: a scrolling strip, a wide
spreadsheet cell). Under a zen/one-window container that is the only
identification the window has.

## Why it is worth doing now

It is the enabler for IDE-021's accordion. The accordion's folded strips are
bars: one per child, above and below the open one. If a bar can belong to a
*child* instead of to a *container*, a strip is simply that child's bar and
IDE-021's open design question ("reserve becomes bands, or bars per strip")
collapses into this item's answer. IDE-021's card records the same finding from
the other side: a concertina needs "either the reserve becomes a list of bands,
or bars are placed per strip".

It also gives every rule the affordances that only `tabbed` has today: name the
visible window, show focus, and carry a click region (IMP-118, IMP-067).

## Shape candidates (for the design run; not decided here)

- **(A) the reserve becomes bands.** The `:reserve` trait returns a list of
  bands (each a rect with an owner) instead of one rect. Throws through
  `bar-seam`, `giving-way-edge`, `bar-drop`, `bar-box`, `placed-bars`
  (`src/model/chrome.lisp:157-213`), `container-reserve`
  (`src/model/plan.lisp:310`) and restart-state validity (a reserve is not
  stored, so probably free).
- **(B) a placement carries a bar aspect.** `placement` (`src/model/plan.lisp:112`)
  already carries a rect and `visible-p`; add the bar it is to draw (a height and
  a label source), and let chrome derive boxes from placements as well as from
  container reserves. `tabbed` keeps one bar over its content, so two bar
  sources would coexist — the cost to weigh against (A)'s breadth.

Both need the same chrome-identity change. DEC-042 / DEC-088 key a bar
`(:bar container-id)`; a bar that belongs to a child is keyed by that child's id
(SL-009 gives containers ids, windows have them). That is an amendment to both
decisions, not a workaround, and the raise order in `raise-screen-chrome`
(desired order) still holds.

## SL-021 removed the stacked-bars risk (2026-12-09)

`giving-way-edge` no longer tests an item's top against a seam band. It starts
the item at the lowest lower edge among the placed bars whose container holds it
and whose box ends below the item's first painted row (DEC-224, SL-021).
`bar-seam` and the band term are gone from `src/`.

Two consequences for this item:

- **Bars at different depths no longer collide by construction.** Under the seam
test the first matching band won, so a bar dropped by another bar — or a bar
nested below a third — was invisible to it and could be painted over. This item
puts bars at many depths in one container, which is exactly the shape the seam
test could not see. Depth now needs no new case.
- **Shape (A) is narrower than written.** Its list of call sites to thread named
`bar-seam`; that function no longer exists. What remains is `giving-way-edge`,
`bar-drop`, `bar-box` and `placed-bars`, all of which already read placed bars
from the plan.

The give-way question below narrows rather than closes. A per-child bar is now
just another placed bar, so correctness needs nothing new from the rule; what the
design still has to say is whether a bar drawn inside its own child's rect takes
part in giving way at all.

## Questions the design must answer

- **Where does the opt-in live?** A style input (DEC-036), a cell field, or a
  container/root param? Precedent for a config-wide switch:
  `*client-maximize*` (DEC-156). Precedent for per-container: params, which
  restart cleanly (`param-entry-p`, `restart-state.lisp:98`).
- **Which windows get one?** Every visible window in the container, or the
  active one only (which is what a monocle needs)? What a folded/hidden window
  does has no answer until IMP-117.
- **Fullscreen exception.** DEC-146 already drops rings and hides container
  chrome under fullscreen; the same must reach a per-window bar, and a
  *maximised* window keeps its bar (DEC-154 keeps the two zooms distinct).
- **Give-way.** A bar per child sits inside a tile the leaf step already insets
  (inner gap, reserved rings). Does `giving-way-edge` still have work to do when
  every bar is inside its own child's rect rather than over a sibling's?

## Non-goals

- Minimise (IMP-117), bar contents and state (IMP-118), the accordion geometry
  itself (IDE-021, prototyped in config).

## Related

- IDE-021 — accordion; its strips are this item's bars.
- SL-005, DEC-036, DEC-040, DEC-042, DEC-088 — the bar model as it stands.
- IMP-115 (resolved, SL-022) — a tile now clips its window; a bar cannot be
  painted over by a client that ignored its proposal.

## Remaining scope after SL-024

SL-024 delivered ordinary titles through the global default-off style setting
for eligible tiled windows under existing rules. It also delivered the ordered
bar list, stable child-bar keys and fullscreen suppression. DEC-230, DEC-232,
DEC-236, DEC-237 and REV-027 record those contracts.

SL-026 carries the remaining per-context opt-in. Its scope reuses the shipped
bar mechanism. IMP-117 still owns minimise-to-bar behavior.

## Per-context titles: prototype first (2026-12-11)

User ruling: the main point of SL-026 was to get title bars working, which is
done; the per-context setting is to be driven by a prototype in the user's
config, before any design.

Proposed prototype, not yet agreed in detail: a table in
`~/.config/orrery/init.lisp` from context name to title bars on or off, absent
meaning inherit, applied by wrapping `plan-inputs` (`src/wm/wm.lisp:504`). It
survives a restart with no change to saved state, but leaves unnamed contexts
out.

Constraint: plans and drags compare styles by `eq`, so the derived style must be
cached per value of `*style*` (`plan-current-p`, `src/model/plan.lisp`).

Undecided: whether SL-026 is then abandoned in favour of IMP-108 (context
setups), as the agent suggested.
