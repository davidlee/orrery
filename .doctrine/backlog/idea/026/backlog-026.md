# IDE-026: Noctalia plugin: the current layout rule in the shell bar, plus other orrery state

<!-- Backlog item body — context, detail, links. This prose is free-form and is
     never structurally parsed (the storage rule). -->

## What it is

A Noctalia (Quickshell/QML) bar plugin that shows orrery's state where the
session shell already puts status: at minimum the focused container's layout
rule and context; plausibly the tree's summary, zoom marks, and a click that runs
an orrery command. Noctalia is the user's shell; orrery already talks to it
through the control socket (SL-011, `orrery` CLI) for pickers and prompts.

## What already exists

| piece | where |
|---|---|
| control socket: commands and queries over JSON lines | SL-011, `src/model/control.lisp` |
| contexts published as workspaces, so a bar can show them | IMP-062 (resolved) |
| layer-shell binding for external bars/launchers | IMP-039 (resolved) |
| orrery as the session WM; noctalia launches as a service | IMP-005 (open), IMP-038 (open) |

So the query side needs nothing new: a plugin can shell out to the `orrery` CLI
or speak the socket directly.

## The real question: polling or a feed

A bar that asks "what rule is the focused container in?" once a second shows a
stale answer for up to a second, and a widget that re-renders on every query costs
wakeups. The honest answer is a **state-change feed** — IMP-008 ("State-change
feed for external programs") is exactly that and is open. Until it exists, a
plugin polls; the item should say which it does, and that a feed is the enabler
rather than inventing a second push mechanism.

Note RFC-001 / PRD-003's line on external programs: orrery does not draw the
session shell, so this stays a plugin in the shell, not a built-in bar.

## Questions

- What does the plugin show, at what density? A rule token per container needs a
  layout diagram, not a string, to be legible.
- One plugin or a family (layout, contexts, windows, key help)?
- How does it identify the focused container given ids are orrery-internal
  (SL-009) — is a query needed for "focused container: rule, child count"?
- Interaction: click to run a command (IMP-019's argument-carrying bindings are
  open, so the plugin likely needs a named command, not a binding).

## Layout icon: the shape discussed (2027-01-02)

From IMP-186's sketch and an informal review of it. The user wants the icon orrery draws
in its own bars (`*layout-icons*`, `src/model/icon.lisp`) for the layout rule of the
container that holds the focused window. Read in the code, not built:

- **A new event, `focused_container`**, with a snapshot field: `{"container":{"id","rule"}}`,
  null without a focused window or for a float in no container. Not a field on `focus`: a
  rule can change while the focus stays, and `focus` carries `since` and `lasted` for how
  long the keyboard stayed. It is the seat's own focus, so a launcher or the lock leaves it.
- **Where the rule comes from:** the second of `lineage` in `cell-holding-tree` of the cell
  `keyboard-focus` gives. That should be right in embeds and floating containers too.
  `bar-icon` is the same answer from a plan.
- **Not the `tree` query:** it costs a process per change, and lists no rule above a window
  directly under an embed.
- **Traps in the keys plugin:** `Help.wanted` answers nil for an event with no keymap, so a
  container event would close an open help panel: dispatch by event first. An orrery that
  does not know the event refuses the whole subscription, key help and badge included,
  until it is restarted.
- **Drawing:** image files made from `*layout-icons*`, even-odd per shape. noctalia reads
  SVG; `ui.image`'s `colorize` may need a later plugin API than the plugin's 57. A rule
  with no icon shows none.
- **Where it shows:** the widget IMP-186 added, `orrery/keys:passthrough`, which the user has
  in their bar. The icon is there normally and the badge replaces it in passthrough; with no
  container to name it is hidden. Keep the widget's id, so that bar settings go on working.
- **The plugin's name:** noctalia lists a plugin's only bar widget under the plugin's name, so
  this one is "orrery key help", which the user could not find. Proposed: "orrery keys and
  layout", with an `icon`. Not yet confirmed by the user.

## Built (2027-01-02)

The user agreed the sketch, the name "orrery keys and layout", and noctalia 5.8.0 as the
plugin's minimum (plugin API 62, for `colorize`) the same day.

- **orrery:** the `focused_container` event and snapshot field, `{"container":{"id","rule"}}`.
  `state-focused-container` in `src/wm/restore.lisp` works it out.
- **`lineage` no longer recurses.** The snapshot must not (the deep-tree test caught it), so
  the walk is an explicit list, as `tree-leaves` has it.
- **Icons:** `contrib/noctalia/keys/icons`, written by `just layout-icons` from
  `*layout-icons*`; a unit test fails while they differ. They are always the built-in set.
- **Plugin:** `follow.luau` shares the rule, and `bar.luau` (was `passthrough.luau`) draws
  the icon, or the badge in passthrough. The ids are unchanged. An event that does not tell
  of the keymap leaves open help alone (`tellsOf`).
- **No fallback for an older orrery.** It refuses the subscription, so key help, icon and
  badge are down from when noctalia loads the new plugin until orrery restarts. `follow`
  tries again every 2 s.

Evidence:

- Unit tests: tiled, nested, lone float, floating container, pin, pad, embed, no focus.
- Seen in a sandboxed headless session with noctalia 5.8.0: the icon follows a rule change,
  the badge replaces it, a lone float hides it, open help survives a rule change, and it is
  gone when orrery stops. It shows on a side bar too.

Promoted the same day, and orrery restarted: the running one sends the event. The user
confirmed it ("looks good").

Not built, and in no open item: the rest of this idea (context, zoom marks, a click that
runs a command).

## Related

- IMP-008 — the state-change feed (soft prerequisite).
- IMP-062 — contexts as workspaces; the precedent that made a bar view possible.
- SL-011 — the control socket and CLI.
- IMP-118 — the same information drawn in a bar orrery owns; the two should not
  disagree about the vocabulary (rule token, zoom marks).
