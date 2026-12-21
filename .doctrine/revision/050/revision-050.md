# REV REV-050 — reconcile SL-045

## Rationale

SL-045 lets a floating container change context whole, and makes the sends to a
pad or the pins act on the selection. SPEC-003, two of its requirements and four
decisions still describe sends of one window. This revision brings them level
with DEC-393 to DEC-399 and the shipped code. It rules nothing new.

## Reconcile narrative

- [RV-276 F-4] DEC-351, DEC-214, DEC-282, DEC-283, and SPEC-003 on moves, sends,
  summons and pad commands: amended to match the behaviour the user accepted in
  design.
- [RV-276 F-5] Further SPEC-003 passages the slice's own list had missed.
- [RV-276 F-9] REQ-049 said a `:detached` move leaves the destination's marks
  unchanged. It opens the window there (DEC-399, and ISS-054 before it). REQ-051
  did not allow a summon with an explicit target (DEC-398).

A revision's change rows cannot name a decision, so the four decisions are edited in
the same pass and have no row of their own.

## Passages, before and after

### § Attach, detach and move: the one-window move [RV-276 F-4 (a)]

Before:

> There are three operations on one window (DEC-096):

After:

> There are three operations on one window (DEC-096). A whole float and a set of
> tiled items move by operations of their own, described after them:

### § Attach, detach and move: whole floats [RV-276 F-4 (a)]

Before:

> `move-items-to-context` moves sibling items, windows or containers, with
> every window in them (DEC-210, DEC-211).

After:

> `move-float-to-context` moves a **whole float**, a window floating alone or a
> floating container, between any two contexts (DEC-394). `move-window-to-context`
> hands a plain float to it. The float arrives open and still floating, whatever
> the destination draws (DEC-396), with its layout, its zoom marks and its box. It
> answers the same outcomes and, after `:moved`, a second value: the item that
> arrived, a container or a window. When the destination already holds
> some of the windows, those stay where they are there and are opened with
> `restore-item`, and the rest arrive as the group. A group left with one window
> is a plain float in the same box. When the destination holds them all, nothing
> arrives, and the outcome is `:detached` (DEC-210, DEC-399).
>
> Only a whole float moves. More than one window of a floating container, short
> of all of it, is refused, unless the destination already holds every one of
> them: then they only leave the source (DEC-394). One window of a floating
> container leaves it: as a plain float for an overlay (DEC-351), as a tile
> for a context that draws tiles.
>
> `move-items-to-context` moves tiled sibling items, windows or containers, with
> every window in them (DEC-210, DEC-211).

### § Attach, detach and move: tiled overlap [RV-276 F-4 (a)]

Before:

> the destination already holds stay where they are there. The rest enter
> the destination together

After:

> the destination already holds stay where they are there and keep their
> minimised marks, unlike those a whole float meets (ISS-061). The rest enter
> the destination together

### § Attach, detach and move: the source of a command [RV-276 F-4 (a)]

Before:

> On the pinned context or a pad, `move` and `carry`
> therefore move the window out of the overlay.

After:

> On the pinned context or a pad, `move` and `carry`
> therefore move the window, or the whole float selected, out of the overlay.
> `carry-to-context` refuses a pad and the pinned context as its destination:
> `carry-to-pad` and `pin` go there (DEC-395).

### § Attach, detach and move: sends [RV-276 F-4 (a)]

Before:

> `send-to-overlay` sends a window into the pinned context or a pad. It
> floats the window first when it tiles in the context that shows it, and it
> checks everything before it changes anything. `pin-window` and
> `send-to-pad` share it.

After:

> `send-to-overlay` sends the selected items into the pinned context or a pad as
> one float (DEC-393). Tiles float first, as one container, in the context they
> leave; a floating container goes whole. It checks the whole selection before it
> changes anything (DEC-397). When the overlay already holds every window, they only
> leave the source, and need no box. `pin`, `pin-window`, `send-to-pad` and
> `carry-to-pad` share it.

### § Attach, detach and move: moving and showing are separate [RV-276 F-5 (b)]

Before:

> tier. The first call is exported, so a key can be bound to the move alone.

After:

> tier. For one window the move alone is exported, so a key can be bound to it:
> `pin-window` is `pin` without the show.

### the table under it [RV-276 F-5 (b)]

Before:

> | `pin` | `pin-window` | the pins, after any outcome but a refusal |
> | `unpin` | `move-window`, from the pinned context to the current one | what `move-window` shows |

After:

> | `pin` | `send-to-overlay` | the pins, after any outcome but a refusal |
> | `unpin` | `move-floating-items`, from the pinned context to the current one | what `move-floating-items` shows |
> | `move-floating-items` | `move-window` for one window, `move-float-to-context` for a whole float | the current context's floats, when it is the destination and floats one of the windows (`reveal-float`) |

### § Focus across tiers: focusing a window [RV-276 F-5 (g)]

Before:

>   no such context, it shows the hidden pins when they float the window, and
>   focuses it there. It refuses an orphan, and a window held only by a
>   hidden pad. It never summons a pad.

After:

>   no such context, it shows the hidden pins when they float the window, alone or
>   in a floating container, and focuses it there. It refuses an orphan, and a
>   window held only by a hidden pad. It never summons a pad. `raise-or-run`, told to
>   show pads, does: it opens the window and summons its pad once, with the window as
>   target (DEC-398).

### § Focus across tiers: the departure rules [RV-276 F-5 (c)]

Before:

>   `move-window-to-context` captures and settles by hand, and only after a
>   `:moved` or `:detached` outcome.

After:

>   A move with a pad at either end is wrapped too, by `with-pad-departures`
>   (`src/wm/membership.lisp`), around its writes only, so a refusal or `:unchanged`
>   settles nothing.

### § Focus across tiers: summon [RV-276 F-4 (f)]

Before:

> - **Summon.** Summoning a pad focuses, for the issuing seat only, the
>   most recent live pad window in that seat's committed history (DEC-283;
>   REQ-051).
>   With none, it focuses the pad's **front float**: the top of the order
>   `show-floating` computes from the floating list.

After:

> - **Summon.** Summoning a pad focuses, for the issuing seat only, the
>   target the caller names, when the pad floats it open (DEC-398). Without one, it
>   focuses the most recent live pad window in that seat's committed history
>   (DEC-283; REQ-051). A window inside a floating container counts as a plain
>   float does, unless it or a container above it is minimised.
>   With none, it focuses the pad's **front float**: the top of the order
>   `show-floating` computes from the floating list, and of a floating container its
>   first open window in tree order.

### § Pads, Primitives [RV-276 F-4 (f)]

Before:

> - `summon-pad` makes a pad current, shows it, and focuses it by the
>   summon rule.

After:

> - `summon-pad` makes a pad current, shows it, and focuses it by the
>   summon rule. It takes an optional target window, and makes one focus request and
>   one summoner record either way.

### § Pads, Definitions and commands [RV-276 F-5 (d)]

Before:

> - **Commands.** Four unbound commands. All but `hide-pad` take a pad
>   name:
>   - `send-to-pad` moves the focused window into the pad, creating the pad
>     if needed. A tile is floated first, and a window with no box is
>     refused. It reports `:moved` or `:detached` and never shows or hides a
>     pad.

After:

> - **Commands.** Five unbound commands. All but `hide-pad` take a pad
>   name:
>   - `send-to-pad` sends the selection into the pad as one float
>     (`send-to-overlay`), creating the pad if needed. A refused send creates
>     none. It reports `:moved` or `:detached` and never shows or hides a pad.
>   - `carry-to-pad` sends as `send-to-pad` does, then summons the pad with the
>     window that had the keyboard as target. A container that arrived whole stays
>     selected. After a refusal or `:unchanged` it shows nothing (DEC-395).

### § Pads, last paragraph of Definitions and commands [RV-276 F-5 (c)]

Before:

> A move with a pad at either end is a pad operation. `move-window-to-context`
> runs the departure rules itself, after a `:moved` or `:detached`
> outcome.

After:

> A move of a window or a whole float with a pad at either end is a pad operation.
> The mover runs the departure rules itself, through `with-pad-departures`, once per
> `:moved` or `:detached` outcome.

### § Source boundaries and verification: evidence [RV-276 F-5 (e)]

Before:

> | Pads: primitives, departures, summon, commands and claims |

After:

> | Whole-float moves: the group, its box, overlaps, history and departures; moves, carries and `unpin` of a group | `t/floating-containers.lisp`, `t/tier-visibility.lisp` |
> | Pads: primitives, departures, summon, commands and claims |

### § Decisions: membership and moves [RV-276 F-5 (h)]

Before:

>   DEC-268, DEC-269, DEC-318, DEC-319.

After:

>   DEC-268, DEC-269, DEC-318, DEC-319, DEC-351, DEC-393 to DEC-397, DEC-399.

### § Decisions: focus [RV-276 F-5 (h)]

Before:

>   DEC-265, DEC-283, DEC-284.

After:

>   DEC-265, DEC-283, DEC-284, DEC-398.

### REQ-049 criterion 3 [RV-276 F-9]

Before:

> A :detached move leaves the destination occurrence and its marks unchanged and removes the source occurrence.

After:

> A :detached move opens the destination occurrence, keeps its layer and its other marks, and removes the source occurrence.

### REQ-049 criterion 4 and a new one after it [RV-276 F-9]

Before:

>   "A :moved window carries its marks and whether it floats.",

After:

>   "A :moved window arrives open and carries its zoom marks and whether it floats; one leaving a floating container arrives as a plain float in an overlay and as a tile in a context that draws tiles.",
>   "A floating container moves whole, with its layout and box; windows the destination already holds stay in place there and are opened, and the rest arrive as the group.",

### REQ-049 last criterion [RV-276 F-9]

Before:

> windows the destination already holds stay where they are.",

After:

> windows the destination already holds stay where they are and keep their minimised marks.",

### REQ-051 statement [RV-276 F-9]

Before:

> Summoning a pad focuses, for the issuing seat only, the most recent live window of the pad in that seat's committed history, else the pad's front float as show-floating orders the floating list. An empty pad makes no focus request, and summoning the shown pad requests focus again (DEC-283).

After:

> Summoning a pad focuses, for the issuing seat only, the target the caller names when the pad floats it open, else the most recent live window of the pad in that seat's committed history, else the pad's front float as show-floating orders the floating list. An empty pad makes no focus request, and summoning the shown pad requests focus again (DEC-283, DEC-398).

### REQ-051 criterion 1 and a new one before it [RV-276 F-9]

Before:

>   "A seat that has focused a pad window gets that window on summon; a seat that has not gets the front float.",

After:

>   "A target the pad floats open, alone or in a floating container, gets the focus; any other target is passed over.",
>   "Without a target, a seat that has focused a pad window gets that window on summon; a seat that has not gets the front float, which for a floating container is its first open window in tree order.",

### DEC-351 consequence [RV-276 F-4]

Before:

> A container or a run is still refused a move to another context

After:

> A floating container selected whole moves whole and a tiled run or container is sent as one float (DEC-393 and DEC-394)

### DEC-214 choice [RV-276 F-4]

Before:

> the grafted container in the destination tree, under

After:

> the moved container in the destination, its tree or its float, under

### DEC-282 choice [RV-276 F-4]

Before:

> send-to-pad moves a window into the named pad and writes neither slot nor flag.

After:

> send-to-pad moves the selection into the named pad as one float and writes neither slot nor flag.

### DEC-283 choice [RV-276 F-4]

Before:

> focuses for the issuing seat only: the window that seat focused most recently among the pad's live floats, read from its committed history (not the pending-switch view); else the pad's front float,

After:

> focuses for the issuing seat only: the target window the caller names, when the pad floats it open; else the window that seat focused most recently among the pad's live floats, those inside open floating containers included, read from its committed history (not the pending-switch view); else the pad's front float (of a floating container, its first open window in tree order),

### Amendment notes added to the four decisions

- DEC-351: the consequence is replaced. The rejected alternative's reason, that a floating container cannot reach a pad or a pin, no longer holds: one moves whole (DEC-394), and `pin` and `send-to-pad` send the selection (DEC-393). The choice stands for one selected window.
- DEC-214: "in the destination tree" is now "in the destination, its tree or its float" (DEC-395).
- DEC-282: `send-to-pad` "moves a window" is now "moves the selection as one float" (DEC-393). It still writes neither slot nor flag.
- DEC-283: a summon may name its target, and reaches windows inside open floating containers (DEC-398).
