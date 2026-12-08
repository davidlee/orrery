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

## Related

- IMP-008 — the state-change feed (soft prerequisite).
- IMP-062 — contexts as workspaces; the precedent that made a bar view possible.
- SL-011 — the control socket and CLI.
- IMP-118 — the same information drawn in a bar orrery owns; the two should not
  disagree about the vocabulary (rule token, zoom marks).
