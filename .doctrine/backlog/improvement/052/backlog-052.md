# IMP-052: Plan: record the evaluated area and distinguish on-screen, clipped and off-screen placements

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Closed as obsolete (user, 2026-12-30)

Nothing left in it would improve what the user sees:

- **The plan records its area:** done.
- **Direction queries skip off-screen windows:** would now be wrong. REQ-013 requires
  off-screen columns to be reachable by focus, and the camera scrolls the focused one into
  view (SL-020). The harm feared, a focus the user cannot see, does not arise there.
- **Clipping:** SL-022 sends a content clip with each visible placement.
- **On-screen, clipped or off-screen as a state of a placement:** not built, and nothing known
  needs it. A feature that does, such as an indicator of off-screen columns, can add it.
  DEC-018's "offscreen" wording was not amended.

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** plan records area (src/model/plan.lisp:56; `plan-area` used at 1096, 1184) [read]; camera exists (`show-camera` plan.lisp:1129; SL-020, SL-037 done) [read]; placement still boolean `visible-p` (src/model/rule.lisp:44-60) [read]; `plan-neighbour` pools picture items filtered by `placement-visible-p` (src/model/neighbour.lisp:192; src/model/chrome.lisp:491, 585) [read]; DEC-192 note confirms no classes built [read].
- **Left:** add clipped/off-screen classification, filter direction queries on on-screen, amend DEC-018's wording.
- **Out of date in the text below:** stale: evaluator no longer discards the area; "no handler able to answer the camera must move" is superseded by the camera layer.


From `docs/GLIVER-VS-ARGEN.md` §5.11 (detail 2) and §5.14, re-read against the
tree as built.

A plan is `(windows containers style)`: no area. A placement is
`(rect visible-p)`: a boolean. DEC-018 and `plan-neighbour`
(`src/model/direction.lisp`) exclude *offscreen* entries by testing
`visible-p` — which is faithful today only because no rule can place a child
outside the area.

Scrolling (REQ-013) breaks that correspondence. Its children are *placed* and
*rendered* while lying beyond the output edge (`set_position` accepts negative
and out-of-range coordinates without complaint), and REQ-013 requires them
reachable by focus movement and scrolled into view when focused. So the plan
needs three states, not two — argen's `classifyRect` terms: on screen, clipped,
off screen:

- a direction query must ignore off-screen entries, or an invisible window
  captures focus (the note's point, and the mirror of RSK-001 where a zero-area
  window holds focus unseen);
- a rule must still be free to place an off-screen child, and to hand it a rect;
- render must show a clipped child at its true position rather than hiding it.

Second half: REQ-013's "moving focus to an off-screen column scrolls it into
view" needs a handler able to answer *the camera must move*. The current
contract (`rule-traits` `:step`, `:beside`, `:entry`, and `tree-move-edge`) is a
target-or-edit contract with no such answer, so the camera is either an
evaluator-side effect (the evaluator nudges the container's params until the
focused child is visible) or a new question the rule answers. Decide which when
REQ-013 is designed.

Also: a plan does not record the area it was evaluated in, so even "is this
entry on screen" cannot be answered from the plan — the evaluator knows the
area and discards it.

Work this item proposes:

- `plan` records its area (and so its viewport);
- placement carries the third state, or `clipped-p` beside `visible-p`;
- `plan-neighbour` filters on on-screen, not on `visible-p`;
- amend DEC-018's "offscreen" wording at the slice that settles it — the
  decision is not reversed, its vocabulary is extended.

Not in scope: client-confirmed sizes. Render already aligns to the size the
client reported (`window-render-operations` + `align`), so the plan need not
carry it. That changes only when a window's rect is the window's own rather than
a tile, i.e. with floating (IMP-053).

Trigger: REQ-013's design; also checked by IDE-009.

## Relations

- References REQ-013, DEC-018, RSK-001, SPEC-002, ADR-004.
- Blocks IMP-051's scrolling preset from being expressible; neither is a hard
  prerequisite of the other, but they are designed together.

## From SL-022 (2026-12-09)

Render now sends a content clip with every visible placement:
`set_content_clip_box`, the placement in the window's own frame (DEC-226).
River's hit test follows that clip (QUE-011, answered). So a clipped-away
region takes no press as well as showing nothing. A "clipped" placement in this
item's sense is therefore one request: the same clip aimed at the on-screen
part of the rect. What SL-022 does not give: the classification itself, the
evaluated area on the plan, and the direction-query rule.
