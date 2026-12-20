# Implementation Plan SL-044: Tab bar as tabbed's axis: move and entry along the bar

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

One phase. The change is two handlers, one shared entry function, one
constant and a one-line `reach-step` edit, all in `src/model/`, with pure
`tree-move` tests in one file. Splitting it would put a handler in one phase
and its tests or its config retirement in another, with nothing to gain.
Single-phase plan: no commitment ledger (`lib:reference/commitment-ledger.md`
§ When).

## Sequencing & Rationale

Within the phase, TDD order:

1. Red. Edit `t/direction.lisp` (design sec-4): flip the no-place row, add the
   six worked moves, rename the overlay test. Run the unit suite and confirm
   the failures are exactly the `b :top` flip and the first four new rows.
2. Green. `+tab-bar-axis+` in `chrome.lisp`; `entry-along` and the
   `default-entry` refactor; `tabbed-step`, `tabbed-entry`; the two traits.
3. Refactor. `reach-step` reads `+tab-bar-axis+` (behaviour-neutral; the
   DEC-391 reach tests guard it). Read the diff against sec-2 and sec-3.
4. Retire the config prototype from `~/.config/orrery/join.lisp` (design
   § Records and follow-ups, last phase), without reloading the live session.
5. Gates: `just gate`, `just integration`, `just perturb`, in a fresh
   `nix develop`.

`entry-along` is extracted from `default-entry` before `tabbed-entry` uses
it, so the default path is covered by the existing no-axis and axis entry
tests the moment it moves.

## Notes

- Risk: tests outside `t/direction.lisp` that move windows into or within
  `tabbed` (e.g. `t/commands.lisp`, `t/embeds.lisp`, integration) may encode
  the old order walk or after-recent side entry. EX-4 says how to judge a
  failure: flip it only if DEC-392 supersedes what it asserts.
- Shared working copy: CHR-050 edits `orrery.asd`, `src/packages.lisp`,
  `src/commands/`, `src/wm/`. Commit SL-044 by explicit path (EX-7).
- Out of scope: ISS-060 (accordion slot vs enter); overlay (IMP-162 D2).
- Reconcile owes the records in design § Records and follow-ups (DEC-039,
  DEC-024, IMP-162, ISS-036, IMP-032 notes; SPEC-002 REV). Not phase work.
- The research advisory reports drift only in `slice-044.md` and the new
  `design.md`, both authored after research; no source premise moved
  (re-grepped at planning: `tab-spans`, `reach-step`'s side test,
  `default-entry`, `axis-step` in `side.lisp`, `tabbed`'s traits, the test
  rows, load order in `orrery.asd`).
