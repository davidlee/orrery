# CHR-050: Split wm/pads.lisp: departures and tiers into their own files; a wm-pads reader; one move-outcome warning

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised 2026-12-21 after IMP-208, at the user's request ("is it worth a
refactoring pass over pads.lisp?"). Behaviour-preserving; the existing suites
are the net.

## Why

`src/wm/pads.lisp` (225 lines) holds three ideas, of which one is pads:

```
wm/pads.lisp
  pads        check-pad-name, ensure-pad, summonable-p, front-float,
              summon-target, summon-pad, pad-shown-p, shown-pad, pad-arrival
  departures  with-departures, capture-departures, departed-cell-p,
              settle-departures (DEC-284): settle seats after any display
              write; used by tiers, seat.lisp, commands, membership
  tiers       tier-shown-p, (setf tier-shown-p), reveal-float
```

## Sketch

1. Move departures to `src/wm/departures.lisp` and the tier writers to
   `src/wm/tier-visibility.lisp` (named after `t/tier-visibility.lisp`, which
   tests them); add both to `orrery.asd` (wm module). The `(declaim (ftype …
   leave-mode))` goes with departures (mode.lisp defines LEAVE-MODE later).
   Keep the file header comments with what they describe (DEC-295 note stays
   with pads). Amended 2026-12-21, agreed by the user: the existing
   `src/wm/tiers.lisp` (display reads) loads before pads, but the writers need
   WITH-DEPARTURES and `(setf pad-shown-p)`, so the order is
   `tiers → departures → pads → tier-visibility`.
2. A `wm-pads (wm)` reader beside `pad-context-p` (`src/wm/context.lisp`); the
   `pads` query (`src/commands/pads.lisp`, IMP-208) uses it instead of its
   inline `(remove :pad … :test-not #'eq)`.
3. One helper for the `:moved` / `:detached` warning that `send-window-to-pad`
   (`src/commands/pads.lisp`) and `unpin` (`src/commands/tiers.lisp`) each
   spell out: `warn-move-outcome` in `src/commands/tiers.lisp`, taking the
   command, the destination's phrase and the verb ("unpinned" / "detached"),
   so both messages stay word for word (`t/tier-visibility.lisp` checks
   `unpin`'s).

## Out of scope

- The send path (`send-to-pad`, `send-to-overlay`): IMP-209 reworks it.
- `src/commands/pads.lisp` otherwise: cohesive as it is.

## Done when

`just gate` green (lint 0 warnings); no test changed except to follow a moved
symbol, if any.

## Outcome (2026-12-21)

Done as amended; `nix develop -c just gate` green (26164 checks, Luau, lint 0
warnings); no test changed.

- `src/wm/pads.lisp` 225 → 131 lines; `src/wm/departures.lisp` (65) and
  `src/wm/tier-visibility.lisp` (37) new, loaded `tiers → departures → pads →
  tier-visibility`. `pad-arrival` gained its own section header.
- `wm-pads` exported from `orrery.wm`; the `pads` query reads it.
- `warn-move-outcome` answers the outcome, so `unpin` and `send-window-to-pad`
  each became one call.
