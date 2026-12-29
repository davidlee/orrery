# REV REV-071 — reconcile SL-057

Revision — a pending revise-intent against authored governance/spec truth. The structured
`[[change]]` payload lives in the sister `revision-071.toml`.

## Rationale

SL-057 packaged orrery for Arch and Nix. On the way it put one wake service in place of the
animation ticker and the hold timers, gave orrery an on-screen message of its own, and moved
the protocol XML into the repository. The governing texts still describe what was there
before. Each change below follows the code as shipped and audited; none asks for new work.

| Texts | Driven by |
|---|---|
| SPEC-001, REQ-027 | RV-320 F-6 |
| SPEC-009, SPEC-010, PRD-001, PRD-002, PRD-003, ADR-001 | RV-320 F-7 |
| ADR-002, SPEC-003 | the same fault as F-6, found while drafting: not in the brief |

## Changes

### SPEC-001 § source anchors

Before:

> identifier = "src/session/ticker.lisp"

After:

> identifier = "src/session/wake-service.lisp"

### SPEC-001 § source anchors (two added)

Before:

> [[source]]
> language = "lisp"
> identifier = "src/session/main.lisp"

After:

> [[source]]
> language = "lisp"
> identifier = "src/model/wakes.lisp"
> module = "orrery.model"
>
> [[source]]
> language = "lisp"
> identifier = "src/session/client-environment.lisp"
> module = "orrery.session"
>
> [[source]]
> language = "lisp"
> identifier = "src/session/main.lisp"

### SPEC-001 § The WM thread and the mailbox

Before:

> A third object, the *motion handoff*,
> coordinates with orrery's own ticker thread and not with callers
> ([Render sequence](#render-sequence)).

After:

> A third object, the *wakes*,
> coordinates with orrery's own wake service and not with callers
> ([The wake service](#the-wake-service)).

### SPEC-001 § Render sequence, strips

Before:

> - the motion handoff is closed, so no ticker is left to finish a slide.

After:

> - the wakes are closed, so nothing is left to finish a slide.

### SPEC-001 § Render sequence, folds

Before:

> - the last render did not draw it;
> - the motion handoff is closed.

After:

> - the last render did not draw it;
> - the wakes are closed.

### SPEC-001 § The wake service (new heading in § Render sequence)

Before:

> The *motion handoff* is full while a strip is drawn off its rest or an accordion folds,
> and empty otherwise. The *ticker* (`src/session/ticker.lisp`) is a session thread that
> sleeps while it is empty. While it is full, the ticker sends `manage_dirty`
> through the gate every 1/60 s, so river opens a manage and then a render sequence
> for each frame. After a slide ends, at most two late sequences follow, and then
> the ticker does not wake river (DEC-341). The only other self-wake is the
> one-shot timer of a window that waits for a claim (`arm-wake`,
> `src/wm/claims.lisp`; SPEC-003 § Window claims). It asks once, at the wait's
> deadline, and decides nothing. A third should unify them (DEC-453).
>
> Then orrery uses

After:

> Render then says whether anything still moves: the wakes tick while a strip is drawn
> off its rest or an accordion folds, and not otherwise ([The wake service](#the-wake-service)).
>
> Then orrery uses

### SPEC-001 § The wake service (new section, before Source boundaries)

Before:

> orrery ends with `render_finish`.

After:

> orrery ends with `render_finish`.
>
> ## The wake service
>
> Orrery wakes itself for what no event of river's will bring. One session thread does
> it, the *wake service* (`src/session/wake-service.lisp`; DEC-453). It waits on the
> *wakes* (`src/model/wakes.lisp`): a list of deadlines, and whether to tick. When one is
> due it sends `manage_dirty` through the gate. It decides nothing: the WM thread works
> out, from the clock, what each sequence is for.
>
> - **Ticks.** While something moves, one every 1/60 s, so river opens a manage and then a
>   render sequence for each frame. After the motion ends, at most two late sequences
>   follow (DEC-341). The WM thread alone turns ticking on and off.
> - **Deadlines.** `wake-at` sets one, from any thread. A window that waits for a claim
>   (SPEC-003 § Window claims) and orrery's own message (SPEC-010 § Orrery's own message)
>   use it. It is never cancelled, since a sequence with nothing to do is harmless. One
>   sequence serves every deadline that has passed.
> - **Calls.** `call-at`, on the WM thread, has a function called in the first manage
>   sequence at or after a deadline: `manage` posts what is due before it drains the
>   mailbox. It cannot be cancelled either, so the function decides for itself whether it
>   still applies.
> - **The end.** The service closes the wakes as it ends, however it ends, and asks for
>   one last sequence. From then on nothing slides, folds or waits: `wake-at` answers NIL,
>   and `call-at` posts its function at once.

### SPEC-001 § Failure containment

Before:

> | The ticker | A condition is reported and ends the thread, which closes the motion handoff and asks for one last manage sequence, so a strip in mid-slide goes to rest. From then on strips jump. A river that stalls for about 5 s in mid-slide can cause this (ISS-049). |

After:

> | The wake service | A condition is reported and ends the thread, which closes the wakes and asks for one last manage sequence, so a strip in mid-slide goes to rest, a waiting window is placed and every timed call runs. From then on strips jump. A river that stalls for about 5 s in mid-slide can cause this (ISS-049). |

### SPEC-001 § Startup, start

Before:

> On success it publishes `*wm*`, starts the
> ticker and then the WM thread. A ticker that cannot be made is reported, and the
> session goes on with strips that jump.

After:

> On success it publishes `*wm*`, starts the
> wake service and then the WM thread. A wake service that cannot be made is reported,
> and the session goes on with strips that jump.

### SPEC-001 § Startup, a client's environment

Before:

> It does not check
> a shell command (`src/session/programs.lisp`).

After:

> It does not check
> a shell command (`src/session/programs.lisp`).
>
> A client is given the user's environment, not orrery's. A launcher that changes a
> variable for orrery's own use first saves it in a private pair, `ORRERY_HAD_NAME` and
> `ORRERY_OLD_NAME`, and `spawn` gives the client the saved value, or no variable where
> there was none. A pair already there is left alone, so the first launcher to save keeps
> the user's value. The pairs never reach a client. The header of
> `src/session/client-environment.lisp` defines the format.

### SPEC-001 § Startup, run-session

Before:

> `main` (`src/session/main.lisp`) starts through `start-restored`.

After:

> A session starts in `run-session` (`src/session/main.lisp`), however orrery was loaded:
> from a checkout by `scripts/session.lisp`, or from the saved executable. It removes a
> stale control socket (§ Control interface) and calls `main`. A REPL calls `start`, which
> removes nothing.
>
> `main` starts through `start-restored`.

### SPEC-001 § Startup, startup-complete

Before:

> A REPL start passes no `:on-ready` and makes no sync.

After:

> A REPL start passes no `:on-ready` and makes no sync.
>
> Once the hold is released, `main` posts a function that prints and flushes "orrery:
> startup-complete", unless the WM has stopped or is stopping. An init file that fails
> still counts as loaded; one that stops orrery prints no such line. Whoever runs the
> session reads both lines from orrery's stderr. Another thread's output can garble one
> (RSK-016).

### SPEC-001 § Shutdown

Before:

> The WM thread closes the gate and the
> motion handoff, which ends the ticker, and retires

After:

> The WM thread closes the gate and the
> wakes, which ends the wake service, and retires

### SPEC-001 § Control interface, Server

Before:

> The launcher, `scripts/session`, alone removes a stale one before
>   `main`: a socket

After:

> `run-session` alone removes a stale one, before
>   `main`: a socket

### SPEC-001 § Concerns, Thread ownership

Before:

> the motion handoff, which says only whether a strip slides
>   (REV-041), and

After:

> the wakes, which hold only when to wake and
>   whether to tick (REV-041, REV-071), and

### REQ-027, third criterion

Before:

> the motion handoff (only whether a strip slides, DEC-341)

After:

> the wakes (only deadlines, whether to tick and whether they are closed, DEC-453)

### ADR-002, shared state [not in the brief]

Before:

> the motion handoff,
>   which says only whether a strip slides or an accordion folds (DEC-341, SL-047);

After:

> the wakes,
>   which hold only when orrery is to wake itself: deadlines, whether to tick, and
>   whether they are closed (DEC-453, SL-057);

### ADR-002, amendment note [not in the brief]

Before:

>   project host's reload coordination.)

After:

>   project host's reload coordination. Amended by REV-071, reconciling SL-057: the
>   wakes, in place of the motion handoff.)

### ADR-002, the ticker [not in the brief]

Before:

> the *ticker*, which
>   wakes the WM thread for each frame of a slide. It changes no state, so it has
>   no closure to post. The WM thread alone writes the motion handoff's value, and
>   the ticker reads it. The teardown closes the handoff, and so does the ticker
>   when it ends or cannot start (DEC-341).

After:

> the *wake
>   service*, which wakes the WM thread for each frame of a slide or a fold, and at each
>   deadline set. It changes no WM state, so it has no closure to post. The WM thread
>   alone says whether to tick; any thread may set a deadline. The teardown closes the
>   wakes, and so does the service when it ends or cannot start (DEC-453).

### SPEC-003 § Window claims [not in the brief]

Before:

> Each wait has a one-shot timer that
>   asks for a manage sequence at the deadline (SPEC-001 § Render sequence); if it
>   cannot be made, the window is placed at once.

After:

> Each wait sets a wake for its
>   deadline (SPEC-001 § The wake service); when the wakes are closed, the window is
>   placed at once.

### SPEC-010 § Kinds

Before:

> | `:drop` | a strip of a drag's outline: the item carried, or where it would land | role, edge |

After:

> | `:drop` | a strip of a drag's outline: the item carried, or where it would land | role, edge |
> | `:message` | orrery's own message | one for the display |

### SPEC-010 § Orrery's own message (new, before § Pictures)

Before:

> ### Floats as pictures

After:

> ### Orrery's own message
>
> One line of text that orrery shows itself, for what nothing else can say: a report when
> noctalia cannot show it as a notification, and what became of a lock (DEC-514).
> `show-message` sets it, in place of any before it, for `*message-seconds*`.
>
> - **It is no tier's chrome.** `message-item` derives it from the text, the clock and the
>   area windows are laid out in, not from a plan. It takes no press.
> - **It lies** centred, a font size below the top of the area, and as wide as its text. A
>   text too long for the area is clipped.
> - **It ends by a wake** (SPEC-001 § The wake service). Where no wake service runs, it goes
>   at the first render after its time.
> - **It is always legible.** It has the `:bar-focused` pair, the bar's border and the
>   style's font. Without an opaque pair it is light text on dark, and without a font,
>   `sans-serif` at 14 (`message-style`).
>
> ### Floats as pictures

### SPEC-010 § The style

Before:

> **Style comes from the plan.** The plan carries the style it was evaluated with, so
> chrome cannot draw new widths around old rects. A plan without a style asks for no
> chrome.

After:

> **Style comes from the plan.** The plan carries the style it was evaluated with, so
> chrome cannot draw new widths around old rects. A plan without a style asks for no
> chrome. The one exception is orrery's own message, which has no plan and reads the
> global style.

### SPEC-010 § Stacking

Before:

> The outlines (selection, split and drop) are raised once,
> above every tier.

After:

> The outlines (selection, split and drop) are raised once,
> above every tier, and orrery's own message above those.

### SPEC-010 § Decisions

Before:

> - Tiers and the dim: DEC-260, DEC-288.

After:

> - Tiers and the dim: DEC-260, DEC-288.
> - Orrery's own message: DEC-514.

### SPEC-009 § Packaging

Before:

> onto PATH. `orrery` is not wrapped, so that a plugin talks to the session's own.

After:

> onto PATH. The Arch and Nix packages of orrery install the plugins in
> `share/orrery/noctalia`. `orrery` is not wrapped, so that a plugin talks to the
> session's own.

### SPEC-009 § The picker, a missing program

Before:

> `open-picker` also
> finds each program's full path, because noctalia's PATH may differ, and leaves any
> mode first, so that the picker gets the keys.

After:

> `open-picker` also
> finds each program's full path, because noctalia's PATH may differ, and leaves any
> mode first, so that the picker gets the keys. When a program that the request
> names is missing, `open-picker` refuses it and says on screen what is missing; nothing
> opens and no mode is left.

### PRD-001 § Scope, out of scope

Before:

> orrery reserves their space and
>   supplies them state; it does not draw them.

After:

> orrery reserves their space and
>   supplies them state; it does not draw them. What orrery itself has to say goes to
>   them as a notification. When none can be shown, orrery shows one line of its own.

### PRD-002 § glossary, ticker

Before:

> | ticker | The thread that asks river for a manage sequence for each frame of a slide or an accordion's fold, and sleeps while nothing moves (DEC-341). |

After:

> | wake service | The thread through which orrery wakes itself: it asks river for a manage sequence at each deadline set, and for each frame of a slide or an accordion's fold. It sleeps while nothing is due (DEC-453). |

### PRD-002 § glossary, message

Before:

> Never "item" (compare *item*, *chrome item*). |

After:

> Never "item" (compare *item*, *chrome item*). Not to be confused with an *on-screen message*. |
> | on-screen message | One line of text that orrery shows itself for a few seconds, when no notification can say it (DEC-514). In code, `show-message`. |

### PRD-003 § Scope, out of scope

Before:

> - Multi-user distribution concerns such as a package registry for third-party
>   extensions. See OQ-5.

After:

> - Distributing third-party extensions, for example through a package registry. See
>   OQ-5.

### PRD-003 OQ-5

Before:

>   Packaging and third-party extensions stay out of scope until then.

After:

>   Third-party extensions stay out of scope until then. **Amended 2026-12-30 (REV-071;
>   SL-057):** orrery itself is packaged, for Arch and for Nix, from one release archive.
>   Neither package is published yet. No name is promised as stable by this.

### ADR-001 § Decision

Before:

> Bindings are generated at build time from the protocol XML that ships with
> the river in the dev shell (see DEC-001).

After:

> Bindings are generated at build time from the protocol XML in `protocols/`,
> which the gate compares with that of the river in the dev shell (see DEC-001;
> amended by REV-071, for SL-057: a build needs no dev shell).

### REQ-002 and REQ-047: status active

Driven by RV-320 F-10. The evidence is SL-057's (`evidence.md`), with its weak points:

- REQ-002: `t/init-file.lisp` covers loading the init file and one that fails. In the Arch
  guest an empty home gave terminals, closing and a restart by the shipped keys. Switching
  contexts has shipped keys, but the guest's record does not say that it was tried.
- REQ-047: README (Install, What stock river lacks), `protocols/README.md` and the PKGBUILD
  declare the dependencies, and the guest worked with the required ones alone. The river
  fork comes with the Nix package only: Arch users are told what they lack, not how to
  install it.

REQ-045 is not changed: its second criterion waits for IMP-271.

## Approval

The user approved this wording on 2026-12-30 (reply "yes"), with the additions to ADR-002 and
SPEC-003, and the two statuses.
