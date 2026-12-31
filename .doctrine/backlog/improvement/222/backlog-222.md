# IMP-222: Descend into an embed: switch to the embedded context, and return to the host

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Raised by the user, 2026-12-23.

## Want

A command, with a binding, that **descends into** an embed: it makes the
embedded context (the embed's home) current, on the same output, so its tree
fills the cell instead of the host's leaf. A second gesture **returns** to the
host.

```
host H:  [ win-a | ->K ]          descend          K:  [ win-b | win-c ]
              focus in K's leaf   ---------->           focus kept on win-b
                                  <----------
                                    return
```

## To settle

1. **Which embed.** The one holding the focused window (the focus is in the
   home's tree, `rfc-003-command-targets.md` "in an embed"), or the embed leaf
   selected in the host. With neither, refuse or do nothing.
2. **Focus after descent.** Keep the focused window if it is in the embed;
   otherwise the home's last-focused window.
3. **Nesting.** *Ruled by the user, 2026-12-23:* one level per press, down
   and up.
4. **Return.**
   - *MRU:* `last-context` already exists (`DEC-105`: goes only to a visited
     context), so descend-then-`last-context` returns with no new state.
     Cheap; but any context switch in between breaks the way back. Bound to
     `Super+grave`.
   - *Stack (popd):* descend pushes the host; `ascend` pops. Survives
     intervening switches; costs a per-seat (or per-cell) stack, and a rule
     for entries whose context is deleted or no longer embeds the target.
   - *Ascend by structure:* go to a context that embeds the current one. No
     state, but a context may be embedded in several hosts (IDE-024), so it
     needs a choice: most recently current host, then MRU.
   **Ruled by the user, 2026-12-23: ascend by structure.** Return goes to a
   context that embeds the current one; with several hosts, the most recently
   current. No stack.
   *Ruled, same day:* hosts never current are ordered by their position in
   the context sequence, after the visited ones; with no host, return falls
   back to `last-context`.
5. **Return focus.** Back in the host, focus the window that was focused in
   the home, now shown through the leaf.

## Relations

- `IDE-024` (tiled composition: embeds), `SL-043` (its prototype trial).
- `rfc-003-command-targets.md` lists context commands (`switch-context`,
  `last-context`, …) as acting on the context, not a tree; descend is a new
  one there.
- Neighbours: `IMP-210` (join into an embed: moves a window in, not the
  view), `IMP-049` (MRU history traversal).
- Could be tried first in `~/.config/orrery/init.lisp` over
  `switch-to-context` and `last-context`.

## Prototype, in the config (2026-12-30)

Built and awaiting the user's trial; promotion follows that. The code is in
`~/.config/orrery/commands.lisp` ("Into an embed and back"): the commands `descend` and
`ascend`, and the helpers `embeds-current-p` and `current-host`. The keys are in
`bindings.lisp` under "Context".

- **Keys:** `Super+Ctrl+Home` descends (to the embed's *home*) and `Super+Ctrl+End`
  returns. The user named the pair, not which is which: *to be confirmed in the trial*.
- **Which embed:** the one that shows the focused window. That covers a whole embed selected
  too, since the focus stays on a window in it. On the host's own window, a pin or a pad,
  `descend` does nothing.

### Checked

In a scratch image, on the test fixtures (`host-wm`, `run-command`), with
`just check-config` clean. Nothing was loaded into the live session, and no key was pressed.

| case | result |
|---|---|
| down and up with a tile | the focused window is kept both ways, over what each side last focused |
| up from a float of the home | the host, on its own last focus: an embed shows no float |
| up to an embed minimised in the host | the embed is **reopened**, with the window focused |
| several hosts | the most recently used; of those never visited, the first in the sequence |
| nesting | one level a press; a window two levels down is not shown in the outer host, which takes its own last focus |
| no host | `last-context`; with no visited one, nothing |
| a pin with the focus | `descend` does nothing; `ascend` returns and the pin keeps the focus |
| no window | neither does anything |

Not checked: `descend` from a pad, and either command while a switch previews.

### Gaps it marks (DEC-223)

Exported by no package, so reached with `::`:

- `orrery.commands::focused-context`: the context that holds the focused window, through an
  embed.
- `orrery.commands::focused-window`: the config's `integrations.lisp` reaches it too.
- `orrery.wm::context-visited-p`: `recent-contexts` puts unvisited contexts in the order they
  were made, and nothing exported tells them apart.

Exported by its layer, but not by the `orrery` facade: `context-id`, `context-cell`,
`recent-contexts` and `context-sequence` (`orrery.wm`); `tree-embeds` and
`embed-context-id` (`orrery.model`).

### For the promotion

- Bare `recent-contexts` is not enough for the ruled order of hosts: see
  `context-visited-p` above.
- `focus-window` with a context refuses a window the context only shows through an embed, so
  `ascend` switches first and then focuses with no context.
- The `showing-cell` guard matters: `focus-window` with no context on a float of the home
  would switch straight back to the home.
- Reading `cell-tree` alone finds every embed: no float holds one.
- A return reopens an embed minimised in the host (user, 2026-12-30: "yeah i think so",
  before the trial).
- Retire the config's copy and its two rows.

### The user's trial so far (2026-12-31)

On the keys: "don't have anything better in mind but again, not wedded to them as is". Not yet
a verdict: the prototype stays in the config.
