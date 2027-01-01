# IDE-020: Activity-driven window order: engagement, agent state and urgency as per-window signals that order or mark windows

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Idea

Two parts. The first stands alone and feeds the second.

1. **Engagement heuristic.** Decide whether a focus visit was real use or
   en passant (focus passing through on the way somewhere else). Candidate
   signal: did the window receive any key presses that were not WM
   bindings while it held focus? Other candidates: dwell time, pointer
   button presses inside the window.
2. **MRU adjacency rule.** A layout rule (or a reorder step) that moves
   windows used together closer to each other, e.g. adjacent columns in a
   scroller layout. "Used together" = consecutive *engaged* entries in
   the focus history.

```
focus history (newest first), E = engaged, p = passed through
  A(E)  x(p)  y(p)  B(E)  A(E)  B(E)
  => A and B are co-used; x and y are noise
scroller before:  A x y B      after:  A B x y
```

## Neighbours

- DEC-095: focus history is one MRU list of occurrences per seat; every
  narrower history is a filter over it. An engaged-only history fits as
  one more filter, which also suits IMP-049.
- IMP-049: MRU traversal commands. En-passant visits arguably should not
  reorder Super+Tab either (cf. DEC-058's switcher preview).
- No scroller rule exists yet; the adjacency part needs one, or applies
  as a reorder of an existing container's children.

## Open questions

- Key events reach the WM only for bindings. River's WM protocol (v7)
  gives two hooks that cover this without seeing key contents
  (checked in ~/.local/src/river @ 3f00564):
  - `river_seat_v1.notify_next_keyboard_input` → `keyboard_input`: fires
    once on the next non-modifier key, whether the client or a binding
    takes it. A key with no binding `pressed` event alongside it went to
    the client, so it is an engaged key press.
  - `river_seat_v1.window_interaction`: button press or touch on a
    window. orrery already handles it (src/river/river.lisp:159).
  So engagement = a keyboard_input with no binding, or a
  window_interaction, while the window holds focus. Dwell time is a
  fallback.
- Reorder automatically (may surprise the user: windows move without a
  command) or on a command ("gather co-used windows")?
- May split into two items if the heuristic gets other consumers first.

## Second signal: agent harness state (zmux)

`~/dev/zmux` wraps terminal sessions in zmx. Its harness hooks (pi,
Claude Code, Codex) write a `state` label on the zmx session:

- `blocked` — the agent is waiting for a human (turn ended, permission
  dialog open)
- `working` — a prompt was submitted or a tool finished
- `done` / `failed` — a synchronous task returned
- absent — unknown, never shown as idle

zmux's own reader order is `blocked`, `working`, `done`/`failed`,
unknown. The same order could arrange windows: terminals whose agent
waits for input come first, or get pulled next to the focused window, or
get a visual mark. That is tres useful when several agents run at once.

Path into orrery: IMP-084 (windows carry extension attributes set over
the control socket) is the carrier. A zmx-state hook, or a small relay,
would also set e.g. `agent-state=blocked` on the terminal's orrery
window. A layout step then orders or marks by that attribute.

Open questions for this part:

- Mapping zmx session → orrery window. The hooks know the session, not
  the window id. Options: the hook asks orrery for the focused window
  at launch time; match on terminal title (the Claude hooks already set
  it to match the state); or the terminal's PID.
- Reorder versus mark: moving a window the user is not looking at is
  less surprising than moving one they are, so a mark (ring colour,
  tab colour; IMP-033) may be the safer first step.

## Common shape

Both signals reduce to a per-window score from outside the tree
(engagement from focus history; urgency from an attribute), and one pure
step that orders a container's children by that score. One mechanism,
several signals.

## Third signal: urgency (app attention requests)

Wayland apps ask for attention through xdg-activation-v1 (a chat client
on a new message, a build finishing). An urgent window could sort or be
marked like a `blocked` agent terminal.

Evidence (river @ 3f00564, 2026-12-04): river binds xdg-activation-v1,
but for windows it drops the request:
`river/Server.zig:520` — `.window => {}, // TODO support xdg-activation
with a rwm extension protocol`. The WM protocol has no urgency or
activation event. orrery listens to nothing here.

So this signal is **blocked on river**, as IMP-078 (urgent focus: jump
to a window that asks for attention) already records. When river adds
the extension protocol, IMP-078 and this card share one input: an
`urgent` flag on the window, cleared when it is focused.

## Signals at a glance

| signal | source | orrery today |
|---|---|---|
| engagement | focus history + keyboard_input / window_interaction | window_interaction only |
| agent state | zmux hooks → control socket attribute (IMP-084) | IMP-084 started |
| urgency | xdg-activation-v1 via a future river extension | blocked on river (IMP-078) |

## Prototype: `restore-blocked` (2026-12-21)

In the user's config (`~/.config/orrery/commands.lisp`), on `Super+Alt+b`. It
opens every minimised window whose agent is blocked and leaves the focus alone:
the counterpart of `minimise-tier` (`Super+Alt+n`). Minimised windows keep their
places, so attention decides what is folded, not the order.

It needs neither the attribute carrier nor a session-to-window mapping: zmux
already ends the terminal's title with its state mark, and `🔔` is `blocked`.

Gaps it marks:

- it reaches `orrery.commands::restorable-occurrences`, which is internal;
- windows of other contexts and of hidden pads stay shaded;
- a harness that sets its own title (pi: `π - orrery`) is missed. Only
  `zmx list` has its state, and that needs the mapping (zmux's IDE-006);
- a timer needs an edge, "became blocked": repeating the command as it is
  would reopen a blocked window each time the user shaded it.

## Linger: record how long a window had the keyboard (user, 2026-12-24)

Raised during SL-054's design. Measure and store how long each focus visit lasted,
as a filter over the MRU list and a heuristic for transient against intentional
focus. This raises dwell time from the fallback it is above to a signal worth
having by itself: it needs no key events, so it can come first.

- **First consumer besides layout order:** Super+Tab and `focus-last` pass over
  visits shorter than a threshold.
- **A case that wants it:** DEC-472 records the window the keyboard falls back to,
  so a window the user never typed in can appear in the switcher once. A linger
  filter would drop it.
- **Where to measure** (inference, not designed): `settle-keyboards` and
  `send-focus` in `src/wm/seat.lisp` know when a seat's keyboard changes window.
- **Limits:** reading without typing lingers too, and an idle or locked session
  must not count as use.
- **Open:** filter at read time, which keeps DEC-095's one full list, or keep short
  visits out of the history. Filtering at read time fits DEC-095.

## Prototype: a mark that a visit clears (2027-01-01)

In the user's config (`classify.lisp`, `init.lisp`). The red of a blocked agent's
window now comes from a second classifier, `attention`, which answers `wanted`
from the moment the agent blocks until the window has the focus. Another turn that
ends blocked marks it again. `state` still says `blocked` throughout, so pickers
and `restore-blocked` find agents that were seen and not answered.

Checked on a headless river with the deployed build: block, focus, leave, work,
block again.

Gaps it marks:

- the classifier keeps state of its own (the windows visited since they blocked),
  since orrery offers no "when did this window last have the focus";
- that state is lost at a restart, so every blocked window is marked again;
- it reaches `orrery.commands::focused-window` and `orrery.wm::pending-candidate`,
  the second so that a switch's preview does not count as a visit;
- any focus counts, however brief: the linger filter above would refine it.
