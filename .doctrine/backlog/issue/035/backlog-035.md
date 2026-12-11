# ISS-035: Chrome geometry: gaps lost around bars and tabbed containers, borders and bar seams not pixel-aligned

Catalogued 2026-12-11 for a later prototype-and-fix session. SL-026 (per-context
title bars) pauses until this is done.

## Evidence

Screenshots are in `scratch/` (gitignored, this machine only).

| File | Shows |
|---|---|
| `tab_bar_border.png` | title bars on: no border colour where a tab bar meets the title bar to its right (circled) |
| `gaps.png` | title bars off, gap 20: the tabbed pane sits closer to its neighbours and the screen edge than other panes do |
| `no-borders.png` | all ring widths 0: panes have no border, bars still do |
| `shot_2026-12-11_11-*.png` | seven crops of 1px seams: right-hand borders move with focus, bar and pane borders offset |

Layout used: a `share-h` root of window, `tabbed` (two windows, weight 773/478),
window, window (focused, weight 661/478), window. Style: `:inner-gap 20`,
`:padding (16 16 16 16)`, `:bar-height 22`, first ring width 1 reserved
`#282828`. `:title-bars` and the ring widths were varied between screenshots.

## Symptoms and causes

Causes come from a delegated read-only trace that ran the pure functions in
SBCL. "Checked" means the code was also read here. Nothing was reproduced in a
running session.

### A. `:title-bars t` drops the gap (checked)

`leaf-placement` (`src/model/plan.lisp:301`) skips `leaf-insets` for any barred
window. That removes the gap share and the reserved ring width on all four
sides, not only the top. With title bars on, every window is barred, so
neighbours abut (0px) and rings paint over the neighbour.

### B. A tabbed container gets half a gap too little (checked)

Gap and ring insets apply only to window leaves. `visit-container`
(`plan.lisp:498`) never insets a container's own tile, so its tab bar and the
panes under it (barred, see A) fill the whole tile. Measured from the pure
functions: 11px between the tabbed pane and each neighbour against 22px between
two plain windows; the tab bar top is at the tile edge, not 11px in.

A and B are one design fault: the inset belongs to the leaf client, but it
should belong to the box that a bar and its client occupy together.

### C. A tab bar loses its right border (code checked, dominance inferred)

Three things meet on the seam:

- `bar-item` drops a bar's right column when `following-bar-p` finds a bar
  starting at `x+width` (`src/model/chrome.lisp`). The follower draws in its own
  first column, one pixel to the right, so the "shared line" is not shared.
- The focused window's frame is cut under its own bar (`bar-cut`).
- `raise-operations` puts the focused window's rings above all bars, so a
  `#282828` ring can cover a bar's `#555544` border column.

### D. Borders do not line up by 1px (mechanism checked)

- Rings are drawn **outside** an item (`window-ring-strips`, `strip-rect`).
- Bar borders are drawn **inside** the bar's box (`border-steps`).
- The focused window also gets a 1px `:bar-border` frame inside its item, with
  its rings moved to match (`inset-p`).
- Focused rings stack above bars, unfocused rings below them.

So a bar's border sits 1px inside the ring frame of the same item, the visible
right-hand line moves by 1px with focus, and a pane next to a tab bar shows two
lines side by side rather than one.

### E. No divider between tabs

`bar-tab-steps` paints a separator in the **inner ring's** colour and width, and
only when the first ring is reserved (`inner-ring`). With ring width 0 there is
none. With the user's ring (`#282828`) it matches the inactive tab fill
(`#282828`) and cannot be seen.

### F. No rings means no pane borders

All pane borders come from rings, except the focused 1px `:bar-border` frame.
Bars always draw `:bar-border` themselves. The two are configured separately.

### G. No title bar on windows under a tab bar (not a defect here)

A question for SL-026.

## Direction (user, 2026-12-11)

- A border option separate from the ring list, sugar along the lines of
  `:inner-border (:width 1 :focused "#282828" :unfocused "#282828")`,
  configurable, default a 1px line.
- With no inner gap, neighbouring panes, and a pane and an adjacent tab bar,
  **share** that 1px line.
- Tabs have a divider line, in the inner border's style (at least by default).
- Bar borders follow the same style (rings or the inner border: "a good
  direction").
- Title and tab bar borders align pixel-exactly with the content border.
- Title bars keep the inner gap.

## Container borders (user, 2026-12-11, tentative)

A configurable policy for drawing a border around **containers** too: for
example a 1px line in the window inner border's style, so the structure of the
page can be read from it. The user is not sure it will look good, and wants it
as an option to try, either a boolean or its own width and colours.

Inferred, for the design session:

- It belongs to the same border model as `:inner-border`, so design them
  together even if this lands later.
- Containers have no inset today (symptom B). A container border needs a rule
  for the space it takes, and for how it shares lines with its children's
  borders when there is no gap.
- IDE-009 (structure observability) has the same aim.

## Bar and window border colours (2026-12-11)

E is confirmed on screen: with a `#ff0000` inner ring a red divider appears
between tabs. The bar's outline stays `:bar-border`, so one bar has two border
colours from two settings.

The user thinks it should be possible for tab bars and title bars to have a
different border colour from window content, and is not sure how that fits with
one border model. Proposed, not agreed:

- Treat line position (bar and content form one aligned box) and line colour as
  separate decisions.
- Bars take the inner border's style by default and may override the colour,
  for outline and dividers together, replacing `:bar-border`.
- The one line between a bar and its content takes the bar's colour.
- Judge in the prototype whether the side colour changing at the bar's lower
  edge looks right.

User ruling (2026-12-11), on the proposal above:

- The side colour changing at a bar's edge is acceptable, perhaps necessary for
  the flexibility, since consistent settings remove it. Defaults need care so
  that they look sensible without that tuning.
- With no inner gap and no title bars, where a tab bar abuts a window with no
  bar, the shared line **always** takes the tab bar's colour. It must not change
  with focus.

Further rulings and observations (2026-12-11):

- **Ruled:** between two panes where neither side is a bar, the focused pane's
  colour wins the shared line.
- **Ruled, future case:** if a title bar is ever shown in addition to a tab bar,
  the tab bar must take that into account and decide whether it still adopts
  the bar style (SL-026's question G).
- The three tab states (`:tab-focused`, `:tab-active`, `:tab-inactive`) and the
  three title and strip states (`:bar-*`) are separate palettes in the code:
  `tab-colours` reads only `:tab-*`, `state-colours` only `:bar-*`. The user
  had read tab colours as subordinate to bar colours; decide the intended
  relationship.
- `scratch/tabbed_share_v_no_container_border.png`: a `tabbed` container whose
  active child is a `share-v`, with inner gaps. Nothing frames the container,
  so the tab bar reads as detached from what it holds. Not judged a bug; it
  supports the configurable container border above.
- `scratch/bar_border_vs_divider.png`: the red-ring test, bar outline in
  `:bar-border` against a red divider.

## Open for the design session

- Does `:inner-border` replace `:bar-border`, the reserved first ring, and the
  hidden focused frame? Prefer one border model over three.
- With a gap, each pane presumably keeps its own full border (inferred, not
  stated).

## Constraints

- SPEC-002 says the inset applies "for an unbarred leaf" and that a titled leaf
  is "flush below the title". Fixing A and B needs a spec revision.
- DEC-224 and DEC-233 govern bar seams and giving way; the raise order is
  deliberate ("the focus ring can overlay neighbouring bars"). Read them before
  changing either.
- IMP-100 (half-even rounding) can move edges by a pixel but is not the cause of
  C or D, which reproduce on exact integer edges.
- Tests must supply their own style (STD-001).

## Suggested start

Write pure tests over the plan and chrome items first: for a titled window and a
tabbed container beside a plain window, the outer boxes are `inner-gap` apart;
every border column and row of a bar equals the corresponding one of its
content, focused or not. Then prototype the border model.

## Progress (2026-12-11)

Implemented, promoted to `main` and `stable` (`1746ab48`). The user tried it
live and reports that it looks good; nothing said yet about accordion strips.

- **E:** tab dividers are 1px in `:bar-border`, independent of the rings.
- **A, B:** a bar and its client occupy the box a plain window would
  (`inset-tile`). A split inside a tab starts one top inset below the tab bar.
  A tab reserve may now decline (nil, nil) a tile too small to hold it.
- **Open from A, B:** folded accordion strips are unchanged and keep the full
  tile width, so they are now wider than the open child's title and box.
  Previously both were full width.
- **Owed:** SPEC-002 still says the inset applies to unbarred leaves and that a
  titled leaf is flush to its tile. Revise once the look is accepted.
- **Not done:** C, D, F and container borders wait for the border model.

### Next (superseded: see "Handover" at the end)

- Accordion strips: the user decided **not** to inset them to match the open
  child's title. The wider strips stay. The related setting is IMP-137.
- Done: SPEC-002 revised for the new inset rule (REV-028).
- Border model (C, D, F, container borders, bar border colour): the rulings
  above are the input. Prototype first; decide with the user whether it needs a
  slice. SL-026 stays paused until the user says this fixup is done.
- The pre-existing tests rewritten for the new geometry were only sampled in
  review.
- `.worktrees/iss035` (jj workspace) holds nothing uncommitted; forget it when
  no longer wanted.

## Border prototype (2026-12-11)

The user agreed to prototype without a slice, in `.worktrees/iss035`, and
corrected the model. Gate and perturbation run green.

User rulings:

- There are two borders, both 1px by default. The **inner** one aligns exactly
  with the border of the window's tab or title bar, and the bar wins, as if
  stacked on top. The **outer** one wraps bar and window, flush with the inner.
- The outer border may be unreserved. Unreserved with no inner gap, it shows
  as a line around all the windows together, not between them.
- The focus indicator is a ring, always unreserved. Whether the borders are
  themselves defined with rings is undecided.

Built:

- `:inner-border` and `:outer-border`: nil, or a ring or `make-ring` plist at
  most 1px wide. `:container-border`: a colour, transparent by default.
- The inner border takes its pixel from the client, so nothing is covered. The
  focused window's old 1px `:bar-border` frame is gone.
- With no gap and no reserved ring, neighbouring boxes overlap by 1px
  (`seam-overlap`). Bar colour wins a shared line, then the focused window's.
- `:bar-border` stays, one colour for every bar state. Unset, it is the inner
  border's unfocused colour.
- A tab bar 0 high now reserves nothing: its children were inset twice.

Chosen while building, for the user to confirm: a *reserved* outer border with
no gap is one shared line between two inner ones, three pixels in all.

Open:

- Should a bar's outline follow focus? Its fill and text do, through
  `:bar-focused`; its outline does not.
- SPEC-002, ADR-004, DEC-224 and DEC-233 do not cover the borders. Settle in
  the slice, if the prototype is kept.
- Folded strips with an inner gap still use the older line-sharing rule
  (`following-bar-p`).
- The shipped default style gains an inner border; its colours are a guess.

### On screen (2026-12-11)

Promoted (`3dc02072`) and tried. The user, with the inner gap off: "damn near
pixel-perfect". One defect: the outer border was missing around the parent tab
bars of nested tabs. It was drawn per window, and those bars belong to
containers. Fixed by `bar-frames` (now `container-frames`), which also covers a container's title or
folded strip. Such a bar gets the outer border only, not the rings.

The nested tab bar fix is confirmed on screen (`aa08ba70`).

User ruling: the container border is **reserved**, so that it gives subtle
structural clues even with no inner gap. Built: a nested container's children
give up 1px on each side, and the container's line lies outside their borders,
one line per level of nesting. At gap 0 the line shares its pixel with the
neighbour's border; a bar wins that pixel, then the focused window, then the
container, then an unfocused window. `:container-border` is still one colour.

Not yet seen on screen: the reserved container border (`c362f6fb`).

## Next session (2026-12-11; all done, see "Handover" at the end)

State then: the prototype is on `main` and `stable` at `c362f6fb`. Work continues in
the main checkout, and the user runs `just promote`. `.worktrees/iss035` is no
longer needed. SL-026 stays paused until the user says the fixup is done.
Doctrine memory `mem.concept.orrery.border-model` maps the code.

Two requests from the user.

### 1. Borders wider than 1px

"Allowing inner/outer-border to take width > 1."

Most of the geometry already reads the width (`leaf-insets`, `client-in-tile`,
`ring-bands`, `seam-overlap`, `border-box`). Places that still assume 1, found
by reading, none tried:

- `checked-border` refuses a wider one.
- `border-steps` and the dividers in `bar-tab-steps` paint 1px. The bar must
  match the inner border's width, or it no longer lines up with it or covers
  the shared line at gap 0.
- The container border is 1 throughout: `container-border-width`,
  `container-interior`, `container-border-boxes`.
- A thick border eats the bar's face: check `:bar-height`, the text inset, and
  the accordion's `:open-min` and `:strip-min`.
- `following-bar-p` still joins folded strips when there is an inner gap.

Ask: does a bar's outline take the inner border's width, or its own setting?

### 2. The container outline

User, verbatim: "not outset from the window by inner-gap; flush with
("underneath") the bar+window inner-border, and insetting only content
contained within its window (ie a tab bar is not inset within its own
outline)".

Today the line lies half a gap outside the windows' boxes, and
`container-interior` insets everything in the container, its own tab bar
included.

Inferred, to confirm: the outline runs along the edge of the container's inset
box (`inset-tile`, the box its tab bar already uses), drawn below bars and
inner borders. A container's own tab bar lies on the outline; what is below
the bar is inset inside it.

Ask before building:

- For a container with no bar (a plain split), flush *underneath* its windows'
  borders hides the outline wherever a window touches it, yet the user wants
  it to give clues at gap 0. Are its windows inset by the outline's width, as
  now?
- With a gap, does a window inside also keep its half gap from the outline?
- Does a window directly under a tab bar (no split between) count as content to
  inset? If so it no longer lines up with its bar, against the alignment
  ruling. Inferred: no.

### Still open from the prototype

The list under "Border prototype" above, then the slice: the recommendation
stands that keeping the prototype takes a small one, for SPEC-002, ADR-004,
DEC-224 and DEC-233. The user has not decided.

### Progress: item 1 done (`f8fb1bb7`)

- `:inner-border` and `:outer-border` take any width. A bar's outline and tab
  dividers take the inner border's width, or 1px when there is none: chosen
  while building, so that they stay aligned. `:bar-border` stays a colour only.
- A tab bar lower than the border is not supported: bars and windows overlap.
- The container border is still 1px, pending item 2.

### 3. Accordion and the inner gap (user, 2026-12-11)

"The previous fix for containers & inner-gap seems like it needs some love for
accordion layout", with a screenshot. This reopens the earlier ruling that
the wider strips stay. Seen there (gap 20): the folded strips fill the whole
tile, so they stand half a gap proud of the neighbour's top edge, and wider
than the open child on both sides; and a half gap parts them from that child.

Proposed, not agreed: treat an accordion as a tabbed container is treated. Its
strips and its open child's title share one inset box, flush, with no gap
inside.

Agreed by the user and built (`e1c4b35b`), not yet seen on screen. An accordion
gives up the gap and reserved rings once, at its own edge, through a rule
trait, `:child-insets`; inside, the strips and the open child abut and share
border lines as at gap 0. A folded strip from any rule now fills its tile's
inset box, so the older line-sharing rule (`following-bar-p`) matters only to
a style with no inner border. `:strip-min` is gone. Consequences:

- Reserved rings inside an accordion overlay the neighbouring strips rather
  than parting them from the open child.
- A split open in an accordion keeps half a gap below its title, but meets the
  strip under it with none. To revisit with the container outline.
- SPEC-002 is now also wrong on accordion strips.

### Progress: item 2 built (`cd967fd5`), not yet seen on screen

User ruling: content is inset inside the outline, bars are not. "In a deeply
nested container structure, there will be places where multiple lines 'stack'
next to each other and give you a sort of visual cue to nesting depth (without
making all of the bars look like a hot mess)." An exception to the ruling that
a window's border aligns with its bar's.

Built: the outline moves no tile and no bar. It lies inside the edge of the
container's inset box, under its bars. A window gives up one line on each side
its box shares with a container's box, outermost line first. So a split's
inner sides cost nothing, and the outline shows across the gaps between its
windows. The seam order is unchanged: bar, focused window, container,
unfocused window.

User ruling: `:container-border` is a width, or a boolean, in the inner
border's colours; the width is there for a stronger hint if one is needed. "It's
not supposed to literally tell you the count, but to give a liminal cue when
you're moving between depths." Built (`664d45f9`): a number, `t` for 1 or
`nil`; focused when the container holds the focused window; none without an
inner border. A colour there is now an error, so the user's config has to
change with the promotion.

### Gaps in nested containers (2026-12-11, `1e1d7f11`), not yet seen on screen

Agreed by the user and built:

- A container under a bar (tab bar, or an accordion's open title) lies against
  it, sharing its line: no gap share there. A reserved ring still parts them.
- `:nested-gap`: see IMP-137.

A window or bar below another may now share a border with it inside a layout
that has a gap, so edge comparisons use `overlap-allowance`, not
`seam-overlap`. This also applies inside an accordion.

## Handover (2026-12-11, end of second session)

Everything the user asked for is built, and promoted to `main` and `stable` at
`93333091`. The user approved the direction ("baller") without reporting on
each change on screen, so none is confirmed there in detail. The user has not
said the fixup is done: **SL-026 stays paused until they do**.

To decide, with the user:

1. Is the fixup done? Then ISS-035 and IMP-137 can move on, and SL-026 resumes.
2. How to govern what was kept. The standing recommendation is a small slice.
   SPEC-002 does not describe: the inner, outer and container borders; seam
   sharing; `:child-insets` and the accordion's single box (it is wrong on
   folded strips); no gap under a bar; `:nested-gap`. ADR-004, DEC-224 and
   DEC-233 (bar seams and giving way) need checking against them.

Open, none blocking:

- The shipped default style has an inner border in guessed colours, and no
  container border or nested gap (`default-style`, `src/wm/cell.lisp`).
- Should a bar's outline follow focus? Its fill and text do.
- Reserved rings in an accordion overlay the strips (chosen while building).
- A reserved outer border at gap 0 makes three pixels between windows (chosen
  while building, never confirmed).
- `item-entries` (`src/model/plan.lisp`) has grown long: a refactor for the
  slice.
- The unit suite reports 5.9 s against a 5 s budget. It does not fail the gate;
  when it crossed was not checked.
- `.worktrees/iss035` can be forgotten.

## Governance (2026-12-11)

The user confirmed the fixup is done and ruled that no slice is needed. DEC-249
(proposed) records the border model. REV-030 (awaiting approval) covers
SPEC-002, ADR-004, PRD-002 and SPEC-001, whose text is already written.
When both are approved: accept DEC-249, supersede DEC-240, finish REV-030,
resolve this issue and IMP-137, and resume SL-026.

### Done (2026-12-11)

The user agreed to DEC-249 and REV-030 as written. DEC-249 is accepted and
supersedes DEC-240; REV-030 is done. SL-026 is no longer paused.
