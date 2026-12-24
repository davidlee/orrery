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

A recognised window goes to the context that was current when the spawn ran,
and takes focus only if that context is still current. A window orrery does
not recognise in time is placed as any new window is, untagged. `spawn` takes
no placement keywords; a pad's launch keeps its own placement.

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

Settled in design (DEC-451, DEC-452, DEC-453, DEC-455, DEC-456, DEC-457,
DEC-458; ASM-007):

1. **River fork extension** (DEC-452): `river_activation_v1` in the user's
   river fork forwards every window activation to the WM and accepts
   WM-supplied tokens (`add_token`), and expires each token it registers
   after wlroots' 30 s TTL (DEC-458), mirrored in orrery as a constant.
   Branch `activation` on `axis-bindings`, tag `activation-3`, re-pin
   `flake.nix`, headless `test/activation.py`.
   The send-at-once compromise is documented in the design and commented in
   the river code. orrery binds it optionally and runs without it.
2. **The window records its pid** (DEC-457), with a pure bounded descent
   test over a parent lookup and a thin `/proc` edge.
3. **Claims separate recognition from placement** (DEC-453): `context` is
   where the window goes, `box` optional, plus `attributes` and `token`;
   held windows (orphans, proposed 0x0) are released by token, deadline or
   no pending claim, decided purely at each manage sequence and woken by a
   one-shot timer (cross-referenced with the ticker). A held window keeps
   its minimise request until placed (DEC-336), and the restart snapshot
   records it as held. Pads unchanged in behaviour.
4. **Recognition** (DEC-451): `:match` or pid descent at adoption; else
   hold for the token up to `*activation-wait*` (0.5 s); a hold waits
   no longer than the earlier of the claim's deadline and the token TTL; token
   match goes to the spawn's context, deadline release is normal adoption.
5. **`spawn` takes keywords** (DEC-455): `(spawn command &key attributes
   match app-id (lifetime 10))`; with any, all on the WM thread via
   `call-in-wm`; returns the process as today.
6. **A window designator by attribute** (DEC-456): `KEY=VALUE` (operator
   table, `=` only), one match or refused; `windows-with-attribute` for
   config. Migrate `config/projects.lisp:329`.

## Non-Goals

- Window rules (IMP-033). This slice makes attributes present at placement so
  rules can read them later; it adds no rules.
- Urgency (IMP-078). Unblocked by the extension, not built here.
- Per-occurrence metadata on the child (IMP-069).
- Windows whose client sends no activation token and does not descend from
  the spawn (e.g. some single-instance servers): they need `:match`.
- X11 `WM_HINTS` urgency or activation through Xwayland.
- Matching operators beyond `=` (room reserved by DEC-456).
- Pads using tokens or holds; `spawn` placement keywords.
- The Emacs side of the three bindings: which frame runs `consult-ripgrep`
  is config and Emacs work, built on this slice.
- Context attributes at spawn (SL-048 already writes those).
- ISS-013 (spawned clients inherit `LD_LIBRARY_PATH`), though it touches
  `spawn`.

## Risks, assumptions

- **Early activation** (ASM-007, invalidated 2026-12-24): Emacs activates after
  mapping, but foot does so before its first configure (EVD-004), where river
  drops the activation. pid descent recognises foot. A client that activates that
  early and does not descend from the spawn falls to the deadline, untagged
  (IMP-232).
- **pid matching is best effort** (DEC-457): reparenting misses; pid reuse
  can mis-tag.
- **Fork maintenance:** the extension lives on a permanently maintained
  fork; an upstream equivalent replaces it through one seam (DEC-452).
- **Delay:** windows arriving while a spawn waits may appear up to
  `*activation-wait*` late.
- **ADR-006:** a failing command that spawned keeps its process; the window
  arrives untagged (DEC-455). The rollback classification rows and the
  rollback test need SL-051's machinery: whichever slice lands second adds
  them (design sec-07).
- **Governance to amend at reconcile:** DEC-287, DEC-178, REQ-020, DEC-100,
  DEC-336, IMP-084 prose.

## Verification / closure intent

Design sec-07 (verification and impact) holds the plan: unit tests for descent, stat parsing, designator, claims, hold
decision, isolation and spawn lifecycle; two orrery river scenarios (token
path with the adoption test forced to fail; deadline release observed
passively, with a negative control) on the pinned patched river; the
fork's headless test, including token expiry;
acceptance by the user through the `Super+e d/f/g` bindings and
`config/projects.lisp:329`; POL-001 zero warnings; POL-002 green with a row
for `*activation-wait*`.

## Summary

Make `spawn` able to tag the window it starts: recognise it by pid descent
or a caller predicate at adoption, else hold it until the river fork
forwards its activation token; generalise window claims so placement is
optional; and let commands name a window by attribute.

## Follow-Ups
