# Move a floating container to another context; send a run to a pad as one

## User Impact

A floating container, with its windows, its layout and its box, can move to
another context as one: by the move-to-context commands and the send picker.
A selected tiled run or container sent to a pad arrives there as one floating
container. Today both are refused ("a floating container cannot change context
yet"), and a pad receives one window at a time.

## Context

Originates from IMP-209, split off IMP-208 (the send picker) on 2026-12-21.

- A pad, like any overlay, draws floats only (DEC-257). A run can therefore
  reach a pad only as a floating container (IMP-093, SL-038).
- Floating a selected run as one container works (`toggle-selection-floating`,
  `toggle-floating-in-context`, `src/wm/membership.lisp`).
- Moving one doesn't: `move-items` (`src/commands/commands.lisp`) refuses a
  container or run held by a floating entry. IMP-093 lists "a floating
  container in a pad or on a pin" as left to do.
- DEC-351 (SL-038): a window inside a floating container sent to an overlay
  leaves its container. Its consequence: "a container or a run is still
  refused a move to another context". This slice supersedes or amends that
  consequence; the choice itself may stand.
- Sending to an overlay today (`send-to-overlay`, `src/commands/tiers.lisp`)
  handles one window: float it first if it tiles, then
  `move-window-to-context` with the box it was lifted with.

## Scope & Objectives

1. **Move a floating container between contexts** (WM membership): the
   container and its box leave the source cell's floating list and join the
   destination's, for any destination context, sequence or overlay. Lifts the
   refusal in `move-items`.
2. **Send a tiled run or container to a pad**: float it as one container in
   its source (as `toggle-floating` would), then move it (1).
3. **Send picker**: a pad row sends the selection, not only the focused window
   (IMP-208's `send-to-pad` path, `src/commands/pads.lisp`).
4. **DEC-351**: record its superseding or amended consequence.

Added by the design inquiry (2026-12-21):

5. `pin` and `unpin` act on the selection too (DEC-393).
6. A carry keeps the moved floating container selected (DEC-395). A new
   `carry-to-pad NAME` sends, summons and focuses the carried window; the
   picker's Shift+Enter on a pad row (existing or "Create pad") uses it.
   `carry-to-context` naming a pin or pad refuses before anything moves,
   replacing an error it meets today (DEC-395).
7. A send checks the whole selection first; the warning names the moved entry
   (DEC-397).
8. Summons reach windows inside floating containers; `summon-pad` takes an
   explicit target (DEC-398).
9. The whole-entry move opens held destination occurrences (DEC-399).

Added while drafting (2026-12-21):

10. When the destination already holds every selected window, the source drops
    them whatever the selection's shape, part of a floating container included
    (DEC-394, DEC-397).
11. `focus-window` and `raise-or-run` find a window in a hidden pinned or pad
    group; `raise-or-run` summons the pad once, with that window as target.

Decisions: DEC-393..399, DEC-210 (adopted). Revisions owed at reconcile:
`notes.md` § Revisions owed at reconcile.

## Non-Goals

- Floating containers inside embeds. (Sending a run selected in an embed is in
  scope: user, 2026-12-21. It floats in the embed's home and leaves from there.)
- Rendering an overlay's tree (DEC-257 stays: floats only).
- Restore-format changes beyond what a moved container already needs
  (format 9 holds a container in a floating entry; SPEC-004).
- IDE-031 (the tree picker selects containers).

## Affected surface (coarse)

- `src/wm/membership.lisp`, `src/wm/pads.lisp`: the whole-float move and the
  summon.
- `src/commands/commands.lisp`, `tiers.lisp`, `pads.lisp`: moves, carries,
  sends, and finding a window in a hidden group.
- `src/packages.lisp`: exports. `src/model/` changes in no behaviour.
- Picker (`contrib/noctalia/`): the pad rows, the send hint, the README.
- `docs/contexts.md`, `docs/keys.md`.
- Tests under `t/` and the picker's own.

By file and function: `design.md` § Code impact.

## Risks, assumptions, open questions

The design run settled every open question:

- **OQ-1 Pin.** `pin` and `unpin` take the selection, as `send-to-pad` does
  (DEC-393).
- **OQ-2 Box across outputs.** The box moves unchanged. A context has one cell
  today (DEC-093); IMP-004 owns per-output cells.
- **OQ-3 Already held.** The destination's own occurrences stay in place and
  open; the rest arrive (DEC-210, DEC-399).
- **OQ-4 Focus and selection.** A carry's focus follows, and the container stays
  selected (DEC-395).
- **OQ-5 Pinned source.** It stays floating (DEC-396).
- Assumption: `toggle-floating-in-context` can float a run in its source
  before a move without a new primitive (memory: "a pin or pad transfer needs
  no new primitive").

## Verification / closure intent

- Unit tests (pure where possible) for the membership move: windows, layout
  and box carried; source cell settles; departures run.
- Command tests: the moves, carries, `pin`, `unpin`, `send-to-pad` and
  `carry-to-pad` on a floating container and on a tiled run; refusals that
  remain; summoning a pad that holds a group.
- A headless or river test only where the unit tests can't show the effect
  (STD-005).
- `nix develop -c just gate` green, 0 lint warnings; the default-perturbation
  run green (POL-002).
- Send picker checked by hand (DEC-388: the panel is checked by hand).

## Summary

One membership capability (move a floating container between contexts) and
two uses of it (send a run to a pad; the picker's pad row sends the
selection).

## Follow-Ups

- IMP-093's remaining items. Of its line on a floating container in a pad or on
  a pin, one half is open: a window opened with the keyboard on such a group tiles
  in the current context instead of joining it.
- IMP-214: `toggle-floating` on a group in an overlay splits it.
