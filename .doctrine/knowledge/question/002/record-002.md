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

## Settling (with the user, 2026-12-06)

1. **Form: orrery-native, umbriel as the default.** (user: "A, with B as a
   sort of 'directional sensible default'") orrery serves its own protocol
   and an `orrery` CLI, in orrery's vocabulary (contexts, cells, stable
   ids); panopticon gets an `orrery/` backend (its umbriel one is ~400
   lines). Where orrery has no reason to differ, it follows umbriel's
   conventions (see "umbriel's IPC" above): it borrows them, but does not
   promise compatibility.
2. **Wire: JSON, one object per line, umbriel's shape.** (user: "yes")
   Three connection kinds: query (`{"cmd":…}` → `{"ok":…}` | `{"err":…}`,
   closes), action, subscribe (snapshot, then one per change). The `orrery`
   CLI hides the wire from shell users. Cost: a JSON library dependency
   (jzon in nixpkgs' sbclPackages is assumed, unchecked).
   - **Emacs is a socket client**, like the CLI and panopticon: an
     `orrery.el` in the pattern of `umbriel.el/umbriel-ipc.el` (JSON lines
     over `make-network-process`, reconnect, subscribe; 473 lines).
   - **SLY stays for development** (QUE-001): `sly-eval` / `eval-in-emacs`
     reach orrery with no protocol, but they are `eval`, not a stable
     interface; they depend on SLY's connection state; and they serve no
     non-Lisp client.
3. **On by default, owner-only.** (user: "a)") Path `$ORRERY_SOCKET`, else
   `$XDG_RUNTIME_DIR/orrery-$WAYLAND_DISPLAY.sock`; the socket is created
   0600 inside the per-user 0700 runtime dir. River's init exports
   `ORRERY_SOCKET` to the systemd user environment so Emacs and the CLI find
   it. IMP-056's rules stand: the handler posts to the mailbox and never
   touches WM state, reads included (ADR-002); a subscriber that stops
   reading is dropped, never waited for (REQ-026).
4. **Commands and queries only.** (user: "agree") The socket exposes the
   command table and queries: no eval, no spawn of an arbitrary command
   (`spawn` in `src/session/session.lisp` stays a session function for SLY).
   Arguments are typed data, validated (a context index is an integer, a
   window id an id), never run as code or passed to a shell. Launching
   arbitrary programs stays with launchers (vicinae, noctalia); if orrery
   ever launches on a client's behalf, that is its own decision. The socket
   is not a privilege boundary (a client already runs as the user); this
   rule stops a confused deputy, e.g. untrusted text piped from a picker.


## SL-015 write path

The scripting question is now answered for writes as well as reads:
`set-window-attributes` carries a JSON object as one positional string argument
(DEC-170), merges it into the window's record (DEC-169), and `windows` exposes
the record (DEC-171). The state feed that would publish the change remains
IMP-008's.
