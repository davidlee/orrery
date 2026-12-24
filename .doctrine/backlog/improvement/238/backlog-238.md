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

Panopticon.1 acknowledged the Postal brief and proposed the following
provisional CLI. `panopticon tabs --json` returns an array of {id, title,
url, window_id, active}. `panopticon focus-tab ID --json` returns {selected,
focus_requested, window_id, marker}. The browser window ID is local to
Firefox. Check the final executable, schema, paired extension and host
rollout, marker format and lifetime before relying on the binding.

The config prototype subscribes before asking Firefox to select the tab.
It expects a fresh random literal title prefix (at least 16 characters)
still present after the reply. Within 1.5 s, require one matching Firefox
window in a fresh snapshot of the same Orrery run, focus it by desktop ID
and check the seat's focus in another snapshot. Null, expired and ambiguous
markers fail. A failed operation can still have changed the active tab.

## Evidence and remaining work

The config loaded in a disposable SBCL image. A fake CLI exercised duplicate
titles, two windows, Unicode, private and file exclusions, closed targets,
empty and malformed results. Unix socket fixtures covered ambiguous, stale,
missing and expired markers, wrong app, changed WM run and misdirected focus.
In headless River two foot windows used Firefox app IDs and identical titles
in different contexts. A stand-in CLI marked one via its terminal title.
The installed helper switched context and focused the marked window. The
real socket requires subscribe without an empty args array.

Still to exercise with the live WebExtension and Noctalia panel: two real
Firefox windows in different contexts, identical page titles, actual keyboard
delivery after panel dismissal, moved or closed tabs, a host reconnect with
reused numeric IDs, private windows, and prefix cleanup even on failure.
