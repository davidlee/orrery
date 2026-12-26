# IMP-252: The feed reports the commands the user and others invoke

From RFC-012 question 11 and "What orrery's feed lacks" (intent). A command
the user invoked is a stronger signal than its effect: opening a picker,
switching context, dismissing something. The feed carries `actor` (IMP-247),
which says who, and not by which command.

## The difficulty

Every event today is a difference of two snapshots (`change-events`,
`src/model/events.lisp`). An invocation is no state: it happens, and may
change nothing. It needs a second source of events, ordered with the first.

## Sketch (proposed, not agreed)

- An event `command`: its name, its arguments, its `actor`, and whether it ran
  or was refused.
- Only the outermost command. What a command calls is implementation.

## Open

- Arguments can hold private text, and a subscriber that logs would keep it.
  Name only, or arguments by declaration of the parameter type.
- Order against the state events the command caused, and whether they share
  a number (IMP-250).
- Queries: probably not reported; a bar polls them.
- Repeats, such as a held resize key.
- Whether the retired idea of a hook stays retired: this event tells
  outside programs, and is no hook machinery (DEC-223).
