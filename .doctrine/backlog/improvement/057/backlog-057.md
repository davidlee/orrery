# IMP-057: Orphaned windows: a first-class view and command, so every window reachable has a verifier

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From `docs/GLIVER-VS-ARGEN.md` §7 (point 3) and §8 (OQ-2), re-read against the
tree as built.

PRD-001 states an invariant: every window river reports is reachable by the user
"in some context, as a scratchpad, or by an explicit 'show orphaned windows'
command". PRD-001 §6 adds that a window detached from its last context "remains
reachable (invariant) and is reported to the user". REQ-007's acceptance
criteria point at the invariant. There is no requirement, no backlog item and no
code for the command the invariant names. An invariant with no mechanism cannot
be verified, and the property tests of PRD-001 §7 have nothing to assert beyond
"the window still exists in `wm-windows`", which is not reachability.

The note's argen answer, which is the cheapest correct one: detach destroys the
membership, leaves the window alive, and recovery is `window list` plus
`attach`. argen ships even that as an `example/init` binding rather than a
first-class view, which the note calls "a poor user experience" and orrery
should not repeat.

So: one view. A command that lists windows in no cell of the current context
(with app id, title and id, picker-shaped per IMP-056), and a way to attach the
chosen one. That gives the invariant a face, gives the user somewhere to look
when a window disappears, and gives the property tests a concrete answer to
"reachable by what?".

Not this item: auto-attaching orphans to a named landing context, which is
IDE-012; and the close-context policy itself (move to previous context, or
refuse), which is PRD-001 OQ-2 and belongs to SL-010's design.

Trigger: SL-010's contexts design, which decides when detach and orphan happen
at all; the requirements for this command should be written before the contexts
slice closes, so the invariant is not left unverified.

## Relations

- `after` IMP-003.
- References IDE-012, REQ-006, REQ-007, PRD-001 OQ-2, ADR-005.

## Resolution (2026-12-07)

Done as a small task (backlog + sketch, agreed by the user), without a slice.
By the time this was picked up, SL-010 had already built `orphans`,
`attach-orphans` and `attach-window <window> [context]`, and the `windows`
query already listed orphans with empty `contexts`. The missing piece was a
picker-shaped list of the orphans alone.

- `orphans` query (`src/commands/queries.lisp`): the same items and picker
  lines as `windows`, for `orrery.wm:orphans` only. Both are defined by
  `define-window-query`, so the window item's shape is stated once.
  `orrery.commands` shadows `orphans`; see ISS-019 for why.
- Recovery: `orrery orphans | noctalia dmenu | orrery attach-window -`
  (README). No default key binding: the default config does not assume a
  picker.
- Verifier: tests in `t/control.lisp`, as in RFC-001 Outcome 1. Closing a
  context lists its sole members and not its shared window, under the same
  ids. `attach-window` recovers one chosen orphan into a chosen context and
  the others stay. The picker-line designator test covers `orphans` too.
- Governance: REV-019 rewrote REQ-007 criterion 3 to name the query and the
  command.
- `command-warnings` moved from `t/context.lisp` to `t/fixtures/wm.lisp` now
  that two suites use it (STD-003).

Gate: `just test` 5790/0, `just lint` 0 warnings, `just integration` 876/0. Not run:
the POL-002 perturbation run (that policy applies per slice).

- 2026-12-07, follow-up at the user's request: `pick-orphan`, a shell command running the picker pipeline, bound to `o` in shape-mode (`Super+o`). The default config assumes noctalia.
