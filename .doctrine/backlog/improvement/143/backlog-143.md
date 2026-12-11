# IMP-143: Tags on windows: context names mark membership history, a key strips one, the finder shows them

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## What the user asked for (2026-12-11)

Tags — a list of them — on windows, occurrences and containers; probably in the
metadata slot we already have. Anything added to a context gets its name as a
tag; detaching leaves the tag intact. `Super+Shift+D` strips the tag. The
finder shows tags.

## Why a tag is not the `contexts` field

The `windows` query already names the contexts holding a window (`contexts`,
ids in sequence order). That field is **live membership**: detach the window
and it loses the context from the answer. The tag is **membership history**:
the places the window has been, kept after it leaves. That difference is the
whole value, and it is why the tag cannot be derived from state we already
publish.

## Where it lives: the window's attribute slot

Reuse SL-015's record rather than adding a second metadata concept —
`window.attributes`, written by `set-window-attributes` (SPEC-001), carried on
the `windows` query, already persisted in the restart state (format 2 saves a
window's attributes and a context's name). So tags survive a restart for free,
and the finder can already read them today with `--json` and `jq`.

## The key-shape tension (this decides the record's shape)

A context name is **any non-empty string** (`name-context`, `src/wm/context.lisp`)
— spaces, punctuation, any length. An attribute **key** is 1–64 characters from
`A-Za-z0-9._-/` (`attribute-key-p`, `src/model/attributes.lisp`). So a context
name cannot be a key: "web dev" is not spellable. The shape that fits is one
fixed key holding a **list of strings** — attribute values already admit an
array of 1–16 strings, each 1–256 characters:

```json
{"tags": ["web dev", "research"]}
```

Consequences worth naming:

- A context name over 256 characters, or a 17th tag, cannot be written. Today's
  bound then either refuses the attach (bad) or drops the tag (silent). Prefer
  dropping the tag and warning once, so a ridiculous name never costs a window
  its membership.
- `tags` is a flat list: nothing records *when* a tag was earned, and the same
  name re-attached simply stays. Order is the record's (sorted by key, lists
  verbatim), so append-if-absent is the write.
- Contexts are not the only writer, eventually: an external tool setting
  `tags` overwrites the list, so the write has to be read-modify-write like
  every other attribute write (`merge-attributes`).

## Write points

- `attach-to-context` and `move-to-context` (`src/wm/context.lisp`) — the
  command paths are `attach-window`/`attach-orphans`/`attach-to-*`-context and
  `move-window`/`move-to-*`-context.
- Adoption: a window arriving into the current context (`SPEC-001`'s adoption)
  gets the tag too, so a window carries the context it was launched in.
- `detach-window` / `detach-from-context` — writes nothing. That is the point.
- Retrofit: no. History starts at the first attach after this lands.

## Strip: `Super+Shift+D`

Unbound today (`Super+d` is `detach-window`). Two readings of "strips the tag":

1. strip **the current context's** name from the focused window — the inverse
   of "attach here", useful when a window was dragged through a context it does
   not belong to; or
2. strip **every** tag — a full clear.

Reading 1 is the composition that pays (attach/detach/strip all keyed on the
current context) and reading 2 is one line away whenever a context has no name.
Open question below; the sketch assumes 1.

## The finder

`pick-window` in the user's config (`Super+Shift+j`) is
`orrery windows | noctalia dmenu | orrery attach-window -`. DEC-171 (accepted)
says the picker line stays `title app-id id` and a picker that needs an
attribute filters the JSON. So "tags in the finder" has three shapes:

- **config, today**: `orrery --json windows | jq -r '…' | noctalia dmenu | …`,
  rebuilding the line with the tags in it, designator last and tab-separated
  (DEC-178). No code, and it prototypes whether the tags are legible in a line
  at all.
- **a filter argument**: `orrery windows --tag "web dev"` (or `--tag` repeatable),
  so the pipeline stays `| noctalia dmenu` and the server keeps rendering.
  Small, read-only, does not disturb DEC-171's line.
- **revise DEC-171** to put tags on the line. The heaviest, and it puts an
  open-ended string list into every picker line.

Prototype the first; promote to the second if the picker proves useful.
Note that the finder question is shared with IMP-139 (picker ergonomics).

## Scope: windows first

- **Occurrences** (the `child`) — IMP-069 defers per-occurrence metadata until a
  state really differs by context. A tag that is earned by a context is
  per-occurrence *data* but not per-occurrence *state* (it is history, the same
  in every context). So it does not open IMP-069.
- **Containers** — a container has no attribute slot, lives in the tree, and is
  rebuilt by tree edits; a tag there needs a place to live that survives an
  unwrap (DEC/DEC-252 territory) and a rule about what a tag on a container
  *means*. The user wants it eventually; v1 answers windows only, and the
  reason is recorded here so the widening is a decision, not a surprise.

## Work surface

- `src/wm/context.lisp` — attach, move, adopt paths gain the tag write.
- `src/wm/wm.lisp` — `write-window-attributes` is the one writer; reuse it, do
  not add a second.
- `src/commands/commands.lisp` — a `strip-context-tag` (or similar) command, and
  the default keymap entry if the binding ships by default (`scripts/perturb-defaults.lisp`,
  STD-001).
- `src/commands/queries.lisp`, `src/model/control.lisp` — only if the `--tag`
  filter is taken (a parameter type).
- Tests: attach/detach/strip behaviour, the bounds drop-and-warn, the
  restart-state round trip (the attribute half already exists).

## Governance

- DEC-100 (`window` holds what river reports and what orrery needs to talk to
  it) now has a third kind: what orrery says about the window itself. IMP-084's
  sketch already flagged this refinement; this item is the second writer, so
  the refinement is due.
- SL-015's design said "nothing inside orrery reads attributes in v1". Nothing
  here reads them for arrangement either — a tag reaches only the finder and
  the restart state — but orrery *writes* them now, which the design's framing
  should acknowledge in SPEC-001.

## Open at design time

- Strip one tag or all of them (§ Strip).
- The key name — `tags` reads well and is what the finder filters on; `labels`
  and `marks` are the alternatives.
- Whether a context **rename** rewrites tags on its windows, leaves them stale,
  or is impossible to do coherently (a rename silently splitting history).
- Whether the tag write happens for every attach or only for attachments the
  user made (a restore, a move across contexts, an emergent attach at startup).
- Whether `orphans` and `windows` report tags identically (they share
  `window-item`, so probably yes).

## The finder's line, given DEC-178 (2026-12-11)

Noctalia's dmenu shows the text before the first tab as the row's title and the
rest, hidden in compact mode, as a subtitle. So a line that is meant to be
*read* — tags included — carries its tags before the tab, and the designator
stays the last tab-separated field:

    notes  editor  [web dev]  [research]        @cwpcccd

That fixes which side of the pipeline the tags belong on: a `jq` transform over
`orrery --json windows` (prototype) or a server line that grows the tags. Both
leave the parser alone.

## The user's answers (2026-12-11)

- **Strip**: the current context's tag only — `Super+Shift+D` composes with
  `Super+d` (`detach-window`) as "no longer relevant to this task".
- **Key name**: `marks`, tentatively; `tags` was the sketch's, `labels` the
  other.
- **Finder**: prototype with `jq` over `--json`, not a filter argument yet.
- **Scope**: windows. Containers and occurrences stay deferred as above.
