# Orrery system context

Orrery comprises the WM process (SPEC-001), the installed session that runs it (SPEC-011), an independently loadable shared project library (SPEC-008) and plugins for the noctalia shell (SPEC-009). The WM controls windows and contexts through River and reads the registry to resolve project associations. A program can load the library without the WM or share the registry when it runs in the same Lisp image. External programs can read published project snapshots without loading Lisp. Orrery's initial project promotion and integration rationale is in PRD-003 and DEC-480.

```mermaid
flowchart LR
    login[Login screen] --> session[Installed session]
    session -->|starts and restarts| wm
    river[River compositor] --- wm[WM process]
    apps[Applications and their agents] -->|control socket| wm
    wm -->|opens panels| plugins[Noctalia plugins]
    plugins -->|orrery CLI, keymap event| wm
    lisp[Other Lisp consumers] --> projects[Shared project registry]
    wm --> projects
    projects --> exports[Versioned snapshots]
    tools[External tools] --> exports
```

The drawing shows the direction of integration. SPEC-001 governs the WM process, its runtime, protocols and components. SPEC-011 governs the installed session: the supervisor that runs river and restarts the WM process, the saved image and the installed files. SPEC-008 governs project identity and registry publication. SPEC-009 governs the picker and key help, which run in noctalia's process and are optional. The host integration determines when to load declarations and who publishes the cache. Applications own their own contexts, sessions, agent permissions and planning state.

## Applications and their windows

An application's side reaches the WM only through the control socket
(SPEC-001 § Control interface). The relation between an application's things
and its windows belongs to the application (PRD-003 § 3, REQ-075; DEC-496).

| the application's side | the WM |
|---|---|
| knows its things and which window shows each | knows windows; learns no application |
| finds its own window by a handshake | resolves an `@id`, an attribute or a process to one window |
| writes the link and its facts under its own prefix (DEC-490) | holds what was written; checks no link on read |
| writes again on each report; clears by its own sweep | serves each window's `pid` so that a sweep can test descent |

There are three handshakes, one for each way an application relates to its
windows:

| handshake | fits | the WM's means |
|---|---|---|
| by process | one process per window (a terminal and the session attached in it) | the `process=PID` designator |
| by a token at launch | a window the WM's own command opens (an editor frame) | a window claim with an activation token (SPEC-003 § Window claims); needs `river-activation-v1`, which is in the river fork only |
| by a marker | one process that owns every window (a browser) | the `windows` query's `pid` and `title`, then a write by `@id` (DEC-497) |

A reporter that cannot see the host's processes, such as one in a jail, sends
its value to a host process that holds the thing's name. That process finds
the windows. No pid crosses the boundary.

An application's attribute is right as of its asserter's last report, not as
of the read. A window that shows several things holds what the last reporter
wrote.
