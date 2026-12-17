# REV REV-041 — reconcile SL-037

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-037 made a scrolling strip slide to its new place instead of jumping. Two things in
governance became untrue. The stored plan is no longer what is drawn and hit: that is the
frame plan, the stored plan shifted by the slide (DEC-329, DEC-332). And threads share one
more object, the motion handoff, which wakes a new thread, the ticker (DEC-341). This
revision brings the text up to what the code does (`e6601597`). It changes no rule about how
orrery is built, and no requirement's status.

Not here: the design document, the slice's selectors, and the notes on DEC-041, DEC-094,
DEC-128 and DEC-270, which are direct edits.

## Reconcile narrative

Everything is from RV-231 F-3, or F-4 for the two PRDs. Two items go beyond its brief.

- ADR-002, REQ-027, SPEC-001 § Concerns: the motion handoff in each list of shared state.
- ADR-004, SPEC-002, SPEC-003: the target plan and the frame plan, and who reads which.
- SPEC-001: render's motion step, the ticker, its start, its end and its failure.
- SPEC-002: the settings `:duration` and `:easing`.
- SPEC-006, REQ-068, PRD-001: presses and drags while a strip slides.
- PRD-002: five new terms, and three entries corrected.
- [not in the audit brief] ADR-004 § 7 also said that `show-camera` moves tiles and container
  entries only. It moves bars too, as the `camera` row of § 6 now says.
- [not in the audit brief] SPEC-001 anchors `animation.lisp` and `ticker.lisp`, which no spec
  governed.

## Before and after

### ADR-002

**Decision, the list of shared state** (F-3)

Before:

````text
  change queue, which also carries immutable snapshots only (DEC-303); and the
  control server's list of subscribers, under its lock. Nothing else is shared.
  (Amended by REV-023, reconciling SL-017: the original text named the
  mailbox alone. Amended by REV-038, reconciling SL-033: the last two.)
````

After:

````text
  change queue, which also carries immutable snapshots only (DEC-303); the
  control server's list of subscribers, under its lock; and the motion handoff,
  which says only whether a strip slides (DEC-341). Nothing else is shared.
  (Amended by REV-023, reconciling SL-017: the original text named the
  mailbox alone. Amended by REV-038, reconciling SL-033: the change queue and
  the list of subscribers. Amended by REV-041, reconciling SL-037: the motion
  handoff.)
````

**Decision, after the bullet on posting a closure** (F-3)

Before:

````text
  focuses, then sends `manage_finish`.
- `call-in-wm` waits
````

After:

````text
  focuses, then sends `manage_finish`.
- One thread asks for manage sequences and posts nothing: the *ticker*, which
  wakes the WM thread for each frame of a slide. It changes no state, so it has
  no closure to post. The WM thread alone writes the motion handoff's value, and
  the ticker reads it. The teardown closes the handoff, and so does the ticker
  when it ends or cannot start (DEC-341).
- `call-in-wm` waits
````

### ADR-004

**§ 2, the `run-h` row** (F-3)

Before:

````text
a camera the cell owns shows the part around the focus (DEC-217, DEC-218). `run-v`
````

After:

````text
a camera the cell owns shows the part around the focus (DEC-217, DEC-218). When the camera changes, the strip slides to its new place over the root's `:duration` (DEC-330). `run-v`
````

**§ 6, the plan's `camera` row** (F-3)

Before:

````text
       camera       the camera its tiles and container entries were moved
                    by; nil in the empty plan
````

After:

````text
       camera       the camera its tiles, container entries and bars were
                    moved by; nil in the empty plan
````

**§ 6, what the applier reads** (F-3)

Before:

````text
The plan is the only published geometry. The L2 applier sends river
requests from the stored plan, its only production reader, and from the list of
live windows: it hides every live window the plan does not name (DEC-094). A command that
````

After:

````text
The plan is the only published geometry. The cell stores the *target plan*,
where everything rests. What is drawn and hit is the *frame plan*: the target
plan with its tiles, containers and their bars shifted by the offset at which a
sliding strip was last drawn, and its floats left alone. It is worked out from
the stored plan when read and never stored, and at rest it is the target plan
itself (DEC-329, DEC-332). The L2 applier sends river requests from the frame
plan and from the list of live windows: it hides every live window the plan does
not name (DEC-094). A command that
````

**§ 6, chrome** (F-3)

Before:

````text
Chrome geometry is derived from the stored plan, including its bars and
style
````

After:

````text
Chrome geometry is derived from the frame plan, including its bars and
style
````

**§ 7, `show-camera`** (F-3, beyond the brief)

Before:

````text
`show-camera` moves a strip root's tiles and container entries by
the camera
````

After:

````text
`show-camera` moves a strip root's tiles, container entries and bars by
the camera
````

**§ 7, the diagram** (F-3)

Before:

````text
        ├──► stored plan ──► applier (L2) ──► river
````

After:

````text
        ├──► stored plan ──► frame plan ──► applier (L2) ──► river
        │    (target)        (shifted by the offset last drawn)
````

### SPEC-001

**The WM thread and the mailbox** (F-3)

Before:

````text
from other threads against connection teardown. Closing it waits for a sender
already inside and excludes later senders.
````

After:

````text
from other threads against connection teardown. Closing it waits for a sender
already inside and excludes later senders. A third object, the *motion handoff*,
coordinates with orrery's own ticker thread and not with callers
([Render sequence](#render-sequence)).
````

**Render sequence** (F-3)

Before:

````text
On `render_start`, orrery uses the display: the tiers of each shown cell's
stored plan. It sends
````

After:

````text
On `render_start`, orrery first moves the strips that slide (`advance-strips`).
It reads a monotonic clock once and works out each strip's *offset*: how many
pixels right of its place in the stored plan it is drawn. When a strip's camera
has changed since the last render, a slide starts from where the held window was
drawn (DEC-337), and the offset eases to 0. Render alone starts, advances and
ends slides (DEC-338). The stored plan and the cell's camera know nothing of
them. A strip is drawn at rest when:

- the last render did not draw it as a strip, or a tile in it is zoomed
  (DEC-340);
- a tier shows a fullscreen window;
- a tile drag has run since the last render (DEC-339);
- the motion handoff is closed, so no ticker is left to finish a slide.

The *motion handoff* is full while a strip is drawn off its rest, and empty
otherwise. The *ticker* (`src/session/ticker.lisp`) is a session thread that
sleeps while it is empty. While it is full, the ticker sends `manage_dirty`
through the gate every 1/60 s, so river opens a manage and then a render sequence
for each frame. After a slide ends, at most two late sequences follow, and then
nothing wakes river (DEC-341).

Then orrery uses the display: the tiers of each shown cell's frame plan, which is
the stored plan shifted by the offset (SPEC-003 § Tiers). It sends
````

**Failure containment, a new row** (F-3)

Before:

````text
| Chrome operation | The chrome applier
````

After:

````text
| The ticker | A condition is reported and ends the thread, which closes the motion handoff and asks for one last manage sequence, so a strip in mid-slide goes to rest. From then on strips jump. A river that stalls for about 5 s in mid-slide can cause this (ISS-049). |
| Chrome operation | The chrome applier
````

**Startup and shutdown** (F-3)

Before:

````text
what it has bound and disconnects. On success it publishes `*wm*` and
starts the WM thread. `spawn`
````

After:

````text
what it has bound and disconnects. On success it publishes `*wm*`, starts the
ticker and then the WM thread. A ticker that cannot be made is reported, and the
session goes on with strips that jump. When the WM thread cannot be made, `start`
tears the WM down before it signals the error, so it can be called again. `spawn`
````

**Shutdown** (F-3)

Before:

````text
`unavailable`, the dispatch loop ends. The WM thread closes the gate,
cleans up chrome, releases the globals and disconnects. The gate
````

After:

````text
`unavailable`, the dispatch loop ends. The WM thread closes the gate and the
motion handoff, which ends the ticker. It then cleans up chrome, releases the
globals and disconnects. The gate
````

**Concerns, thread ownership** (F-3)

Before:

````text
  (immutable values only) and the control server's list of subscribers
  (REV-038). Startup
````

After:

````text
  (immutable values only), the control server's list of subscribers
  (REV-038) and the motion handoff, which says only whether a strip slides
  (REV-041). Startup
````

**Sources (`spec-001.toml`)** (F-3, beyond the brief)

Before:

````text
[[source]]
language = "lisp"
identifier = "src/session/main.lisp"
````

After:

````text
[[source]]
language = "lisp"
identifier = "src/model/animation.lisp"
module = "orrery.model"

[[source]]
language = "lisp"
identifier = "src/session/ticker.lisp"
module = "orrery.session"

[[source]]
language = "lisp"
identifier = "src/session/main.lisp"
````

### SPEC-002

**Rules, the `run-h` row** (F-3)

Before:

````text
It also reads `:margin` (default 32 px), which the rule does not. |
````

After:

````text
It also reads `:margin` (default 32 px), which the rule does not. Render's motion step reads two more that the rule does not: `:duration`, in milliseconds (default 180; 0 turns the slide off), and `:easing`, `:cubic-out` (the default) or `:linear`. With any other value the strip moves at once, with one warning for that scroll (DEC-330, DEC-342). |
````

**From tree to plan, after the plan's parts** (F-3)

Before:

````text
Plan readers return stored values that callers must treat as immutable.
````

After:

````text
Plan readers return stored values that callers must treat as immutable.

The plan a cell stores is its *target plan*: where everything rests. `frame-plan`
answers a plan drawn a number of pixels right of its rest. It shifts the tiles,
the container entries and their bars, leaves the floats and their titles alone,
and records the camera the tiles are then seen from. At an offset of 0 it answers
the plan itself. The WM process keeps the offset (SPEC-001 § Render sequence,
DEC-329).
````

### SPEC-003

**Tiers** (F-3)

Before:

````text
A tier's plan is its cell's stored plan restricted to its layer
(`layer-plan`). Composition
````

After:

````text
A tier's plan is its cell's frame plan restricted to its layer
(`layer-plan`): the stored plan, with a sliding strip where it was last drawn
(DEC-329). `target-tiers` composes the same tiers from the stored plans, for
render's motion step alone (SPEC-001 § Render sequence). Composition
````

### SPEC-006

**Pointer drags, Starting: the site** (F-3)

Before:

````text
- The pointer is over a window. `drag-start-site` looks through the tiers
  from the top down. It finds nothing
````

After:

````text
- The pointer is over a window. `drag-start-site` looks through the tiers
  from the top down. It reads their frame plans, so a press during a slide hits
  the tile drawn under the pointer, and it passes over a closed window to the
  open one beneath (DEC-332). It finds nothing
````

**Pointer drags, Starting: a sliding strip** (F-3)

Before:

````text
  only on what the user can see (DEC-128, DEC-133).
````

After:

````text
  only on what the user can see (DEC-128, DEC-133).
- A tile's strip is at rest. A press on a tile of a sliding strip focuses the
  tile and starts no drag. A float's drag starts and runs while the strip beneath
  it slides (DEC-339).
````

**Pointer drags, after Starting** (F-3)

Before:

````text
changed the old one, and `op_start_pointer` is sent.
````

After:

````text
changed the old one, and `op_start_pointer` is sent.

A scroll that a tile drag causes, by its press, a step or its release, is drawn at
once and does not slide (DEC-339).
````

**Pointer drags, Ending** (F-3)

Before:

````text
another open tile that no higher tier covers. The tile is read in the cell's
stored plan, the one last drawn, and not in the grab's: where the rings of two
tiles overlap the focused one wins, and the focus may have moved since.
````

After:

````text
another open tile that no higher tier covers. The tile is read in the cell's
stored plan, and not in the grab's: where the rings of two tiles overlap the
focused one wins, and the focus may have moved since. The stored plan is the one
last drawn there, because a strip is at rest under a tile drag. A closed window
takes no drop and covers none (DEC-332).
````

**Decisions** (F-3)

Before:

````text
  DEC-133, DEC-134, DEC-321, DEC-323.
````

After:

````text
  DEC-133, DEC-134, DEC-321, DEC-323, DEC-332, DEC-339.
````

### REQ-027

**criterion 3** (F-3)

Before:

````text
each event-stream subscriber's change queue (immutable snapshots only, DEC-303) and the control server's list of subscribers. The
````

After:

````text
each event-stream subscriber's change queue (immutable snapshots only, DEC-303), the control server's list of subscribers and the motion handoff (only whether a strip slides, DEC-341). The
````

### REQ-068

**a new criterion** (F-3)

Before:

````text
  "A swap changes nothing until the release, and drops only on an open tile the user can see.",
````

After:

````text
  "A swap changes nothing until the release, and drops only on an open tile the user can see.",
  "A resize or swap press on a tile of a sliding strip focuses that tile and starts no drag. A press on a float starts its drag, and the strip goes on sliding.",
````

### PRD-001

**Behaviour, Pointer** (F-4)

Before:

````text
programs it starts. No drag starts while a zoom is shown.
````

After:

````text
programs it starts. No drag starts while a zoom is shown. A press on a tile whose
strip is sliding focuses the tile and starts no drag.
````

### PRD-002

**Geometry and the plan** (F-4)

Before:

````text
and ordered bar list (DEC-035, DEC-230). |
````

After:

````text
and ordered bar list (DEC-035, DEC-230). The one a cell stores is its *target plan*. |
| target plan | The plan a cell stores: where everything rests. Time plays no part in it (DEC-329). |
| frame plan | The plan of what is drawn and hit now: the target plan, with its tiles, containers and their bars shifted to where a sliding scrolling strip was last drawn. Floats do not shift. It is worked out when read, never stored (DEC-329). |
| slide | The eased movement of a scrolling strip (a cell whose root has the rule `run-h`) from where it was last drawn to its place in the target plan, after its camera changes. |
| held window | The window that the first frame of a slide draws where it already was: the first in the new target plan's focus history that is a visible tile both there and in the plan last drawn (DEC-337). |
````

**Chrome** (F-4)

Before:

````text
and the chrome items the stored plan asks for. |
````

After:

````text
and the chrome items the frame plan asks for. |
````

**The WM process** (F-4)

Before:

````text
| mailbox | The queue through which other threads reach the WM thread. It is the only WM state shared between threads. |
````

After:

````text
| mailbox | The queue through which other threads reach the WM thread. ADR-002 lists everything that threads share. |
| ticker | The thread that asks river for a manage sequence for each frame of a slide, and sleeps while nothing slides (DEC-341). |
````
