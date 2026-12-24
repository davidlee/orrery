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
its current owner using browser.windows.get(windowId).title. That boolean was
confirmed with the working Panopticon checkout. Without it an untagged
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

## Real bridge and Noctalia trial, 2026-12-24

The Panopticon checkout supplied both .venv/bin/panopticon and
.venv/bin/panopticon-firefox-host plus firefox-extension/ through web-ext.
The disposable session used an isolated HOME, D-Bus, Wayland, profile,
state, host manifest and 0700 runtime directory. The host and CLI shared
that directory. PANOPTICON_TABS=1 enabled the host. Foxmacs stayed in place.
No live profile, service activation, manifest or compositor reload involved.

**Passed.** Headless River with Orrery loaded the personal picker's forms
and binding, plus the checkout's Noctalia plugin. The real Panopticon CLI
listed three identical local page titles across two tagged windows in
different contexts. The target was inactive. Super+Ctrl+Return opened the
panel, typing a unique URL path filtered the rows and Return visited the
target across contexts. The refreshed list showed the right tab active.
The two window titles retained their original prefixes. A wtype key reached
the selected test page after dismissal and its handler changed the title.
The extension, native host, CLI, panel and compositor all ran for this test.

A second run added a fixture script to a temporary copy of the extension to
move and close tabs without modifying its product scripts. After enumeration
the target was moved to the other Firefox window via browser.tabs.move.
The original selection token still reached the new owner, switched context
and delivered a key there. After tabs.remove, submitting that stale key
returned exit 1, left the explicitly focused other window in place and left
two rows. These last two actions used the helper directly.

## Rollout boundary

The working trial uses the development CLI on PATH, the matching extension
and a native host with the opt-in flag. The installed system profile still
needs those pieces together for daily use. Configuration ownership returned
to orrery.94 after the isolated trial. Additional checks for Panopticon
IMP-008 include profile and reconnect isolation, privacy exclusions and
redaction. An absent or ambiguous tag must never select by ordinary title.
