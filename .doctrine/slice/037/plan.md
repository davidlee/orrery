# Implementation Plan SL-037: Camera animation: ease the scrolling camera through a pure motion layer

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The pure parts come first, then the thread that wakes the WM, then the render
step that uses both, then the rules for drags.

```text
PHASE-01 motion, frame plan, settings      PHASE-02 closed windows, tile-drag-p
        |                |                                  |
        |      PHASE-03 the ticker, parked                  |
        |                |                                  |
        +-------+--------+                                  |
                |                                           |
     PHASE-04 render moves the strip                        |
                |                                           |
                +---------------------+---------------------+
                                      |
                         PHASE-05 drags and slides
                                      |
                  PHASE-06 docs, failures, closing runs, live check
```

## Sequencing & Rationale

- **The ticker comes before the slide.** The other way round, a build would draw
  the first frame of a slide, where the strip already was, and then wait for
  something else to wake it. A parked ticker with an empty handoff is harmless.
- **The closed-window fix stands alone.** It mends today's behaviour and could be
  promoted by itself. The only tests it leaves for later are those during a slide.
- **PHASE-01 and PHASE-02 are independent,** and so are PHASE-02 and PHASE-03.
  One after the other is simpler, and is the default.
- **The slide stays off until the drag rules exist.** Between PHASE-04 and
  PHASE-05 a press on a partly visible tile would start a swap and a slide in one
  sequence, and the drop could land on another tile than the one under the
  pointer (RV-221 F-2). So `:duration` defaults to 0 until the last commit of
  PHASE-05. Every motion test states its own duration, so nothing is tested less,
  and main can be promoted after any phase. What stays
  open: someone who sets `:duration` by hand, on a build between the two phases,
  can meet that fault. The param is undocumented until PHASE-06, and the user is told at the end of PHASE-04.
- **The river test is in PHASE-04,** the first phase where it can pass. If a
  request from the ticker does not bring a frame, PHASE-05 should not start.

## Notes

- **A prototype of the whole design exists:**
  `research/raw/rv213-prototype-3.patch` (gitignored), with test cases beside it.
  It shows that the design works; it is not a draft of the code. It leaves out
  `make-reporting-thread`, the `settle-drags` change and the warning's wording, it
  puts model code in one file, and its names are not the design's.
- **`in-wm-settled` can return in mid-slide,** because river is idle between two
  ticks. It also requests a manage sequence of its own, so a river test that polls
  with it can drive a slide whose ticker is broken.
- **PHASE-05 turns the slide on by default.** From then on a unit test that scrolls a strip and then reads
  positions sees the first frame of a slide. The prototype passed both suites
  unchanged, so a test that breaks is news and not expected fallout.
- **A motion test that cannot tell moving from still proves nothing.** Each one
  checks that the offset is not 0 before it asserts what holds during a slide.
- **SL-036 (minimise) is still in design** and changes what a strip lays out.
  Neither slice waits for the other.
- **SL-035's live check is still open.** It may bring fixes to `context.lisp`;
  PHASE-04 edits that file.
- **Other sessions share this working copy.** Commit by path.
