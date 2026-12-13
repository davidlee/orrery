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
