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
     Cheap; but any context switch in between breaks the way back. Not bound
     today; `Super+grave` is free in `config/bindings.lisp`.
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

## Prototype, sketched and not built (2026-12-30)

To be tried in `~/.config/orrery` first: two commands in `commands.lisp`, bound in
`bindings.lisp` under "Context".

- **Keys** (user, 2026-12-30): `Super+Ctrl+Home` and `Super+Ctrl+End`, both free. The user
  named the pair, not which is which. Taken as Home for descend (to the embed's *home*) and
  End for return; to be confirmed in use.
- **Which embed:** the one that shows the focused window. That covers a whole embed selected
  too, since the focus stays on a window in it. On the host's own window, a pin or a pad:
  nothing.

Not run or tested:

```lisp
(defcommand descend ()
  "Switch to the context of the embed that has the focus, keeping the focused window."
  (let ((home (orrery.commands::focused-context)))
    (when (and (sequence-context-p *wm* home) (not (eq home (current-context))))
      (focus-window (orrery.wm:focused-window) home))))

(defun embeds-current-p (context)
  "True when CONTEXT's tree embeds the current context."
  (find (orrery.wm:context-id (current-context))
        (orrery.model:tree-embeds (cell-tree (orrery.wm:context-cell context)))
        :key #'orrery.model:embed-context-id :test #'equal))

(defcommand ascend ()
  "Return to the context that embeds the current one, the most recently used, keeping the
focused window; with none, to the last context."
  (let ((window (orrery.wm:focused-window))
        (host (find-if #'embeds-current-p
                       (append (remove-if-not #'orrery.wm::context-visited-p
                                              (orrery.wm:recent-contexts))
                               (orrery.wm:context-sequence *wm*)))))
    (cond ((null host) (last-context))
          (t (switch-context host)
             (when (showing-cell window)
               (focus-window window))))))
```

Read in the code, and worth keeping:

- The host list is the visited contexts by recency, then the sequence, as ruled above.
  `recent-contexts` alone is not enough: it puts unvisited contexts in creation order.
- `focus-window` with a context refuses a window the context only shows through an embed, so
  the return switches first and then focuses with no context.
- The `showing-cell` guard matters: a float of the home is not shown by its embed, and
  `focus-window` with no context would then switch straight back to the home.
- Check which names each package exports. Each `::` reach marks a gap (DEC-223); the known
  ones are `focused-context` and `context-visited-p`.

To check: down and up with a tile; from a float of the home; an embed minimised in the host;
two hosts; nesting, one level a press; no host; a pin with the focus.
