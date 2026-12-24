# ISS-078: A visit to a shared window in the current base can focus its pin instead

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Reproducer

The Emacs picker offers “visit this view in B”. If the same window is also
pinned, the visit can land on the pin. Checking the current context and
focused window separately gives a false success. The distinction matters
even when the application receives the right keys. A subsequent command
acting on the focused occurrence can now act on the pin.

Reported by the orrery.el agent under headless River. See
`~/dev/orrery.el/river.py`, the pinned case after the four twin-frame visits.
The user reports this persists after SL-054 landed.

1. Focus window X in sequence context B. Pin it, keeping the pin shown.
2. Run `attach-window @X @B`. Confirm X belongs to B and the pinned context P.
3. With B current, run `focus-window @X`, as a picker visiting B would do.
4. Read the subscription snapshot. Observe `current.id = B`,
   `focus.window.id = X` and **`focus.context.id = P`**. Visiting B via the
   adapter now reports the mismatch. Visiting P explicitly succeeds.

## What needs resolving

The user chose (X, B). The socket only let the caller name X. Today's
one-argument command explicitly accepts a shown pin. `window-place` takes
the shown route, and `showing-cell` searches the stack top down
(`src/commands/commands.lisp`, `src/wm/tiers.lisp`). Making B current again
does not disambiguate it. SL-054 addressed keyboard delivery and fallback
when the focus changes. This reproducer concerns which occurrence wins.

Use the case above as an Orrery regression witness. Verify a caller can
request B and get (X, B), then request P and get (X, P), checking the
reported focus pair after each action. Resolve the visibility policy for
the competing pin explicitly. IMP-237 proposes a way to convey that choice.

## Resolution (2026-12-25)

Accepted as it stands. IMP-237 lets a caller name the context, which settles every
case but this one: a shown pin still wins over the occurrence beneath it, by the
user's ruling (DEC-489). Reopen if that proves a problem in practice.
