# IMP-019: Keymap targets that carry arguments

Raised by the user during the SL-003 design (2026-12-04): "I wonder if 'no
arguments' will prove to have exceptions eventually. Umbriel has plenty of
commands which take an argument."

Today a keymap target is a function of no arguments (SL-002). An
argument-taking function such as SL-003's `(set-rule rule)` or
`(move-edge edge delta)` is bound through a lambda, which is anonymous: it
has no name or documentation to show in a key listing (DEC-019 wants named,
documented extension points).

Decide whether a binding may name a command with arguments, for example
`("Super+m" (set-rule overlay))`, and how such a target prints and is
introspected. Note `defkeymap` currently evaluates a non-symbol target
form, so the syntax needs care.

SL-003 ships eight nullary `grow-*` / `shrink-*` commands over
`move-edge`; with this item they could become bindings of one command.

## Second trigger: cycling over a chosen list of rules (2026-12-08)

The user asked for a `cycle-rule` that takes a list of rules, for example to
toggle a container between `share-h` and `share-v`. The behaviour needs no
code: `next-rule` reads `*rules*` when it is called, so a named command can
rebind it.

```lisp
(orrery:defcommand toggle-share ()
  "The selection's container: side by side, or stacked."
  (let ((orrery:*rules* '(share-h share-v)))
    (orrery:cycle-rule)))
(orrery:bind "Super+t" 'toggle-share)
```

The gap is the binding, not the rule. A keymap target has no arguments, so
each such list needs its own wrapper command. This item would let one
binding carry the list. An explicit list argument on `cycle-rule` alone was
considered and set aside: `(&optional target &key order)` falls into the
optional/keyword trap, and an all-`&key` signature breaks DEC-020's terse
`(cycle-rule :root)`.

With SL-020 (DEC-222), `next-rule` removes root-only rules from the bound
`*rules*` below the root, so a user's list that names `run-h` still skips it
there.

## Third trigger: on-screen help, and a stopgap to remove (2026-12-16)

The user, in SL-035's design: lambdas read badly in on-screen help. SL-035
therefore ships thin per-tier commands beside `show-tier`, `hide-tier` and
`toggle-show-tier`, which take the tier (DEC-320). Once a key can bind a command
with its arguments, remove the per-tier ones. The pad commands, bound through
closures, gain from it too.

## Sketch (2026-12-20)

Step 3 of RFC-008. Put to the user, who asked for it to be built in a fresh
session. The arity check below was added afterwards and has not been discussed.

```lisp
("Super+1" (switch-context 1))
("Super+apostrophe" (raise-or-run "com.mitchellh.ghostty" "ghostty"))
("Super+Shift+Left" (move-then-tail :left))
("t" (group-span tabbed))
```

- **Syntax.** A list target whose head names a command is a *call*: stored as
  data, run on the press. `(lambda ...)` and `#'name` are evaluated, as now.
  `defkeymap` evaluates every list target today (`src/session/keymaps.lisp`), so
  any other evaluated form changes meaning; the only list targets found in the
  repo are lambdas.
- **Arguments are literal**, not evaluated: `(group-span tabbed)`, no quote.
  `bind` takes the same value: `(bind "Super+1" '(switch-context 1))`.
- **Shown by name.** Key help and the failed-binding warning
  (`src/wm/bindings.lisp:109`) print `switch-context 1`, not a lambda.
- **Checked when bound (proposal).** Compare the arguments with the command's
  parameters in the command table, and warn as `warn-unresolved-target` does.
  Evidence: on 2026-12-20 nine config keys failed on the press with "invalid
  number of arguments: 3", because the config was ahead of `raise-or-run`
  (ISS-058). Nothing warned at load.

To settle while building: a call whose command is defined later (a symbol target
warns and binds; do the same), and where `target-kind`
(`src/model/keymap.lisp`) puts a call.

Surface: `src/model/keymap.lisp` (target kinds), `src/session/keymaps.lisp`
(`defkeymap`, `bind`, the warning), `src/wm/bindings.lisp` (dispatch, warning),
the lambda rows in `shape-mode` and `selection-mode`
(`src/commands/commands.lisp`), README § Commands, `docs/contexts.md:78`,
`t/session.lisp`.

Afterwards, in the user's `~/.config/orrery/bindings.lisp`: the four loops become
rows, `layout-rule-mode` loses its lambdas, and `move-then-tail` and `apply-rule`
become commands. `move-window` takes the window before the destination, so
`Super+Shift+N` needs a command that moves the focused window to a context.

Out of scope, possible follow-ups: removing the per-tier commands (third
trigger) and the `grow-*`, `focus-*` families; the arrow row (RFC-008, step 4).

## Built (2026-12-20)

As sketched; the user agreed the argument check. Settled while building:

- **Check.** Counts the arguments against the function's own parameter list
  (`sb-introspect`), not the command table: `group-span`, `cycle-rule` and a
  config's plain functions are not in the table. A bare name is checked as a call
  of no arguments. Types are not checked, nor is a key rechecked when its command
  is redefined.
- **Defined later.** A call of an undefined name warns and binds, as a symbol does.
- **`target-kind`.** A call is a `:command`; `target-call` gives the command and
  arguments of any command target, and `run-target` applies them.
- **Evaluated targets.** `defkeymap` evaluates a form headed by a macro or a
  special operator, and takes any other literally.
- **Failure warning.** It prints the call as Lisp, `(SWITCH-CONTEXT 1)`.

Evidence: unit and integration suites green, lint clean. The user's config of
this date, loaded up to its START call in a throwaway image, gave no warnings.

Left: the config's lambdas become rows once `stable` has this (RFC-008, step 3),
with its key-help panel, which names only symbol targets. The per-tier and
per-direction commands are IMP-189.
