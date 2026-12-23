# SL-052 notes

## Design inquiry: rulings so far (to become DEC records when each inquiry settles)

### inq-1 — recognition

- Direction (user, 2026-12-23): pid descent at adoption; else, while a token
  claim is pending, hold the window as an orphan (configured, hidden) until
  xdg-activation delivers the spawn's token or a deadline passes, then place it
  normally; `:match` as escape hatch. Fork river to forward activation; patch
  must be easy to maintain indefinitely (upstream will not take it).
- (a) (user, 2026-12-23, "yes"): a pending token claim holds every new window
  that pid descent did not match. An app-id hint to `spawn` is optional and
  only narrows the hold.
- (b) (user, 2026-12-23, "yes"): the hold deadline is 0.5 s, in an exported
  variable `*activation-wait*`; STD-001 row in the perturbation run.
- (c) (user, 2026-12-24, "yes"): a token-matched window goes to the context
  current at spawn (recorded on the claim), focused only if that context is
  still current; a deadline-released window is adopted as normal at release
  (current context, normal focus rule).
- (d) (user, 2026-12-24, "yes"): `spawn` with no keywords is unchanged (no
  claim, token or hold). With a keyword it mints a token before launch, sets
  `XDG_ACTIVATION_TOKEN` in the child's env, and makes one claim. Adoption
  test: the caller's `:match` if given, else pid descent; pass → tag and
  place now; fail → hold for the token. No token-disabling `:match`.

## Evidence gathered in design

- Activation timing: Emacs (local build) copies `XDG_ACTIVATION_TOKEN` from
  emacsclient's env to the frame (`lisp/server.el:1459-1471`), sends it on
  raise only when the frame is visible (`src/pgtkterm.c:415-430`); frame
  creation waits for map-event at most `pgtk-wait-for-event-timeout`, 0.1 s
  (`src/pgtkterm.c:856-866, 7579`). Token therefore arrives after adoption,
  after the first configure and draw. Unmeasured; a headless-river
  `WAYLAND_DEBUG` measurement was offered and deferred by the user.
- River drops activation for windows (`river/Server.zig:527`, TODO for an
  rwm extension). New windows start shown; WM may hide
  (`river-window-management-v1.xml:484-509`). Orphans are "alive and hidden
  until an attach" (`src/wm/context.lisp:189`).
- Fork precedent: axis-bindings patch is additive (new XML, two modules,
  test; `build.zig` +3, `Server.zig` +5). Two upstream commits since the
  fork point.
