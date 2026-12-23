# spawn tags the window it starts; commands target a window by attribute

## User Impact

A config function or binding can start a program and give the window it
opens attributes in the same call:

```lisp
(spawn "ghostty -e zmx attach notes" :attributes '(("zmx" . "notes")))
```

Later, a command or a script names that window by attribute, not by a title
guess or an id it never learned:

```
orrery focus-window 'zmx=notes'
```

The window is placed as any new window is, unless the spawn asks for a
placement (as a pad's launch does).

## Context

From IMP-228. IMP-084 (resolved) gave windows extension attributes so a
launcher could "launch a window, mark it, and later find it", and REQ-020's
acceptance has a script set `project=acme` on a window by id. Neither end of
the loop is reachable from a spawn:

- `spawn` (`src/session/session.lisp:397`) runs `env … sh -c COMMAND`, takes
  no attributes, and knows nothing of the window that follows.
- A window argument parses only `@ID` (`parse-window-designator`,
  `src/model/control.lisp:130`; resolved by `id-resolver`,
  `src/commands/commands.lisp:1088`). Attributes are readable only from the
  `windows` query.
- The user's config works around it: `config/projects.lisp:329` finds a zmx
  session's window by piping `orrery --json windows` through `jq` on its
  title.
- Three `emacs-mode` bindings wait on this (user, 2026-12-23), not yet in
  `~/.config/orrery/bindings.lisp`: `Super+e d` dired, `Super+e f`
  `project-find-file`, `Super+e g` `consult-ripgrep`. Each wants an Emacs
  frame tagged (e.g. with its project) when spawned, then found again by tag.
  These frames come from `emacsclient -c`: the Emacs daemon makes the window,
  so its pid is the daemon's and **pid descent never matches**. They are the
  primary use case, not an edge.

What the code already has (read 2026-12-23):

| piece | where | fit |
|---|---|---|
| window claims: one-shot "the next new window a predicate accepts", lifetime, sweep, callback | `src/wm/claims.lisp` (SL-030, DEC-287) | the recognition mechanism; documented as generic. But a claim always admits its window as a float at a box (`admit-claimed-window`): recognition and placement are fused. |
| adoption branch: claim → `admit-claimed-window`, else `place-in-context` | `src/wm/wm.lisp:592` | where optional placement lands |
| `river_window_v1.unreliable_pid` (protocol v2), sent once at creation, before the first manage sequence | river `protocol/river-window-management-v1.xml:1038`, `river/Window.zig:476` | orrery ignores it; handlers for the sibling `identifier` event are at `src/river/river.lisp:125` |
| attribute write with bounds | `write-window-attributes`, `src/wm/wm.lisp:83` | reused at match time |
| ASM-006 (validated): pad launchers set app-id before first commit | — | app-id matching already works; pid matching needs no such assumption |

## Scope & Objectives

1. **The window records its pid** (if design keeps pid matching). Handle `unreliable_pid`; store it on the
   window. A pure predicate decides "pid P descends from process R" from a
   pid→parent map; a thin edge reads `/proc`.
2. **Claims separate recognition from placement.** A claim's placement
   becomes optional; with none, the window is adopted as any new window is.
   A claim can carry attributes, written when it matches, before placement.
   Pads keep their float placement through the same mechanism.
3. **`spawn` takes keywords** (`:attributes`, `:match`, placement, lifetime)
   and, when any is given, makes a claim whose default predicate is pid
   descent from the spawned process. Without keywords it behaves as today.
4. **A window designator by attribute**, for commands over the socket and in
   Lisp, with a lookup helper. Migrate `config/projects.lisp:329` to it.

## Non-Goals

- Window rules (IMP-033). This slice makes attributes present at placement so
  rules can read them later; it adds no rules.
- Per-occurrence metadata on the child (IMP-069).
- Matching a window from a single-instance server that offers no way to set
  the new window's title or app-id at launch (e.g. a running browser). Such a
  launch needs `:match`. No protocol signal reaches the WM (xdg-activation
  tokens do not).
- The Emacs side of the three bindings: which frame runs `consult-ripgrep`
  is config and Emacs work, built on this slice.
- Context attributes at spawn (SL-048 already writes those).
- ISS-013 (spawned clients inherit `LD_LIBRARY_PATH`), though it touches
  `spawn`.

## Risks, assumptions, open questions

- **ASM (to record):** a window's `unreliable_pid` is the spawned process or
  a descendant for ordinary apps. Fails for Xwayland windows (pid is
  probably Xwayland's) and for single-instance servers.
- **Race:** `spawn` must add the claim before the window can arrive. Claims
  are WM-thread state; `spawn` can run off-thread, so the claim goes in
  through `call-in-wm-if-running` before the launch, then learns the pid.
- **Open (design):** what an attribute designator means when it matches
  several windows (first in a stable order, or refuse); its syntax on the
  socket against DEC-112's successor and DEC-178 (designator in the last
  tab-separated field).
- **Open (design):** what `spawn` returns, and whether any caller uses the
  process handle it returns today (callers in `src/commands/` and the user's
  config ignore it, read 2026-12-23).
- **Open (design), the main one:** how a spawn recognises its window.
  Candidates: pid descent (ordinary apps; misses daemon-made windows); a
  minted **title token** that `spawn` hands to the command and the claim
  matches in the window's first title (`emacsclient -c -F
  '((name . "TOKEN"))'`, `foot --title`, `ghostty --title`; needs the title
  set before the first manage sequence, like ASM-006 for app-id); a caller
  `:match` predicate. Which is the default, and how the token reaches the
  command, are for design. Research: which launchers set a title or app-id
  at launch, and whether river delivers the title before adoption.
- **Open (design):** the claim key of an anonymous spawn: minted, or the
  caller's.
- **Socket surface:** a new designator form widens REQ-020's interface.

## Verification / closure intent

- Unit tests: pid descent over fixture maps; claim matching and settlement
  with and without placement; attribute designator parsing and resolution.
- A river test (STD-005: only where a unit test cannot show it): a spawned
  client's window carries the given attributes and is placed normally; a pad
  still floats.
- `config/projects.lisp:329` uses the designator; POL-001 zero warnings;
  POL-002 default-perturbation run green.

## Summary

Make `spawn` able to tag the window it starts, by generalising window claims
so placement is optional and matching defaults to the spawned process's pid;
and let commands name a window by attribute.

## Follow-Ups
