# IMP-163: Camera placement: centre the focused column, with auto-centre as a policy

RFC-006 priority 3. Today the camera only follows: when the focused tile
leaves the viewport it lands `:margin` pixels inside the crossed edge, then
`camera-within` keeps the strip's ends flush with the viewport edge
(`camera-following`, `camera-within` in `src/model/camera.lisp`; DEC-218
and its amendments). There is no centring: a focused column beside a wide
empty stretch still sits at the edge.

## Proposes

- a camera placement policy: edge-follow (today), centre, and/or auto-centre;
- decide where the policy lives: per-context, style, or a root param.

## Open

- Whether centring may show space beyond the strip's ends; today
  `camera-within` forbids it ("columns that fit never scroll").
- How centring interacts with the scrolling affordance (IMP-161).
- Whether centring is animated (IMP-103; IDE-035).

## Sketch, agreed 2026-12-21

Modelled on umbriel (`~/.local/src/umbriel/src/layout/scrolling.cpp`), where
the user ran `center_focused = "on_overflow"` with `center_underfull_strip` at
its default (on). The user asked for all of these ("all of them, ideally"):

| root param | value | camera |
|---|---|---|
| `:centre` | `:never` (default; any unknown value) | today: follow the focused tile, kept within the strip's ends |
| | `:always` | centre the focused column |
| | `:on-overflow` | centre it when it and its neighbour on the side the focus came from cannot share the viewport; else follow the pair as one rect |
| `:centre-fitting` | `t` (default nil) | a strip that fits is centred, whatever the focus |

- The policy lives on the run-h root's params, beside `:margin` (DEC-221): it
  is per context and adds no perturbation rows.
- Centring may show space beyond the strip's ends (resolves the first open
  question). A column wider than the viewport is always followed.
- Centring uses the column (the root's child), so moving the focus within a
  column does not scroll.
- "Where the focus came from" is the most recent window of the history in
  another column, so nothing new is stored (umbriel stores a focus side).
- Animated for free: any camera change slides (DEC-334).

## Built 2026-12-21

`strip-camera` and `came-from-column` in `src/model/plan.lisp`;
`camera-centring` in `src/model/camera.lisp`; `run-centre`,
`run-centre-fitting` and `run-columns` in `src/model/builtin-rules.lisp`.
Tests are in `t/camera.lisp` and `t/plan.lisp` § Centring. DEC-218 is amended,
and SPEC-002's run-h row, ADR-004's camera passage and the run-h notes in
`src/packages.lisp` are updated.

Left out:

- a one-shot `centre-column` command (umbriel's `column-center`): a centred
  rest that outlives later replans is new cell state. A command that sets the
  `:centre` param would be cheap to try in the config first.
- IMP-161: `:centre-fitting` may be enough of the scrolling cue; that card
  decides.
- IMP-175: the selection's far end could become another input to
  `strip-camera`'s "column to show".

To check live: under `:always`, a press on a column off the centre focuses it,
so it slides under the pointer. A super+drag press focuses first too, so the
strip moves under a drag at its start (DEC-334, DEC-339).

## Config options, 2026-12-21

The config prototype (a `centred-strip` command that set the root's params
after `strip`) missed strips made any other way: the user's Super+Shift+s
still ran the shipped `strip`. The user asked for usable config options and
chose style values: `:strip-centre` and `:strip-centre-fitting`, the defaults a
root's `:centre` and `:centre-fitting` override (`run-params`; DEC-221
amended). Global only: not a context style key. The perturbation run sets them
to `:always` and t, and passes.

## Resolved 2026-12-21

Promoted; the user confirmed the centring on screen ("yep"). The user's config
sets `:strip-centre :on-overflow` and `:strip-centre-fitting t` in its
`set-style`, and the `centred-strip` prototype is retired. Left open
elsewhere: a one-shot centre command (above), per-context values, IMP-161,
IMP-175.
