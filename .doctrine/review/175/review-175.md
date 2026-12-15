# Review RV-175 — code-review of CHR-036

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Commits 3ab00354 and e7299cef, against CHR-036, IMP-067, IMP-157 and DEC-234.
Two pi first passes: behaviour (coordinates, stale state, focus path, regions
against drawn tabs) and design and tests (duplication, layering, stale text,
surviving mutants). Every claim kept was checked against the code or by running it.

## Synthesis

**Overall**: solid.

**Synopsis**: the behaviour held. What drifted was the text around it, and two
guards had no test. All four findings are fixed.

Refuted: a press lost for want of a pointer position. River sends
`pointer_position` when the seat is new, before any interaction
(`Seat.zig:868-889`). A title on the root container would fail
`press-region-holds-p`, but a title rides a container child, so none exists.

Standing limits, both on CHR-036: a touch on a bar of several tabs resolves by the
mouse's position, and any unbound button presses. Neither change has been tried in
the user's live session.

**Haiku**:
The strip spoke alone;
now every bar hears the press.
The comments lagged on.
