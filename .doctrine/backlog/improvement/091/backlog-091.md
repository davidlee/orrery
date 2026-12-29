# IMP-091: Floating interaction: modifier-drag move and resize, dialogs and parented windows float by default

## Split (user, 2026-12-28)

What is left of criterion 3 is four small items, not a slice, in this order:

1. IMP-260: a new window with a parent floats, centred on the parent.
2. IMP-261: a new dialog takes the size its client chooses (with DEC-191's question).
3. IMP-262: a new fixed-size window floats too.
4. IMP-263: whether dialogs wear a title bar; the user is inclined to none.

This item closes when they do. Its other remainders are to be settled then: the acceptance
test with a real client, `window-center`, and whether a drag stores the clamped box (DEC-185).

**2026-12-29:** IMP-260, IMP-261 and IMP-263 are done; IMP-262 left v1. DEC-191's question is
answered in IMP-261: a client told it is tiled still chooses its own size.

## To close (user, 2026-12-29)

The sections below are history where they differ from this list.

1. **The acceptance test.** Write it with the project's own test client
   (`t/fixtures/activating-client.lisp`), extended to set a minimum size. It sets none today.
   Not with `foot`, as "The acceptance test this owes" suggests: its hint was 9 by 19 in
   IMP-261's probe, below `+float-min-side+` (100), so the placeholder would hide it.
2. **`window-center`.** File it as an item of its own, `scope:post-v1`.
   `centred-float-box` (IMP-260) already computes such a box.
3. **Whether a drag stores the clamped box (DEC-185).** Record what the code does, and change
   nothing. `moved-box`'s docstring says that the clamped box is stored; confirm it in the
   drag path, then amend DEC-185.

Then close this item, and update RFC-009's theme E and its count.

**Done, 2026-12-29:**

1. `a-shrunk-float-stops-at-the-minimum-size-its-client-states` (`t/drag-headless.lisp`).
   It shrinks through `move-edge`, as the shrink keys do; a resize drag reads the same floor
   (`float-least`) and has its unit test. With the hint ignored, the test fails.
2. Filed as IMP-267, which says how it meets IMP-152's `:center` target.
3. Confirmed: a move drag stores the clamped box. DEC-185 is amended.

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** Min-extent hint landed: adapter writes `window-min-width/height` [read] (src/river/river.lisp:76-81), `float-min-tile`/`resized-box` take LEAST [read] (src/model/plan.lisp:1272-1345), `window-least` reaches both call sites [read] (src/wm/wm.lisp:698-719); commits a9dda465, 2fe67f93, c643d464, plus tests listed in the card [read]. Not present: a `parent` event method in river.lisp [read]; `max_width/max_height` ignored [read] (river.lisp:77-78); initial placement uses remembered/entry box, not size hint [read] (src/wm/membership.lisp:131-143, plan.lisp:1453-1459).
- **Left:** Criterion 3 (dialogs/parented float by default), parent-relative hint-based initial placement, max hint, real-client acceptance test, tiled-state tell (DEC-191).
- **Out of date in the text below:** Opening line "what stays here is criterion 3, the initial placement and the dimension hints" understates: the min-extent hint plumbing and its tests have landed (documented in the card's own "Landed" section).

Criterion 2 landed in two halves: the pointer move in IMP-109, the pointer
resize and the keyboard move/grow commands in IMP-111. What stays here is
criterion 3, the initial placement and the dimension hints below.

Slice B of the floating split agreed on 2026-12-07. Slice A is SL-016, which
adds the floating model, plan entries and the toggle. This item covers what is
left of PRD-001 REQ-016:

- **Criterion 2:** landed. A modifier drag moves a float (IMP-109) and a
  secondary one resizes it (IMP-111), through SL-012's one drag lifecycle, with
  a `:move` and a `:grow` kind over the float's box.
- **Criterion 3:** dialogs and windows with a parent float by default. River
  sends a `parent` event and a `dimensions_hint` event
  (river-window-management-v1).
- Initial placement: use the client's size hint, centred on the parent when
  there is one.
- Keyboard commands that move and resize a box: landed in IMP-111
  (`move-*` move the box, `grow-*`/`shrink-*` its sides). `window-center` (the
  user's umbriel `Mod+Shift+C`, floating windows only) stays.
- Whether a drag stores the clamped box (DEC-185).
- Whether a window shown floating is told it is not tiled (DEC-191 keeps
  every window tiled in SL-016). A dialog sized from `dimensions_hint` is the
  first case that wants a client-chosen size. Needs: a per-window state derived
  from the shown occurrence, a diffed operation pair like the zoom states, and
  a rule for rings and shadow when the client's size differs from the box.
- Move and grow keys on a float may edit its box: settled by IMP-111, which
  does exactly that.

Trigger: SL-016 closed.

## The client's least extent: `dimensions_hint` (sketched 2026-12-08)

The user's research, reproduced here so the implementation need not rediscover
it. `~/.local/src/river/protocol/river-window-management-v1.xml:398`:

```xml
<event name="dimensions_hint">
  <arg name="min_width" type="int"/>
  <arg name="min_height" type="int"/>
  <arg name="max_width" type="int"/>
  <arg name="max_height" type="int"/>
</event>
```

Where river gets the numbers: an xdg-toplevel's `set_min_size`
(`XdgToplevel.zig:315`, read on every surface commit, `handleCommit` at 310);
an Xwayland client's `WM_NORMAL_HINTS` `PMinSize` (`XwaylandWindow.zig:277-293`,
min raised to >= 0, max clamped up to min). Delivery: `Window.zig:483-492`, sent
when the window is new and after that only when the value changed, in a manage
sequence before `manage_start` — the shape of `identifier` and `title`, so it
lands in an event handler.

Four details that decide whether a floor built on it is right:

1. **0 means "no preference", not "can shrink to nothing"** — most clients never
   call `set_min_size`, and 0 is also what "no hint yet" looks like.
2. **Logical pixels, content only.** The XML says dimensions are the window
   content, unaffected by borders; so no scale conversion, and any inset the
   style draws is added on top — which `float-min-tile` already does.
3. **A hint is a hint; the client enforces it.** The WM may propose outside it;
   what the client took comes back in `dimensions`. Zero in a proposal means
   "decide for yourself", not "minimum".
4. **`max_width`/`max_height` arrive in the same event** — needed the moment a
   client refuses to grow (dialogs). Nothing in the protocol sends a min from WM
   to client.

What orrery has: the vendored XML
`.doctrine/state/protocols/2/stable/river-window-management-v1.xml:398` carries
the event with no `since`, so it is present at the version bound and no
regeneration is needed; the generated binding exposes it (opcode 1, four ints,
`river-window-v1-dimensions-hint`) with a default no-op method, which is why it
is silently ignored today.

What to write:

- two slots on the window object (`min-width`/`min-height`, `max-` when a dialog
  needs them) and a `defmethod river-window-v1-dimensions-hint` beside
  `river-window-v1-dimensions` (`src/river/river.lisp:60`), writing them;
- `float-min-tile` reads the minimum, `+float-min-side+` standing where the hint
  is 0 (and 100 px standing in for the whole thing until then, per `c9b77e1e`);
- the two call sites that will need to pass it: the `:grow` step
  (`src/wm/drag.lisp:148`) and `stretch-float`
  (`src/commands/commands.lisp:432`). Both go through `resized-box`.

### As it stands on the placeholder (2026-12-08, the user's own trial)

The user tried the placeholder build against three clients that do set a minimum
— ghostty, firefox, spotify — and reports it "works as I'd expect it to work".
Worth recording why, because it is not the floor doing it: the floor stops the
box at 100 px a side and the client then refuses to go below its own minimum, so
what is *drawn* stays large. `window-drawn-rect` puts the ring and the shadow
round the drawn window and `hit-rect` makes it pressable there, so nothing looks
wrong. What is wrong is underneath: the stored box shrinks past the client's
minimum, so growing the float back up has a dead stretch of pointer travel as
long as the difference, and a float restored from its box would show smaller than
it was. That is what the hint removes — it stops the *stored box* where the
client stops, instead of leaving the two to disagree.

### Landed: the plumbing (2026-12-08)

- `window-min-width`/`window-min-height` on the window object, written by
  `river-window-v1-dimensions-hint` (`src/river/river.lisp`) and read through
  `window-min-size` (`src/wm/wm.lisp`). The slot names are accessors, exported
  the way `window-width` is. `max_width`/`max_height` are taken and ignored:
  nothing wants them until a client refuses to grow.
- `float-min-tile` takes LEAST — the client's hint as a rect, `+no-least+` for a
  client that says nothing, 0 on an axis it has no preference on — and raises it
  to `+float-min-side+`. A hint below the placeholder is raised to it too: a
  window narrower than the ring drawn round it is not one to show. `float-room`,
  `resized-tile`, `resized-box` and `stretched-box` thread the one value, so the
  room's margin cap and the floor agree, and no level takes two keywords an
  argument could transpose.
- `window-least` is the one place a window is read for it; both call sites go
  through one pair of edits in the WM layer, `resized-float-box` and
  `stretched-float-box`, so the floor reaches the geometry one way rather than
  two. `box-of-tile` is the tail a move and both resizes share.
- Tests: `a-dimensions-hint-records-the-least-the-client-will-take` (the adapter,
  and that a hint is not a size), `a-grow-step-stops-where-the-client-says-it-
  will-shrink-no-further` (a grow drag held at 300 px, and a hint arriving after
  the box was stored rewriting nothing), `a-least-float-tile-takes-the-least-the-
  client-will-take` (the 0 case and the placeholder raising a smaller hint),
  `a-shrink-key-stops-at-the-least-the-client-will-take` (the stretch keys, per
  axis, and a step grown out of the floor at once), and the same floor through
  `resized-tile` and `stretched-box`.

Reviewed (an adversarial pass over the plumbing, 2026-12-08). The findings that
held were test gaps, and are closed above: the stretch-key path carried the floor
with no test that could see it (a keyword dropped or transposed there passed the
suite), the drag test's "no dead stretch" assertion could not observe one — a
drag step is the grab box plus total motion, so it is the same on the old code —
and the no-rewrite rule had no test. Taken as tidying: one `least` value rather
than two forwarded keywords, `window-min-size` moved beside the pair that reads
it, `window-least` and `box-of-tile` to remove the doubled computation, and three
docstrings that claimed more than they did. Recording `max_width`/`max_height`
stays unwanted until a client refuses to grow.

### The acceptance test this owes

Not written here: it needs a real client that reports a minimum, and the jail has
none. Leave it here rather than in a separate item — this card owns the hint work
and stays open. To write it:

- a client that calls `xdg_toplevel.set_min_size` (foot and ghostty both do, from
  a cell grid), announced to headless river, driven by a grow drag and by
  `shrink-right`, asserting the stored box stops at the hinted extent plus the
  insets — the same shape as `a-grow-step-stops-at-the-floor-whatever-size-the-
  client-reports`, which stands in for it today with a synthetic floor;
- or, cheaper, an Xwayland client with `WM_NORMAL_HINTS` `PMinSize`, which needs
  no GTK size request to be inferred.

What was testable without a client is written (above): the adapter's write of the
two slots, the fallback to `+float-min-side+` on a 0 hint, and the floor reaching
`resized-box` from both call sites.

Settled here, so it need not be reopened: **a hint that arrives after the box
was stored rewrites nothing.** The float is displayed as stored, and the floor
applies to the next resize — the same rule IMP-111 states for a box stored
smaller than the policy floor, and the same reason: writing a box under the
user's hand is worse than a window drawn a little over its box, which
`window-drawn-rect` already keeps the chrome round.

## Relations

- After SL-016. References REQ-016, IMP-053, SL-012.
