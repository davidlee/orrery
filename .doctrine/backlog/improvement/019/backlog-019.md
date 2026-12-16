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
