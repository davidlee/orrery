# QUE-002: Shell scripting: REPL socket, or an argen-style IPC protocol and CLI?

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Direction (author, 2026-12-03)

The answer should be informed by umbriel's IPC: panopticon
(`~/dev/panopticon`) is built against it today. Leading option: orrery
serves umbriel's protocol, so panopticon connects with little or no change.
A REPL socket (QUE-001) may still exist, but for development only, not as
the external interface.

## umbriel's IPC (surveyed 2026-12-03)

- Unix stream socket: `$UMBRIEL_SOCKET`, else
  `$XDG_RUNTIME_DIR/umbriel-$WAYLAND_DISPLAY.sock`. One JSON object per
  line. No correlation ids, no version handshake.
  (`umbriel.el/umbriel-ipc.el:64-71`, `umbriel.el/docs/umbriel.md:20-29`)
- Three connection kinds:
  - query `{"cmd":"windows"|"workspaces"}` → `{"ok":[…]}` | `{"err":"…"}`, closes
  - action `{"cmd":"action","action":NAME,…fields}` → `{"ok":…}`, closes
  - subscribe `{"cmd":"subscribe","events":["windows","workspaces"]}` →
    no ack; one full snapshot per family, then one per change, as
    `{"event":NAME,"data":[…]}`. Clients replace, never merge.
- Actions used by umbriel.el (`umbriel-buffer.el:694-709`): window-focus,
  window-kill, window-toggle-floating, window-center,
  window-cycle-primary-extent(-back), column-move-left/right,
  window-move-to-workspace-silent, workspace-switch, workspace-set-layout,
  scratchpad-toggle, window-move-to-scratchpad.

## What panopticon depends on

Only the subscribe stream (`panopticon/compositor/umbriel/protocol.py:25`).
Fields read (`projection.py:132-158`):

- window: `id app_id pid title workspace active focused`
- workspace: `id name named index output focused`
- the output is also parsed from the workspace id prefix (`output:…`).

## Open

orrery has contexts, not workspaces. Mapping `workspace`, `index`, `name`,
`output` and the `output:` id prefix onto cells/contexts must be decided.
Settles OQ-6 and OQ-8 (PRD-001) with this question; unblocks IMP-008.


## Premise change (preflight, 2026-12-06)

The bar no longer needs this interface. Verified:

- Noctalia 5.x's umbriel backend takes its workspace list from
  ext-workspace-v1, not the umbriel socket
  (`noctalia/src/wayland/wayland_workspaces.cpp:176`). The socket supplies
  only windows, overview, keyboard layout and focused output.
- river main's river-workspace-v1 lets the WM publish workspaces that river
  re-exports as ext-workspace-v1. IMP-062 takes the bar that way.
- Noctalia sends actions as `{"cmd":"msg","arg":"window-focus:ID"}`, not the
  `{"cmd":"action","action":…}` surveyed above; "umbriel's protocol" is not
  one fixed target.

Consequence: serving umbriel's protocol now pays off only for panopticon's
metrics (IMP-008). Pickers (IMP-056: `orrery … | noctalia dmenu | orrery …`)
want line-per-item queries and a command entry point, which a small
orrery-native socket and CLI may serve better. Weigh the leading option
again on that basis.
