# IMP-228: spawn tags the window it starts: a claim marks the spawned window's attributes, and commands target a window by attribute

## The gap

IMP-084 gave windows extension attributes so that a launcher could "launch a
window, mark it, and later find it". Neither end is reachable:

- `spawn` (`src/session/session.lisp`) runs `env … sh -c COMMAND` and takes no
  attributes. Nothing links the process to the window it creates, so a caller
  never learns the window's id. IMP-084 assumed a launcher "that holds a window
  id"; none does.
- A command's window argument parses only `(:id ID)`
  (`parse-window-designator`, `src/model/control.lisp`). Attributes are
  readable only from the `windows` socket query; neither Lisp nor the socket
  can find a window by attribute.

## Evidence for the shape

- Window claims (SL-030, `src/wm/claims.lisp`) already say "the next new
  window a predicate accepts gets this treatment, then this callback", with a
  lifetime and a sweep. They are the right mechanism, but a claim always
  admits its window as a float at a box (`admit-claimed-window`): placement
  is fused with recognition. Claims are documented as "generic, not
  pad-specific, so window rules can reuse it"; this item is that reuse.
- river sends `river_window_v1.unreliable_pid` (since v2): the creating
  process's id. orrery ignores it today.
- xdg-activation tokens would be the reliable link, but the WM never sees
  them.

## Recognising the spawned window

| signal | catches | misses |
|---|---|---|
| window pid is the spawned process or a descendant | ordinary apps, including ones `sh -c` forks | single-instance apps whose server makes the window: `footclient`, `emacsclient`, an already-running browser |
| app-id / `:match` predicate | anything with a known app-id | two same-app windows opened together |

Default: pid descent; `:match` overrides.

## Sketch

```
spawn COMMAND &key attributes match placement lifetime
  │
  ├─ launch; remember the pid
  └─ add a claim: predicate = match, or "pid descends from the spawned process"
                    │
  adoption ─────────┘  matched window: write attributes at match time, before
                       placement (so rules, IMP-033, and hooks see them); then
                       placement given → that placement (pads)
                       none        → normal adoption (current context, focus)
```

1. Split claims into recognise+mark and place; placement optional. Pads keep
   theirs. One mechanism, not a parallel one.
2. Record `unreliable_pid` on the window. The descent test is a pure function
   of a pid→parent map; reading `/proc/*/stat` is a thin edge.
3. `spawn` takes the keywords and returns the claim key.
4. A window designator by attribute, e.g. `(:attribute KEY VALUE)`, for
   commands and the socket, plus a Lisp lookup helper. Open: what a designator
   matching several windows means (first in stable order? refuse?).

## Open questions

- Ambiguous attribute designator (above).
- Does `spawn`'s return change break callers that use the process handle?
  (`pads.lisp` passes its own `:spawn`; audit the rest.)
- Claim key for an anonymous spawn: minted, or required from the caller?

## Not a config prototype

Each step reaches internals (`add-window-claim`, the pid event, adoption), so
a config copy would only mark extension-point gaps (DEC-223). Go straight to
implementation; slice it if the claim split proves larger than it looks.
