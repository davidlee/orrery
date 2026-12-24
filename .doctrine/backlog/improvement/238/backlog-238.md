# IMP-238: Pick a live Firefox tab across windows and contexts via Panopticon

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## A live Firefox tab as a desktop destination

From a terminal, open the Noctalia rows panel, search by title or host, and
press Enter to select an existing tab and land on its Firefox window, even
when another Orrery context holds it. Keep the source membership and the
tab's browsing state. Two tabs can have identical titles and URLs. Only a
live, session-scoped tab handle identifies the selection. Never reopen a URL
when its tab has gone.

## Config sketch and handoff

Super+Ctrl+Return invokes `pick-firefox-tab` in ~/.config/orrery/desktop.lisp.
Its source and action are ~/.config/orrery/bin/firefox-tabs. The panel
passes only the opaque row ID to the action as one argv element. No page
strings in shell commands. No tab cache. Respect Panopticon's private-window
and sensitive URL filters and host redaction. Panopticon owns that boundary.

Brief sent via Postal to panopticon.1 (4eefe880-e3d7-4c4d-964b-a1e599c6f22c).
The existing capture path reports the active tab. It needs live enumeration
and an activation request for background tabs. Proposed CLI for the trial:
`panopticon tabs --json` returns an array of {id, title, url, window_id,
active}, and `panopticon focus-tab ID` selects the exact tab and requests
window focus. Check the published contract before deployment.

## What still needs proving

The config loaded in a disposable SBCL image. A fake CLI exercised duplicate
titles, two windows, Unicode, private and file exclusions, closed targets,
empty and malformed results. No live extension deployment or panel test yet.

Verify duplicate titles in two Firefox windows across two contexts. Confirm
the selected tab is active and the correct toplevel actually receives keys
once the panel closes. A WebExtension window ID is not an Orrery ID. If
Firefox cannot focus across contexts, coordinate an exact window handshake
with the native host before claiming success. Never guess by page title.
Try a moved tab, a closed tab, a host reconnect with reused numeric IDs and
an absent browser. Fail promptly without selecting a different tab.
