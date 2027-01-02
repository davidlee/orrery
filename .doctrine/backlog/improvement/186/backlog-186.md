# IMP-186: Show the seat's active keymap in the bar, so passthrough is never silent

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Landed:** IMP-194 done: `keymap` event and snapshot `keymap` fact (name/exit/cancel/doc), `keymap-events` (src/model/events.lisp:349), `state-keymap` (src/wm/restore.lisp:409) [read]; key-help panel shipped (contrib/noctalia/keys; IDE-029 promoted) [read]. No bar widget/badge: IDE-026 open; no active-keymap query, only static binds query (src/commands/queries.lisp:100) [read].
- **Left:** Build the noctalia bar widget/badge showing non-root keymaps, passthrough unmistakable.
- **Out of date in the text below:** "no query" still true, but the push now exists (IMP-194); IDE-029's enter/leave hook is that event.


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

Left: the permanent bar badge.

## Want

The bar shows the seat's active keymap whenever it is not `*root-keymap*`, with
passthrough made unmistakable (e.g. a coloured "PASSTHROUGH" badge). Other modes
(resize, split, selection, switcher) can show their name more quietly.

## Mechanism (to settle)

- orrery side: expose the seat's keymap. There is no control-socket query for
  it today (`orrery commands` lists none); a `mode`/`keymap` query, or a field
  on an existing one, is the least. A push on entering and leaving a keymap is
  better, and is IMP-008's state-change feed.
- noctalia side: a bar widget in the plugin IDE-026 proposes. IDE-029's
  enter/leave hook for modal key help is the same hook; build it once.

## Related

- RSK-005: a seat stuck in a key-eating mode. Passthrough is not key-eating,
  but the failure looks the same to the user.
- IDE-029: key help panel for a modal keymap (same enter/leave hook).
- IDE-026: noctalia plugin for orrery state (where the widget lives).
- IMP-008: state-change feed (push instead of polling).
