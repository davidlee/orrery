# IMP-186: Show the seat's active keymap in the bar, so passthrough is never silent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2027-01-02)

- **Done:** passthrough is harder to enter (Super+Shift+Escape) and says when it starts
  and ends, in noctalia's OSD. Promoted 2027-01-02; the session log has both lines.
- **Left:** the permanent bar badge. See Want and Mechanism. No sketch is agreed yet.

## Problem

Super+Escape toggles `*passthrough-keymap*` (DEC-057): a sticky keymap that
neither eats keys nor has cancel keys, so every key goes to the focused window.
Nothing shows that it is on. Entered by accident, it looks like orrery has
died: no binding fires, nothing is logged, and the WM thread is healthy.

Observed 2026-12-19: the session "stopped working" an hour after a restart. The
control socket answered and the log was clean; a read over the REPL showed the
only seat in `*PASSTHROUGH-KEYMAP*`. Super+Escape recovered it.

Recurrence of the 2026-12-19 one, 2026-12-29 (user's report): Super+Escape was
pressed by accident at 14:14:01, and all keybinds seemed dead until 14:15:41.

## Passthrough part (sketch agreed 2026-12-29)

The first part to land. The permanent bar badge stays open here.

1. **Harder to press.** Super+Shift+Escape enters and leaves passthrough, in place
   of Super+Escape, in the root keymap and in `*passthrough-keymap*` (DEC-057,
   the built-in passthrough decision, amended the same day).
2. **Says it is on.** The noctalia key-help plugin (`contrib/noctalia/keys`) shows a
   critical notice for 5 seconds when passthrough starts, and closes it if
   passthrough ends sooner. The decision is pure: `announced` and `notice` in
   `lib/help.luau`. The notice names the leaving keys from the live keymap.

Findings:

- noctalia's `noctalia.notify` (v5.8.0) takes neither a duration nor a way to
  close a notice, so the plugin runs `notify-send`, and `busctl` to close it.
- Do Not Disturb hides the notice, critical or not. The user accepted
  `notify-send` "at least if DND is not enabled" (2026-12-29). A noctalia
  notification filter with `bypass_dnd = true` lets it through. The badge would
  not have this gap.

Promoted 2026-12-29. The user confirmed the promotion, the restart and the live
try of the key and notice. The config prototype (the command `enter-passthrough` in
`~/.config/orrery/commands.lisp`, and in `bindings.lisp` two unbinds of
Super+Escape and the Super+Shift+Escape binds) was removed the same day.

### 2027-01-02: orrery says it, not the plugin

At the user's request the notice goes through orrery's own way of telling the user,
as the name of a context switched to does: noctalia's OSD, or orrery's own message when
noctalia does not show it. `passthrough-subscriber` in `src/session/reports.lisp` shows
each passthrough keymap that comes up, a user's own included. The plugin's notice, and
its need for `notify-send` and `busctl`, are gone.

This replaces point 2 of the sketch and both findings: Do Not Disturb does not hide the
OSD. The OSD's card fits about 20 characters, so it says "passthrough on" alone, and
"passthrough off" when it ends, whether at root or for another mode; the line on
stderr and orrery's own message name the keys that leave it. It stays as long as
noctalia's `hide_delay_ms` says, 1.4 s by default.

A noctalia notification, with an `:urgent` report for Do Not Disturb, was landed first
the same day. The user had meant the OSD, so both were taken out.

Left then: the permanent bar badge, which is the next section.

### 2027-01-02: the badge

Sketch agreed after an informal review by another agent. It narrows § Want: the badge shows
passthrough alone, and other modes get none, as their help panel names them. The layout
icon that came up on the way is IDE-026's.

- **orrery:** the `keymap` event and the snapshot's `keymap` have `passthrough`, a boolean
  from `keymap-passthrough-p`. The OSD's report reads the same fact.
- **Plugin:** `follow.luau` shares it over `noctalia.state`, and the widget
  `orrery/keys:passthrough` shows it, whatever has the focus and whatever `quiet_modes` says.

Seen in a sandboxed headless session with noctalia 5.8.0: the badge is up on an empty
workspace, after noctalia restarts during passthrough, and for a keymap of the user's own;
it shows its glyph alone on a side bar; it is gone at root, in resize-mode and when orrery
stops. Not seen: the user's own bar.

To go live: promote, `noctalia msg config-reload` (ISS-066), restart orrery, and add the
widget to a bar section.

Promoted the same day. The user added the widget to their bar and saw it while passthrough
was on.

## Want

The bar shows the seat's active keymap whenever it is not `*root-keymap*`, with
passthrough made unmistakable (e.g. a coloured "PASSTHROUGH" badge). Other modes
(resize, split, selection, switcher) can show their name more quietly.

## Mechanism

orrery's side is done: IMP-194's `keymap` event, and the same facts in the snapshot a
subscriber gets first (`docs/control-socket.md`, "The events"). The rest is in the
noctalia plugin `contrib/noctalia/keys`, found by reading, not tried:

- Its service `follow.luau` already reads that event, and hears `stopping` when orrery
  goes. A second subscription is not needed: the service can publish the keymap with
  `noctalia.state.set`, and a bar widget follow it with `noctalia.state.watch`.
- A widget is a `[[widget]]` entry in `plugin.toml` with a script that calls
  `barWidget.setText`, `setGlyph`, `setColor` (a colour role), `setTooltip` and
  `setVisible`. `noctalia/satan/inbox.luau` in the user's `~/dev/satan` is a small
  example that hides itself.
- What the widget shows for a keymap fact is a pure function: `lib/help.luau`, tested by
  `just luau-test`.
- noctalia reloads `.luau` files but not a changed `plugin.toml`, so a new widget needs
  `noctalia msg config-reload` after the promotion (ISS-066).
- The user must add the widget to a bar section in noctalia's settings once.

To settle with the user:

- Which modes show. `*switcher-keymap*` and `*reach-keymap*` last as long as a held key,
  so a badge would flicker; the plugin's `quiet_modes` names them, and passthrough too,
  which the badge must show.
- How passthrough looks beside the others (text, colour role, glyph), and which bar
  section the badge sits in.
- Whether passthrough is known by its name or by its shape (sticky, no cancel keys, eats
  nothing), as orrery's OSD does through `keymap-passthrough-p`. The event has `exit` and
  `cancel` but not whether keys are eaten.

## Related

- RSK-005: a seat stuck in a key-eating mode. Passthrough is not key-eating,
  but the failure looks the same to the user.
- IDE-029: key help panel for a modal keymap (same enter/leave hook).
- IDE-026: noctalia plugin for orrery state; its text predates the event stream and
  takes noctalia for QML.
- IMP-194: the `keymap` event.
