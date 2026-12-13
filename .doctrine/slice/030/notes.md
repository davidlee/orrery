# Notes SL-030: A pad slot: a second overlay context, sent to and summoned over the current context

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## The forward queue

This slice is the last of the three pieces settled on 2026-12-11, so its notes
carry what comes after it and what each later item inherits. The order here is
a queue, not a ranking (`RFC-003` §3.1 rules the same way).

| next | inherits from SL-029/030 | home |
|---|---|---|
| **IMP-127** — each tier has a bindable visibility toggle | Carries the flag this slice leaves always true. Wants `PLACEMENT-VISIBLE-P`'s third outcome ("present but not shown"), one settable and persisted flag per tier, focus fallback when the focused tier is hidden, and the query the control socket needs (`IMP-081`, `IMP-083`). The user's ask of 2026-12-11: a hotkey each for own floats, pins and the pad. | its own slice, third in the chain |
| **IMP-129** — setters, not toggles | The API shape for what IMP-127 binds; designed after the config prototype has been used for real. | backlog |
| **IMP-128** — zoom above the tiers | This slice keeps `SHOW-ZOOM` hiding every other entry for both zooms (`src/model/plan.lisp:1186`), so a maximised window hides the pin and the pad. A known regression against the ruling that a maximised window keeps the overlays; record it, do not fix it here. | backlog |
| **QUE-016** remainder | DEC-254 answered "shown together". Still open: how a pad's floats and the current context's are told apart beyond stacking, and what a float command that names no window means when two groups are shown. | knowledge record |
| **IMP-033** — window rules | Sending an app to a pad by app-id/title. The rule machinery also decides which pad a *new* window joins, which is the admission-target question IDE-015 raises. | backlog |
| **IMP-004** — multiple outputs | RFC-003 §2.8's a/b/c (slot on the seat, keyed by output, or on the seat recording its output; lean c). Parked until a second output is laid out. | backlog |
| **IMP-093** — floating containers | A pad holding a group, which IDE-015 wants for its per-app pads. Until it lands a pad holds single windows. | backlog |
| **IDE-024** — tiled composition | Unrelated to pads; shares the context entity and DEC-252's storage split. | idea |
| **IMP-122** — the stop shape | DEC-255 settled the outcome; the stop's shape lands with the implementation. `unpin` reads it. | backlog, `next` |
| **Promotion** | `pin`, `unpin`, `send-to-pad`, `show-pad` and the pad definitions live in `~/.config/orrery/init.lisp` (PRD-003). If they prove out, promoting them into `src/` is a separate item, and each `orrery::` reach in the config marks a missing extension point (DEC-223). | backlog, when it happens |

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-14 · research · SL-030

### Produced

- SL-029 (the seam and the pinned tier) — `needs` prerequisite.
- DEC-252, DEC-253, DEC-254, DEC-255 — the four rulings these two slices
  implement.
- `research/` under SL-029: the pre-design round, with the code census the
  composition leans on.
- `research/` under SL-030: the pre-design round (resolution 2026-12-14) — two
  read-only threads plus cross-thread findings, and a `src/model/display.lisp`
  selector added as its one scope delta.

### Learned

- The seam is the assumptions of two, not new machinery: `shown-cells`,
  `owned-windows`' fallback, `partitioned-contexts`, `t/tiers.lisp`'s
  exact-two assertion.
- "Hidden rather than dropped" is not what `plan-without` does, and REQ-038
  does not ask for it — reword the scope at reconcile.
- Omit the tier at `shown-cells` rather than thread a flag into the plan;
  pay the stale-pad-plan price once, explicitly.
- No display state is saved today, and restore demotes any role it does not
  know — the save half includes a partition-rule change, not just a field.
- DEC-253's switch half may already hold via `enter-context`'s overlay skip;
  test it before adding a mechanism.
- "Slot" collides with struct-slot vocabulary — the code needs another name.
- `pin`/`unpin` shipped in `config/commands.lisp`, not `src/` — the pattern to
  copy for `send-to-pad`/`show-pad`.
- Full findings: `research/research.md` (runtime tier, gitignored).

### Open

- Whether the spawn half of REQ-017 (a pad whose window is absent spawns its
  command) needs a primitive in `src/` or is config composition over spawn.
  Decide in design.
- Hiding a pad while one of its windows holds focus is a departure case DEC-263
  does not cover; either DEC-263 gains it or the fallback test stops being
  `overlay-cell-p`. Ask the user in design.
- **Deferring the persistence detail** (raised 2026-12-14; becomes a design OQ).
  Persistence splits three ways, and only the third is deferrable:
  1. the `:pad` role in a saved context — already a field `context-facts`
     carries; nothing to defer;
  2. `partitioned-contexts` learning `:pad` — **not deferrable**: it demotes
     every role it does not know, so a saved pad would come back as a sequence
     context with its windows moved. That corrupts pads rather than forgetting
     a slot;
  3. the slot's context and its `visible` flag as new saved state (format 3 →
     4) — separable. Deferred, pads return with windows intact but nothing
     shown, which is a smaller promise, not a wrong one. Cost: narrow SL-030's
     User Impact and Summary ("across restarts") and mint a follow-up item.
  Cheap hedge before cutting: plan persistence as the slice's **last phase**, so
  a cut is a phase-to-slice promotion made on evidence rather than a guess now.
