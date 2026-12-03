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
