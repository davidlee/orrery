# IMP-237: focus-window WINDOW [CONTEXT] selects a specific occurrence

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Proposal

Let a picker pass the occurrence the user selected to Orrery in one request.
Keep `focus-window WINDOW` and its existing placement rules for callers
choosing a window. Add an optional typed context argument for callers
choosing a particular membership, e.g. `orrery focus-window @X @B`.

ISS-078 is the concrete failure. The Emacs adapter can switch to B, ask for
X and read the focus pair back, but the pin can still win. The separate
requests also allow other actions to intervene and can leave the user in
another context on a refusal.

## Behaviour to try

- Resolve both targets and check membership and eligibility before changing
  anything. Focus the requested occurrence in one WM transaction. Refuse a
  closed window, stale context or missing membership without switching,
  attaching the window or falling back to another occurrence.
- Exercise two ordinary contexts sharing X, then a shown pin sharing X with
  the base. Check the snapshot's focus window **and** focus context. A
  successful visit to the pin can leave B current. A visit to B must
  actually select B's occurrence. Preserve memberships.
- DEC-261 requires focus to follow the drawn occurrence. Make the requested
  occurrence win placement before reporting success. A seat-history change
  alone would leave the wrong occurrence on screen. When a shown pin owns X,
  should the pin tier
  hide, should only this occurrence yield, or must the caller explicitly
  hide the pin first? Check what happens to unrelated pins and what persists
  after focus leaves. Keep this a design question.
- Check hidden floats, hidden pins, minimised ancestors and hidden pads
  against DEC-322 and the current command's refusal rules. Preserve existing
  one-argument callers (IMP-065, DEC-179). Check the new optional context
  in the live `commands` catalogue and cover both arities over IPC.

Start at `window-place`, `focus-window` and `focus-in-context` in
`src/commands/commands.lisp`. Both the shown-cell lookup and the eventual
focus operation must agree on the target. The headless River consumer is
`~/dev/orrery.el/river.py`. Its pinned case currently expects the adapter
to detect an incorrect visit. Keep the success witness in Orrery too.

## Resolution (2026-12-25)

`focus-window WINDOW [CONTEXT]` checks both targets, then shows CONTEXT and
focuses WINDOW there, in one command. A context of the sequence becomes current;
the pins or a pad are shown. Refused, changing nothing, when CONTEXT does not hold
WINDOW itself. The one-argument form is unchanged.

A shown pin or pad that also holds WINDOW is left in place and takes the keyboard
(DEC-489, the user's ruling). So (X, B) under a shown pin of X still reports the
pinned context, and a caller that must have B's occurrence hides the pins first.

Tests: `focus-window-told-a-context-*` in `t/commands.lisp`. Both arities and the
refusals were also checked once over the socket on a headless river, by a script
that was not kept.

Not done here: the orrery.el adapter still sends the one-argument form.
