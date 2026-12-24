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

The draft in Panopticon IMP-008 proposes `panopticon tabs --json` and
`panopticon focus-tab ID --json`. Only the latter can name the current
owner after a move. Panopticon owns tab identity and eligibility.

## Experiment: use the existing Foxmacs tag

The Firefox Developer Edition package installs foxmacs@blad.is globally
(~/flakes/features/web.nix). Its background.js calls windows.update with
titlePreface equal to `[ff:WINDOW_ID] `, including the space. This runs even
when the Emacs side of Foxmacs is off. A read-only check found four Firefox
windows on the user's desktop, all four with distinct tags.

A disposable Firefox profile under headless River showed why clearing to
the empty string was wrong here. It removed the pre-existing Foxmacs tag.
A guarded timer could protect a newer lease, but the old extension's tag
was still gone after clearing. The revised trial leaves the title alone.

On selection require selected=true, marker=null, a positive integer window_id
and the proposed foxmacs_tagged=true. The extension can verify the prefix on
its current owner using browser.windows.get(windowId).title. That boolean has
been requested from Panopticon and remains provisional. Without it an untagged
window from another profile could collide with the only tagged window.
Firefox IDs are per browser. On the WM side require exactly one Firefox app
with the anchored prefix, the same WM run and target across selection, then
focus by Orrery ID and check seat focus. No page-title or URL comparison.
This is a local convention relying on Foxmacs, not authenticated identity.

## Evidence and remaining work

The config loaded in a disposable SBCL image. Eleven targeting fixtures
covered successful selection, ambiguous, missing and changed owners, closed
windows, WM restart, wrong focus, malformed IDs, failed selection, a
non-null marker and a prefix embedded in page text.

In a disposable Firefox Developer Edition profile with web-ext on headless
River, a test extension listed three same-title tabs in two contexts. The
probe chose the background tab and the extension activated it. Both browser
IDs matched the compositor tags. River switched to the correct context,
neither prefix changed, and a wtype key reached the selected page, witnessed
by its key handler changing its title. A local test shim passed the provisional
CLI messages through to the probe extension. Panopticon itself was absent.

Pending: published CLI and real native host plus extension, marker-free
confirmation field, Noctalia panel dismissal and keyboard delivery, moved
and closed targets, multiple profiles and reconnects, private and sensitive
exclusions. Leave the trial started until those are checked.
