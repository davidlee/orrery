# IMP-141: Every command that can act on the selection does, and is in the default keymap

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Asked for by the user on 2026-12-11, after SL-028: "ensure anything that could,
can and does act on a selection, and is represented in the default keymap".

## Inventory (read from the code at 5d4d77e0, not probed)

| acts on | commands |
|---|---|
| the selected item: outlined container, else focused window | `move-*`, `swap-next/previous`, `promote`, `demote`, `grow-*`, `shrink-*`, `move-to-*-context`, `carry-to-*-context`, `focus-*-sibling`; `start-span` anchors there |
| the selection's container | `cycle-rule`, `set-rule`, `rotate-*`, `mirror`, `equalise`, `adjust-left-max`, `unwrap` (outlined only) |
| the span's run | `group-span`, and nothing else |
| the focused window only | `group-*`, `split-*`, `swap-last`, `detach-window`, `attach-to-*-context`, `toggle-fullscreen`, `toggle-maximized`, `toggle-floating`, `close-window`, `focus-*` |

The last two rows are the work. Some rows may rightly stay: that is the user's
ruling, command by command. Existing items cover part of it: IMP-138 (`group-*`
with a container), IMP-076's remainder (directional container swap), IDE-008
(directional focus between containers), IDE-011 (where a new window lands),
IMP-093 (floating containers).

## Keys

Every selection verb that is a command is bound somewhere; `set-rule` is a
function with no key of its own. The gaps are of reach:

- in `selection-mode` no other verb is reachable: it is sticky, eats unbound
  keys, and binds only the span arrows, the rule letters and `space` (IMP-044
  is the general fix);
- the rule letters group a run but cannot re-rule an outlined container, which
  has only `cycle-rule`;
- the README's shape-mode list omits `u`, `unwrap`.

IMP-142 decides what a selection is, so the run's row waits on it.

## Ruling (user, 2026-12-11)

An item command acts on a run as a unit and leaves no container behind
(IMP-142, ruling 3). Untested idea: group, act, unwrap, so that each verb needs
no run logic of its own; grow and shrink are the likeliest to need care.

`detach-window`, `toggle-floating` and `close-window` are included: each acts
on every window selected. "Just 'do all the things' to the windows" (user).

## Ruling: `unwrap` with a run (user, 2026-12-11)

It unwraps every container in the run and leaves the run's windows alone. Today
(IMP-142's review, reproduced by pi) it unwraps the anchor alone and drops the
run, or does nothing for a run of windows.

## Sketch (proposed 2026-12-11, not agreed)

"Selected" is the run, or the outlined container, or the focused window.

| commands | on a selection |
|---|---|
| `move-*`, `swap-*`, `promote`, `demote`, `grow-*`, `shrink-*` | the run as a unit |
| `move-to-*-context`, `carry-to-*-context`, `attach-to-*-context` | every window selected; containers keep their arrangement when moved |
| `detach-window`, `close-window` | every window selected |
| `toggle-floating` | every window selected: float all if any is tiled, else tile all |
| `group-*` | the selected item or run, with its neighbour as a unit (takes in IMP-138) |
| `unwrap` | every container in the run |
| `focus-*`, `split-*`, `swap-last`, fullscreen, maximised | unchanged: the focused window |

Keys: a rule letter in `selection-mode`, with one container selected, sets that
container's rule. Today it does nothing. Other commands are reached from root
after `space`.

With the root outlined, `close-window` and `detach-window` would take every
window in the context: proposed to do nothing there.
