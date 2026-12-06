# IMP-062: Bar shows contexts: publish them as workspaces over river-workspace-v1

Delivers the bar half of REQ-026 without a socket. Found in preflight,
2026-12-06.

```
contexts ──river-workspace-v1──▶ river ──ext-workspace-v1──▶ Noctalia bar
   ▲                                                            │ click
   └────────── activate_requested ◀── river ◀───────────────────┘
```

## Evidence (verified 2026-12-06)

- river main carries `protocol/river-workspace-v1.xml` (commit 182fd6e,
  fixed in f2be3c4). The WM creates workspace groups and workspaces, adds
  outputs to groups, and sets name, coordinates, state and capabilities;
  river re-exports them as ext-workspace-v1 and relays bar requests as
  `activate_requested`, `deactivate_requested`, `assign_requested`,
  `remove_requested`, `create_workspace_requested`. No tagged release
  carries it: installed river 0.5.2 lacks the globals.
- Noctalia 5.x (native C++) reads workspaces from ext-workspace-v1 when the
  compositor is unknown (tried first) and also under its umbriel backend
  (`src/wayland/wayland_workspaces.cpp:176`). So no Noctalia patch and no
  orrery socket are needed for the pills. waybar's ext/workspaces module
  should work the same way (inference).

## Shape (sketch, not agreed)

- One workspace group per output; one workspace per context (ADR-005's
  contexts × outputs). State `active` on the output's current context.
- `activate_requested` → the existing switch-context command.
- Requests apply in the manage sequence, like other WM state (ADR-002/003):
  a pure "desired workspaces" projection, diffed against the bound objects.

## Open

- River version: needs river from main for the session and the headless
  harness.
- Mapping: every context on every output, or only contexts with windows?
- Noctalia's per-workspace app icons need window→workspace data the ext
  backend lacks (inference, unchecked).

Relates: IMP-008, QUE-002, IMP-003, DEC-019.

## Agreed (2026-12-06, user)

The sketch above, with one change: the trailing blank context shows too
(by its position), not hidden.

## Implemented (2026-12-06, no slice)

- `src/wm/workspaces.lisp`: `desired-workspaces` (pure: sequence and
  current → one spec per context: name or 1-based position, coordinate =
  position, active = current); `reconcile-workspaces` in `manage` after
  `reconcile-layer-outputs` — one group (no capabilities), each output added
  once, workspaces created with the activate capability, then only changed
  name / coordinates / state sent; gone contexts' workspaces destroyed.
  `activation-work` turns `activate_requested` into a mailbox switch
  (`src/river/river.lisp`).
- Global `river_workspace_manager_v1` bound when offered (optional, like
  layer shell); released at teardown.
- Vendored generator repaired: requests with `array` arguments
  (`set_coordinates`) and null `allow-null` strings (`create_workspace`'s
  identifier) never worked upstream. `vendor/README.md` items 6-7.
- Coordinates matter: noctalia sorts pills by them
  (`ext_workspace_backend.cpp:268`).

Tests: `t/workspaces.lisp` (8, requests folded into what a bar shows);
`t/workspaces-headless.lisp` (an ext-workspace-v1 client on headless river
sees names, coordinates and state, and its activate switches). Unit 4010/0,
lint 0, integration 517/0 from a cold bindings cache; perturbation 11/11.

## Live check (VH, 2026-12-06, user: "click and mousewheel work on the bar")

Session river 0.6.0-dev (CHR-017 pin), orrery from `.worktrees/stable`
at 7431764. Noctalia 5.6.0 (backend=ext-workspace) shows pills 1 2 3
(two contexts in use plus the trailing blank one), 1 active. Clicking a
pill and scrolling the wheel over the bar both switch context.

Observed: the pills carry no app icons (the inference above holds as an
observation; cause unchecked).

Found on the way, not this item's defect: layer surfaces created before
orrery binds `river_layer_shell_v1` are closed by river (the protocol says
the compositor should close them while no WM binds it). River's init
starts noctalia before orrery's tools build, so the bar and wallpaper
vanished until noctalia was restarted. The fix is session ordering, in
the NixOS flake (flakes:IMP-077's supervised units).

## Left open

- Per-workspace app icons: none with the ext backend.
- Multiple outputs (IMP-004) may want one group per output.
