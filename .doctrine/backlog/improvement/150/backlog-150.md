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

## Request, 2026-12-22 (user)

"pinned windows - should get identifiable chrome: pin icon; different colour."
Pins first; floats can follow on the same mechanism.

## Revised sketch, 2026-12-22 (agent, not yet agreed)

Correction to "the tier is lost" above: each tier's plan is evaluated with its
own context's style (`cell-style`, `src/wm/context.lisp:161`), and chrome reads
`plan-style` per plan (`src/model/chrome.lisp`). A pinned window's rings and
bar are already painted from the pinned context's style. No role vocabulary is
needed; what is missing is that a context may override only `:inner-gap`,
`:nested-gap` and `:title-bars` (`+context-style-keys+`, `style.lisp:391`).

1. Colour: widen `+context-style-keys+` to the chrome colour keys (`:rings`,
   `:inner-border`, `:outer-border`, `:bar-focused`/`-active`/`-inactive`,
   `:bar-border`). Check restart-state save and load of the new values (rings
   are structs).
2. Icon: a style key `:title-badge`, a string (default NIL) put before the
   label in `item-label` (`chrome.lisp:1186`). Shipped default for the pin: a
   Nerd Font pin glyph. Shows only where a title or tab bar shows (IMP-171).
3. Surface: a config call that sets the pinned context's style changes; the
   shipped config gives pins a colour and the badge.

Config prototype possible for colour only, by setting the pinned context's
style changes through `orrery::` (gap: restart-state validation refuses the
keys).

Colour (2026-12-22): aqua is taken by embeds (user). Free in the gruvbox
palette across shipped and user config: purple and red. Proposed purple:
`#d3869b` focused, `#b16286` unfocused.

## Revision, 2026-12-22 (user steer; agent design, not yet agreed)

User: "it's the bar colour mostly I want different. let's try a dark orange."
Rings stay as they are; the bar is the channel.

Design change: the pinned look belongs to config, not to the pinned context's
runtime changes. Context style changes are saved in restart state and
validated against `+context-style-keys+` on load
(`restart-state.lisp:564`); a bad value fails the restore. So instead of
widening the context keys, add one global style key, `:pinned`: a plist of
style changes laid over the pinned context's style when its plan is made
(`cell-style`). Set by `set-style`, not saved, nothing to migrate. `:pad` and
floats can take the same shape later.

    (set-style :pinned '(:bar-focused ("#af3a03" "#ffffff")
                         :bar-active ("#5c2c10" "#b8a090")
                         :bar-inactive ("#3a2010" "#999988")
                         :title-badge "<nf-oct-pin> "))

`:title-badge` as before. Colours are a first guess to tune live.

## Implemented, 2026-12-22 (agreed by user: "yeah")

- `src/model/style.lisp`: style keys `:title-badge` (nil or a string) and
  `:pinned` (a plist of style changes; refuses `:pinned` and
  `+context-style-keys+`, so the pin's look and a context's own toggles never
  touch one setting). `pinned-style` lays the changes over a style, answering
  the style itself when there are none.
- `src/wm/context.lisp`: `context-tier-style`; `context-style` builds over it
  and caches every result, so a pin with no changes of its own still answers
  one object (plans compare styles with `eq`). Restart state saves only a
  context's own changes, so the look is never saved.
- `src/model/chrome.lisp` `item-label`: the badge goes before every label but
  an empty one, embeds included.
- Shipped `config/init.lisp` and the user's config: bars dark orange
  (`#af3a03` focused; brown-tinted active and inactive) and nf-oct-pin
  (U+F435) as the badge.
- Tests: `t/style.lisp`, `t/context-style.lisp`, `t/chrome.lisp`; the facade
  list in `t/layers.lisp` takes the three new readers. `just gate` green, lint
  0 warnings.

Not done:

- Tab colours (`:tab-*`) are not set for pins: a tabbed group in the pin keeps
  the global tab colours. Add `:tab-*` to `:pinned` if wanted.
- Spec drift, needs a revision: SPEC-003 § context style says "a pin or a
  pad, which has no changes, follows `*style*`"; SPEC-005's facade table lacks
  `style-title-badge`, `style-pinned` and `pinned-style` (and already lacked
  `strip-centre`, `strip-centre-fitting`, `pad-dim`'s neighbours — check).
- The unit suite reports "10.4 s, over its 5 s budget" on this machine; not
  checked whether that predates this change.
- Not tried live: the badge shows only where a title bar shows (IMP-171).

Live, 2026-12-22: user promoted; the init file loads with `:pinned` (no failure
in session.log since 12:08). Pins done; floats, the other half of this item's
title, remain open.
