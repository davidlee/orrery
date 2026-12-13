# IMP-150: Floats and pins look like what they are: a distinct ring per role, not one ring for every window

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user (2026-12-13) alongside three other float improvements: a
floating window and a pinned one should be identifiable at a glance, from their
chrome.

## What exists

Every window is ringed the same way. `inner-border` / `outer-border` are single
style values (`src/model/style.lisp:24-25`, defaults at `:188-192`) and chrome
paints a `:ring` strip and a `:shadow` strip per window with no notion of what
kind of window it is (`src/wm/chrome.lisp:159-165`).

A float's only current tells are indirect: it is raised above the tiling layer,
and it alone gets a shadow — `float-shadow` (`style.lisp:49`), assembled in
`src/wm/cell.lisp:52-57`. Nothing distinguishes a pinned window from an
ordinary one.

The plan already knows the answer: `plan-layer` returns `:floating` for a
window in the floating input, `:tiled` otherwise (`src/model/plan.lisp:1068-1071`,
over `window-layer` at `src/model/tree.lisp:910`). So the role is available
where chrome is built; only the style vocabulary and the painter are missing.

One catch: the composed plan's floating input is one list, so a float of the
current context, a pinned context's float and (SL-030) a pad's float all read
`:floating` today. The tier is lost at that point, and the distinction this
item wants is *tier*, not a boolean. SL-029's tier order — own floats < pinned
< pad — is the source the role should be read from.

## Sketch

A small role vocabulary — `:tiling`, `:floating`, and a third for the pinned
layer — carried on the chrome item, and a style key that maps role to ring:

    :ring-roles '((:tiling . (inner outer))
                  (:floating . (inner outer))
                  (:pinned . (inner outer)))

Chrome picks by layer instead of by constant. Weight and colour are both
available there, so the choice of *how* they differ is a separate question
below.

Alternatives considered:

- **A bar badge or marker** (a dot, a different bar background). Cheapest to
  read, but bars exist only under `tabbed` today and arrive for other rules
  under IMP-116, so it cannot be the only channel.
- **Shadow only** — already the de-facto float tell; extending it to pins
  distinguishes nothing and loses at small sizes.
- **A second outer border for floats.** Colour-blind safe, no new key, but
  costs geometry in `style`'s padded-area arithmetic.

## Questions

- **OQ-1 — what "pin" means here. Settled (user, 2026-12-13): "they're the
  same thing".** A *pinned context* (SL-029, done; `toggle-pinned-focus`) and a
  *sticky window* (IDE-017, which is marked fulfilled by SL-029) are one idea,
  not two: the pin is a context outside the sequence, shown through its floats
  only. So the third role is "a window shown from the pinned tier", read off
  the tier rather than off the window — which absorbs SL-030's pad slot as a
  fourth name in the same vocabulary when it lands.
- **OQ-2 — role default vs rule style.** IMP-033 lets a window rule set rings
  per window. Order has to be stated: role default, rule override, selection on
  top (as `selection-colour` already does).
- **OQ-3 — neighbours.** IMP-119 (shadows for gapped tiles, started) touches
  the same painter, and ISS-032 (resolved) fixed how float rings are raised;
  both should be read before the painter changes.

## Provenance

No slice. One style key, one plan field carried to chrome, one painter branch.
