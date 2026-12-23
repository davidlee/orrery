<!-- doctrine:section sec-01 -->
## What changes, and where the boundary sits

### What the user gets

A config function or binding can start a program and give the window it opens
attributes in the same call:

```lisp
(spawn "emacsclient -c -e '(dired \"~/dev/acme\")'"
       :attributes '(("project" . "acme")))
```

When orrery recognises the window as the spawn's, it writes the attributes
before it places the window. A window rule could read them at placement,
though this slice adds no rules. A recognised window goes to the context that
was current when the spawn ran, and takes focus only if that context is still
current. A window orrery does not recognise in time is placed as any new
window is, untagged. Later, a command or a script names the window by
attribute, not by a title guess or an id it never learned:

```
orrery focus-window 'project=acme'
```

With no keywords, `spawn` behaves exactly as today.

The hard case is the primary one. The user's `emacs-mode` bindings (`Super+e
d`, `f`, `g`) spawn `emacsclient -c`. The Emacs daemon makes the frame, so
the window's process is not the spawned process or one of its children. The
signal that does reach such a window is the **activation token** of the
xdg-activation protocol. The spawn puts a token in the child's environment as
`XDG_ACTIVATION_TOKEN`. Emacs copies the token to the frame and sends it back
when it raises the frame, after the frame has mapped. River drops window
activations today, so the user's river fork gains a small extension that
forwards them to the window manager (WM).

### What changes in the program

```mermaid
flowchart LR
  subgraph orrery
    spawn["spawn (session)"]
    claims["window claims + held windows (wm/claims)"]
    adopt["adoption and release (wm)"]
    desig["window designator KEY=VALUE (model/control, commands)"]
  end
  subgraph river fork
    ext["river_activation_v1"]
    wlr["wlroots xdg-activation"]
  end
  client["client (e.g. Emacs frame)"]
  spawn -- "add_token(token)" --> ext
  ext -- "add_token + expiry" --> wlr
  spawn -- "launch, XDG_ACTIVATION_TOKEN" --> client
  spawn -- "install claim" --> claims
  client -- "activate(token)" --> wlr
  wlr -- "request_activate" --> ext
  ext -- "activation_requested(window, token)" --> adopt
  adopt -- "match, tag, place" --> claims
  desig -- "reads attributes" --> adopt
```

The diagram shows who owns each step. orrery mints the token and gives it to
river before the launch. The client hands the token to wlroots. The fork
passes the activation, with the WM's own window object, back to orrery, which
matches it to the spawn's claim.

Six pieces change:

1. **The river fork gains `river_activation_v1`** (DEC-452, DEC-458). It
   takes tokens from the WM, expires them, and forwards every window
   activation to the WM.
2. **A window records its pid** (DEC-457). A pure descent test decides
   whether a window's process descends from a spawned process.
3. **A window claim separates recognising a window from placing it**
   (DEC-453). A claim names where its window goes and floats it only when it
   carries a box. It can carry attributes and a token, and it can hold new
   windows hidden until the token arrives.
4. **Recognition** (DEC-451). At adoption, the claim tests a window with the
   caller's `:match` predicate if one was given, and otherwise with pid
   descent. A window that fails the test is held, as an orphan, while a
   token claim it could belong to is pending: one whose token river can
   still accept and whose app-id hint, if any, the window satisfies. The hold
   ends when the token arrives or `*activation-wait*` (0.5 s) passes. On
   stock river there are no tokens, so nothing is held.
5. **`spawn` takes keywords** (DEC-455): `attributes`, `match`, `app-id`,
   `lifetime`. With any of them, it runs in one call on the WM thread: it
   registers the token and flushes before the launch, then installs the
   claim, which knows the launched pid, before any window can be adopted.
6. **A window argument accepts `KEY=VALUE`** (DEC-456). It names the one
   window whose attribute matches, or it is refused.

Pads keep their behaviour. A pad's claim keeps its box, app-id matching, no
token and no hold.

### In scope

- The river fork extension, its tests and the re-pin of `flake.nix`.
- The window's pid, descent and the `/proc` parent lookup.
- Claims with optional placement, attributes, a token and held windows.
- `spawn`'s keywords.
- The attribute designator and `windows-with-attribute`.
- Migrating `config/projects.lisp:329`, which finds a zmx window with `jq`
  over titles, to the designator.

### Out of scope

- Window rules (IMP-033). Attributes are present at placement, so rules can
  read them later.
- Urgency (IMP-078). The extension unblocks it: a foreign token's activation
  is a window asking for attention.
- Pads using tokens or holds, and placement keywords on `spawn`.
- Windows that send no token and do not descend from the spawn (some
  single-instance servers). They need `:match`.
- Activation through Xwayland, and X11 urgency.
- Matching operators other than `=`. DEC-456 reserves the syntax.
- The Emacs side of the three bindings, and per-occurrence metadata (IMP-069).

### What governs this

| source | how it binds |
|---|---|
| ADR-002 | Claims, holds and attributes are WM-thread state. A hold's timer only requests a manage sequence. A spawn with keywords runs on the WM thread. |
| ADR-003 | Descent, the hold release decision and designator parsing are pure. `/proc` and river requests are thin appliers. |
| ADR-006 | A spawn inside a failing command keeps its process and loses its claim. The window then arrives untagged, which is accepted and documented. |
| DEC-287 | The claim this slice generalises. It is amended at reconcile: matching may follow adoption, and a match floats the window only when the claim has a box. Its oldest-first matching, lifetime and settle order stay. |
| DEC-172 | Claim attributes are validated when the claim is made. A held window's record can still change before release, so a refused merge at release places the window untagged, with a warning. |
| DEC-178, DEC-119 | The designator reads the last tab-separated field and is parsed server-side by the parameter type. |
| DEC-100, DEC-193 | The pid is per-window state, transient and not saved in restart state. |
| DEC-223 | `:match` and the claim callback are documented arguments, not hooks. |
| REQ-020 | External control gains targeting by attribute. |
| POL-001, POL-002 | Zero warnings. `*activation-wait*` gets a row in the perturbation run. |
| STD-001 to STD-005 | Tests supply their own config, state behaviour, share helpers in `t/fixtures/`, wait on events, and use river only for what a unit test cannot show. |

Checked and not binding: ADR-004 (the layout tree is untouched) and DEC-171
(the `windows` query already carries attributes).

