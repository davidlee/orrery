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
