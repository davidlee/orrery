# IDE-022: M-x: run any command by name through the socket, with the picker as its argument surface

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised from a user aside on 2026-12-07: "M-x <command> mode — a noctalia fzf popup
for all the commands."

## The substrate is already there

Nothing new is needed on the server side:

- `orrery commands` (SL-011, IMP-056) enumerates every command and query with
  its parameters, its doc and the doc's first line as a summary;
- `bin/orrery` is deliberately generic — `orrery [--json] NAME [ARG…]`, the last
  argument read from stdin with `-` (DEC-119) — and the server does the lookup,
  the type check and the dispatch on the WM thread;
- `--json` gives the whole item: `name`, `kind` (`command` / `query`),
  `parameters` (`name`, `type`, `optional`), `doc`, `summary`.

So the palette is a pipeline, not a feature:

```sh
orrery --json commands \
  | jq -r '.[] | select(.kind == "command") | "\(.name)\t\(.summary)"' \
  | noctalia dmenu \
  | cut -f1 \
  | xargs -r orrery
```

A tab separates name from summary because noctalia dmenu shows only what precedes
the tab (ISS-014). `xargs orrery` needs no second verb for the same reason the
client is generic. Add `and (.parameters | length) == 0` to `select` for a cut
that offers only nullary commands.

## What it changes in RFC-002

Two tensions, both for the better.

**Binding budget.** A key stops being a licence to use a verb; it becomes a
speed optimisation for the verbs used at speed. 62 root bindings serve 49
commands, and the honest consequence is that a new verb need not earn a binding
before it can be exercised at all — it is reachable by name on the day it lands.
That is the mechanism behind RFC-002's "add no root bindings" principle.

**Arguments.** The palette *is* an argument surface: `switch-context` followed
by a typed `3` is the Emacs model, and it needs no table change. IMP-019's
remaining need therefore narrows to *bound* keys carrying static or dynamic
arguments — which is exactly what a lambda already does with no IMP-019 at all
(§ Keybinding cost). The one thing typing does not solve is "the window I marked
A"; that stays a real gap.

IMP-056 predicted this in as many words — "one line per item (for fuzzel / rofi /
dmenu), --json (for jq)". This is that prediction used.

## Does it ship?

The pipeline above is user config and zero code, which is a defensible resting
place. What a shipped `pick-command` would add:

1. **`leave-keymap` first** — a sticky mode otherwise eats the picker's keys.
   This is exactly `pick-orphan`'s pattern.
2. **A safe list** — `exit-session` and `commands` itself should not sit beside
   `focus-left` in a fuzzy list. Either an `:interactive`-style flag on the
   table entry (a model change) or an exclusion in the query or pipeline.
3. **The second stage** — prompt for the remaining parameters, one per
   parameter with its type, so `switch-context`, `move-window` and
   `set-window-attributes` are usable from the palette. IMP-096's external prompt
   is the precedent for staging at all.
4. Consistency with the shipped pickers (`pick-orphan`, `attach-orphans`).

Recommendation: ship `pick-command` when the second stage exists. Until then the
pipeline belongs in `~/.config/orrery/init.lisp`, bound at root — `Super+x` is
the M-x analogue and costs one modifier, unlike the two-mod chords RFC-002
counts as dead on a home-row-mod board.

## What shipped (2026-12-07)

`pick-command`, bound to `Super+x`, at the user's direction — the pipeline tried
in a shell first, once it worked. It leaves the mode and spawns exactly the
pipeline above, with one exclusion: `exit-session`, because a mis-click ending
the session is a defect rather than a missing refinement. Argument-taking
commands are offered and answer with the server's argument error, which reaches
the session's stderr, not the screen.

Left open by that decision, in the order worth doing them:

- **Stage two** — prompt for the parameters the chosen command is missing. The
  `--json` the pipeline already fetches carries each one's `name`, `type` and
  `optional`, so nothing new is needed to build the prompt; IMP-096's external
  prompt is the precedent for asking at all.
- **A list that excludes the rest of the footguns** — `pick-command` itself (a
  picker over a picker), and whatever else earns an `:interactive`-style flag on
  the table entry rather than a name in a jq expression.
- The exclusion is a name in a shell string today, which is the shape a flag
  would replace.

## Open questions

- An argument-taking command offered from the palette fails with the server's
  argument error, which names what is missing. Is that an acceptable answer or
  the trigger for stage two?
- Where the palette lives: a noctalia surface is not orrery's chrome at all,
  which keeps DEC-019 (no in-process shell UI) intact and makes IDE-001
  unnecessary for this feature. Worth stating so the two are not conflated.
- Whether the same pipeline should be reachable from a terminal — it is, for
  free, which makes the palette also the discoverability tool for scripting.
