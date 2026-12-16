# Implementation Plan SL-036: Minimise: shade, fold and shelve a window without detaching it

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

First the mark and everything that must cope with it, then what makes it safe
to keep, and only then the ways to set it. Until PHASE-09 nothing in orrery
minimises a window, so each earlier phase leaves an orrery that behaves as it
did, but for ISS-048's fix in PHASE-08.

```text
PHASE-01 the mark, who is suppressed
        |
PHASE-02 rules give a minimised child a bar   <-- SL-037 lands before this
        |
        +--------------------------+
        |                          |
PHASE-03 edits beside a bar   PHASE-05 shaded floats, stacking order
        |                          |
PHASE-04 master-stack              +----------------+
                                   |                |
                        PHASE-06 bars drawn   PHASE-07 the keyboard
                                   |                |
                                   |     PHASE-08 saved, sent, published
                                   |                |  (format 7: the upgrade
                                   |                |   is needed from here)
                                   |     PHASE-09 commands, client request
                                   |                |
                                   +-------+--------+
                                           |
                                PHASE-10 gestures
                                           |
                    PHASE-11 docs, closing runs, upgrade, live check
```

## Sequencing & Rationale

- **SL-037 first.** Both slices change `plan.lisp`, the strip's camera and the
  drag code. SL-037 started on 2026-12-16. Only PHASE-01 can run beside it: they
  share `src/wm/context.lisp` and `src/packages.lisp`, in different functions.
- **`master-stack` has a phase of its own.** It carries most of the hard cases of
  design section 3. Leaving out its `:collapses` trait until PHASE-04 gives it
  the generic bar in the meantime, so PHASE-02 and PHASE-03 end green without it.
- **Nothing in PHASE-05 to PHASE-08 needs PHASE-03 or PHASE-04.** Those two can
  move later, or run beside them in a workspace of their own. PHASE-09 is gated
  on both. One after the other is the default.
- **Stacking before the filter.** PHASE-07 takes suppressed windows out of the
  history that floats are stacked by today. In the other order a shaded float
  would drop beneath the others for a phase.
- **Saving before setting.** A file of format 6 cannot hold the mark, so format 7
  comes before the first command that writes one.
- **The first size proposal goes with the format.** The new process takes every
  window of a restored session as started, so both changes need the same check of
  the old process. Together they cost the user one upgrade. This is also why
  ISS-048 is not fixed earlier, on its own.
- **The commands before the gestures.** Between PHASE-09 and PHASE-10 a
  minimised window is brought back by command, and a click on its bar does
  nothing.

## The upgrade of the live session

From PHASE-08 on, a restart onto a promoted build reads format 7 and refuses the
live file of format 6. The user promotes at their own pace, so this can happen
before the slice is finished. SL-035 had the same step (CHR-042), and the user
restarted before it was run and rebuilt the layout by hand.

- PHASE-08 ends with the script, its rehearsal, the steps in a chore, and the
  user told.
- The steps are carried out at the first restart onto a build that has
  PHASE-08, whenever that is. PHASE-11 is the latest point.
- The order matters: promote, then check from the REPL that no window has
  `window-width` 0 and stop in the same form. The old process saves a last time,
  the script converts, and only then does the successor start.
- The loop in river's init starts a new orrery one second after the old one
  exits. The script pauses that loop while it converts, and resumes it whatever
  happens. CHR-042 relied on being faster.
- What stays open: if the old process crashes between the promotion and the
  conversion, the successor starts fresh. The rehearsal's copy of the file is
  then the way back.
- It only helps a restart inside the running river. After a new login there is
  no arrangement to keep.

## Notes

- **A history given to a pure test has no suppressed window in it** until
  PHASE-07 makes the WM do the same. A plan test that passes a suppressed window
  first in the history tests a case that cannot arise.
- **A strip slides by default once SL-037 has landed.** A WM-level test that
  minimises a column and then reads positions sees the first frame of a slide.
  It states `:duration 0` or reads the stored plan.
- **`plan-inputs` is called through `multiple-value-call` in several places,** in
  `src` and in `t`. A fifth value shifts the arguments of each, so the lambda
  lists and the callers change in one commit.
- **The test package uses `orrery.commands`.** A helper in `t/` named like a new
  command redefines it, and every test then tests the helper (SL-035 PHASE-05).
- **A rule without `:collapses` is given the first child when nothing is open.**
  The design lets the active child be NIL, and also says that a rule in a user's
  config works without change. Such a rule may read its active child, so it never
  sees the NIL. Recorded as a variance in the commitment ledger.
- **The sentences "no expectation that stood is edited" are the regression
  check** for trees without the mark. An expectation that breaks is news.
- **PHASE-02, PHASE-07, PHASE-08 and PHASE-10 are the large ones.** Their sheets should
  order the work as commits of their own: in PHASE-02 the split, the evaluator,
  then each rule; in PHASE-07 EX-1 to EX-4 first (the filter, the readers, the
  refusal and the fallback), green by themselves, then navigation and arrivals;
  in PHASE-08 events and queries first, since they need no river and no
  rehearsal, then the format, the first proposal and the cutover; in PHASE-10 the pure value, tiles and containers, then floats.
- **The vertical bar has a spike** in `.doctrine/state/slice/036/spike/`. It shows
  that the turn works and reads well; it is not a draft of the code.
- **Other sessions share this working copy.** Commit by path.
