# IDE-030: Screen-sharing picker: share a window, a context or a subtree, with a good chooser

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Idea

When an app asks to share the screen (a browser call, OBS), let the user pick
what to share in orrery's terms, with previews:

- **a window**: one toplevel, wherever it is shown;
- **a context**: what one context shows (ADR-005, contexts × outputs);
- **a subtree**: the area of one container in the layout tree.

First test what works today, then decide how much to build.

## What is on this machine (2026-12-13, observed)

- Apps reach screen sharing through xdg-desktop-portal's ScreenCast
  interface. The installed `wlr.portal` (xdg-desktop-portal-wlr) lists
  `river` in `UseIn`, so it is the likely backend under orrery. Its binary
  is not on `PATH`; it may be in a libexec directory. Not checked.
- The only `portals.conf` is `umbriel-portals.conf`. Without an
  orrery/river one, the portal choice under orrery is unclear. Check
  `XDG_CURRENT_DESKTOP` in an orrery session.
- umbriel (`~/.local/src/umbriel`) ships its own ScreenCast portal. It is
  prior art for a chooser, and for what a compositor-specific portal costs.
- river supports per-window capture (`ext-image-copy-capture-v1` with
  `ext-foreign-toplevel-image-capture-source-v1`), and that capture is not
  disabled by `hide` (CHR-035). So sharing a window is possible at the
  protocol level, even while orrery hides it.

## Findings (2026-12-27)

Found while fixing Flameshot ("Unable to capture screen") under orrery on
Sleipnir. These update the 2026-12-13 observations above. No screen share was
tested end to end.

**Portal routing (observed).**

- `XDG_CURRENT_DESKTOP=river` in an orrery session.
- There is no river-specific portal config, so the general
  `/etc/xdg/xdg-desktop-portal/portals.conf` applies. It sends ScreenCast and
  Screenshot to `wlr`. Source: `~/flakes/features/desktop/core/xdg.nix`.
- The backend is xdg-desktop-portal-wlr (xdpw) 0.9.0, run from its libexec
  directory as the user service `xdg-desktop-portal-wlr.service`.

**Question 1, baseline (partly answered).** The portal reports
`AvailableSourceTypes` = 3, which is monitor + window. The configured chooser
is `fuzzel --dmenu`, with `max_fps = 20` as a workaround for Zoom. Still to
test: a browser and OBS.

**Question 2, chooser hook (answered from the 0.9.0 source and man page).**
Yes, `chooser_cmd` can be any program, so an orrery picker fits. Two modes:

| `chooser_type` | stdin | valid stdout |
|---|---|---|
| `simple` | nothing | `Monitor: <output name>` or `Window: <identifier>` |
| `dmenu` | one source per line | one of those lines, unchanged |

- The window identifier is the `ext-foreign-toplevel-list-v1` one.
- `dmenu` suits orrery best (corrected the same day; `simple` was the first
  answer). Only its stdin says which source types the app asked for, and it
  names the monitors, which no orrery query was found to do. The identifier in
  each window line joins it to `orrery --json windows`.
- xdpw waits for the chooser with a blocking `waitpid`
  (`src/screencast/chooser.c`), so a chooser that hangs stalls xdpw.
- In `dmenu` mode a window line is `Window: <title> (<identifier>)`.
- Empty stdout means the user declined. Exit code 127 is reserved for
  "command not found".
- The service's `PATH` lacks `/run/current-system/sw/bin`. Use absolute paths
  in `chooser_cmd` and in any script it runs.

**Question 3, window sharing (answered from source).** xdpw 0.9.0 offers
windows as well as outputs. It accepts no region, context or subtree, so
question 4 is still open.

**Failure modes to rule out before blaming orrery or the chooser.**

1. *Saved denial.* The portal's permission store held `screenshot: "" = no`.
   The empty app ID covers every app the portal cannot identify, and requests
   were refused without a prompt and without reaching xdpw. Removing the entry
   brought the prompt back. This concerns Screenshot, not ScreenCast. Check:
   `gdbus call --session --dest org.freedesktop.impl.portal.PermissionStore --object-path /org/freedesktop/impl/portal/PermissionStore --method org.freedesktop.impl.portal.PermissionStore.Lookup screenshot screenshot`
2. *Stale unit override.* A debug drop-in in
   `~/.config/systemd/user/xdg-desktop-portal-wlr.service.d/` pointed at a
   store path that no longer existed, so xdpw could not start. Check with
   `systemctl --user status xdg-desktop-portal-wlr`. When testing a
   `chooser_cmd` this way, remove the drop-in afterwards.

`grim` captures without the portal. If it works and a portal app does not, the
fault is in the portal layer, not in river.

## Prototype: `share-chooser` (2026-12-27)

`~/.config/orrery/bin/share-chooser` is a `chooser_cmd` for `dmenu` mode, agreed
with the user as a config prototype. It opens `orrery/picker:pick-preview` on
xdpw's lines (monitors first, then windows, latest used context first), each
window with its app id, contexts and a live capture. It prints the chosen line
unchanged, or nothing on a cancel. If the panel can't open, `fuzzel` asks.

**Verified by hand**, with made-up stdin over the real windows and the real
panel: Enter on a window and on a monitor, Escape, a close over IPC, a panel left
open for 9 s, a list with monitors only, a window orrery doesn't know, a
bare `PATH`, and the preview of a window in another context. The two fallbacks
were tried with the panel and fuzzel stubbed.

**Real share (2026-12-27).** With a temporary unit override pointing xdpw at the
script, a share from Firefox (Google Meet) worked: the user confirmed it, and
xdpw's log shows the chooser called with option types 3 (monitor + window) and
the stream reaching "streaming" 4 s later. The log doesn't say which source was
picked. No use from OBS or cancel through xdpw appears in that log, and whether
a shared window keeps updating while hidden is not known.

**Made permanent** in `~/flakes/features/desktop/core/xdg.nix`: `chooser_cmd` is a
wrapper that runs the script, or `fuzzel` on a host without it. Linted and
evaluated; it takes effect at the user's next system switch.

**Gaps it marks.**

- The picker doesn't report a cancel: IMP-254. The workaround ends the script
  about 4 s after Escape.
- Monitor rows have no preview.
- Context and subtree sharing (question 4), feedback (question 5) and keeping
  windows out of shares are untouched.

## Questions

1. **Baseline.** What does sharing do today under orrery: which portal
   answers, which sources it offers (output, window), and what chooser it
   shows? Test with a browser and with OBS.
2. **Chooser hook.** xdg-desktop-portal-wlr takes a `chooser_cmd` that
   prints the chosen source. Inferred from memory, not checked against this
   version's source or man page. Could that command be an orrery picker:
   `orrery --json windows` → noctalia → print the selection?
3. **Window sharing.** Does the installed xdpw version offer window
   (toplevel) sources through the ext capture protocols, or outputs only?
4. **Context and subtree.** No standard source exists for these. Options:
   - share an output region and keep it in step with the container's box,
     which breaks when the layout changes;
   - share an output while the context is shown, which shows something else
     after a context switch;
   - compose a virtual source (a headless output that orrery fills). This is
     the most work.
   Which compromise gives the best experience?
5. **Feedback.** Show what is being shared: a border or a mark on the shared
   window or container. IDE-001 chrome or river `set_borders` could do it.
   river-window-management-v1 reports `capture_sessions` per window and per
   output (CHR-035), so orrery can see when a capture is active.

## Keeping windows out of shares (window rules)

The other half of a good sharing experience: a window rule (IMP-033) that
keeps a window out of every screenshot and share, such as 1Password or Signal.

**Prior art: umbriel.** A rule sets `block_capture = true` (the user's
`~/.config/umbriel/app_support.toml`, on every 1Password window and Signal).
umbriel is the compositor, so it marks the window's scene node as excluded
from capture and revokes any capture of the window already running
(`src/view/view_foreign.cpp:225-267`, `refreshCaptureProtection`). It fails
closed: if allocation fails, capture fails and the window stays visible
locally.

**orrery's position.** orrery is a river client, not the compositor.
river-window-management-v1 has no request to exclude a window from capture.
It only reports `capture_sessions` counts, per window and per output
(`protocol/river-window-management-v1.xml:1130`, `:1535`; checked). Options:

1. **WM-side reaction.** When an output's capture count goes above zero,
   hide or cover blocked windows on it. A decoration or shell surface over
   the window can cover it. This fails open: frames captured before orrery
   reacts can show the window. It also changes what the user sees locally,
   which umbriel avoids.
2. **Chooser-side filter.** The orrery chooser does not offer blocked
   windows as sources. That covers window shares only; an output share
   still shows the window.
3. **Upstream river.** Propose a `river_window_v1` request that marks the
   window as excluded from capture, which river would apply to its scene
   nodes as umbriel does. This is the only fail-closed option, and the
   right one if the others prove leaky.

Test option 1's leak window before relying on it. Option 3 is probably the
real answer.

## Shape (tentative)

- Step 1 is a test plus config: a `chooser_cmd` script in the user's config
  that uses orrery's listing and noctalia's picker, with previews when
  CHR-035 delivers them.
- A first-class orrery portal backend only if the chooser hook can't express
  context or subtree sharing well enough.

## Related

- CHR-035: window capture, river's support and the identifier join.
- IMP-139: picker ergonomics. This is one more picker with the same needs.
- IDE-029: noctalia plugin panel, a richer chooser surface.
- IDE-001: WM-drawn chrome, a "being shared" mark.
- IMP-073: window geometry in the windows listing, needed for region sharing.
- IMP-254: a cancel command for the picker.
- IMP-033: window rules; `block_capture` would be a rule property.
