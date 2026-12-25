# REV REV-063 — RFC-013 content: process designator, pid, and the application's side of a link

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

RFC-013 (how orrery knows which application object a window shows) is resolved
by DEC-496 and DEC-497. Its orrery side is built (IMP-244). No spec records any
of it: SPEC-001 § Control interface lacks the `process=PID` designator and the
`pid` field, and no spec states who makes and keeps a link between a window and
an application's thing. The spec coverage map of 2026-12-26
(`.doctrine/state/coverage-map-rfc-013.md`) found the homes; the user accepted
them the same day ("1. yes"; "direct is fine": a revision with no slice).

Two parts, which can land apart:

- **Part 1, built behaviour:** SPEC-001, PRD-002 "designator", REQ-020.
- **Part 2, the contract:** PRD-003 (a principle, a new requirement, a
  behaviour), SPEC-007, PRD-002's new terms.

The new requirement has no `introduce` row: `revision change add --member-of`
takes a SPEC and refuses a PRD. It is added with `spec req add` under the
PRD-003 `modify` row.

Held back on purpose:

- Retraction is stated as today's contract (the asserter's own sweep). It does
  not rule out a lifetime per write, which RFC-011 leaves open.
- "The last reporter stands" is a stated limit, not a promise of one thing per
  window.
- Classifiers are SL-056's (DEC-491). Nothing here specifies one.

## Passages, before and after

### SPEC-001: § Control interface, Queries, the `windows` fields

Before:

>   `windows` and `orphans` (`id`, `app_id`, `title`, `identifier`, the
>   foreign-toplevel identifier, `width` and `height`, the size the client last
>   reported, 0 until it reports one, `focused`, `contexts`, `minimised`,
>   `attributes`),

After:

>   `windows` and `orphans` (`id`, `app_id`, `title`, `identifier`, the
>   foreign-toplevel identifier, `pid`, the process id of the window's client,
>   null when river gave none, `width` and `height`, the size the client last
>   reported, 0 until it reports one, `focused`, `contexts`, `minimised`,
>   `attributes`). River calls the pid unreliable: a pid can be reused, and
>   several windows can share one,

### SPEC-001: § Control interface, Queries, the window designator

Before:

>   form. A window designator may also be `KEY=VALUE`, the one window that has
>   that attribute with that value, or that value in its list. When none or several
>   do, it is refused (DEC-456).

After:

>   form. A window designator may also be `KEY=VALUE`, the one window that has
>   that attribute with that value, or that value in its list. When none or several
>   do, it is refused (DEC-456). It may also be `process=PID`, PID a positive
>   integer in ASCII digits: the window whose client is that process, or else
>   the nearest ancestor of it that is some window's client
>   (`windows-of-process`; `process-ancestry`, `src/model/process.lisp`). So a
>   program in a terminal names the terminal it runs in, and a terminal started
>   from another terminal's shell names itself. When the process is in no
>   window, or its client has several, it is refused, as for an attribute. This
>   form is read before `KEY=VALUE`: `process=42` never names an attribute
>   called `process`, and `process=` with any other value is an attribute
>   designator. Each resolution follows one process's parents through `/proc`
>   on the WM thread, for at most 64 steps. Orrery keeps no table of processes
>   and reads no process's arguments (DEC-496).

### SPEC-001: § Control interface, Event stream

Before:

>   event's window carries the `windows` query's fields, `identifier`, `width`
>   and `height` included; the size is the one at the last event, since a resize
>   alone sends no event.

After:

>   event's window carries the `windows` query's fields, `identifier`, `pid`,
>   `width` and `height` included; the size is the one at the last event, since
>   a resize alone sends no event, and neither does a change of pid.

### SPEC-001: § Verification, one new row

After (added below "Query fields, their encodings and the `plan` query"):

> | A process's ancestry, the window a process names, and its refusals | `t/process.lisp`, `t/commands.lisp` |

### SPEC-001: `spec-001.toml`, one new anchor

After:

> ```toml
> [[source]]
> language = "lisp"
> identifier = "src/model/process.lisp"
> module = "orrery.model"
> ```

### PRD-002: External control, "designator"

Before:

> | designator | An argument that names a context or a window: `@id`; for a context, also a position or a name; for a window, also `KEY=VALUE`, an attribute only that window has. It is parsed on the socket thread and resolved on the WM thread. |

After:

> | designator | An argument that names a context or a window: `@id`; for a context, also a position or a name; for a window, also `KEY=VALUE`, an attribute only that window has, or `process=PID`, the window that process runs in. It is parsed on the socket thread and resolved on the WM thread. |

### PRD-002: External control, four new terms

After (added below "designator"):

> | asserter | The party that writes an attribute and keeps it true: orrery, the user, or an application's side. A key's prefix names it, as `NAME/key`; a key with no prefix is orrery's own. This is a convention: orrery does not identify a writer (DEC-490). |
> | link | The fact that a window shows one of an application's things, such as a session, a frame or a browser window. It is an attribute under the application's prefix. The application's side makes it, keeps it true and clears it (DEC-496). |
> | handshake | The way an application's side finds its own window once, so that it can write a link: by its process, by a token given at launch, or by a marker. |
> | marker | A prefix that an application writes in its own title for a handshake. Only the application's own side reads it. A title is never a standing source of identity (DEC-497). |

### REQ-020: one new acceptance criterion

After (added below the `KEY=VALUE` criterion):

> - A program names the window it runs in as process=PID, as in orrery set-window-attributes "process=$PPID" '{"role":"editor"}', without knowing the window's id; it is refused when the process is in no window or its client has several. orrery --json windows reports each window's pid.

### PRD-003: § 2 Scope, the out-of-process bullet

Before:

> - The out-of-process surface as a boundary with a promise: what an external
>   program may rely on. The query and command interface itself stays in
>   PRD-001 (REQ-020); this spec adds its stability promise.

After:

> - The out-of-process surface as a boundary with a promise: what an external
>   program may rely on, and what an application that writes facts onto its
>   windows owes in return. The query and command interface itself stays in
>   PRD-001 (REQ-020); this spec adds its stability promise and the division
>   of work between orrery and an application.

### PRD-003: § 3 Principles, one new principle

After (added last):

> - **Orrery learns no application.** An application knows its own things: a
>   session, a frame, a browser window. The side that knows a thing links it to
>   its window and keeps the link true. Orrery offers general means to name a
>   window and to hold attributes. It parses no application's arguments or
>   titles, and it has no designator, table or rule made for one application
>   (DEC-496).

### PRD-003: one new requirement (REQ-075, FR-007, functional, pending)

Title: An application links its window to its thing by general means

Description:

> An external program can find the window that shows one of its things, write
> that link and its facts onto the window, and clear them, with the general
> control interface alone. The application's side does this work and keeps the
> link true; orrery adds nothing made for one application.

Tags: `surface:out-of-process`

Acceptance criteria:

> - A program whose process runs in the window names it by process=PID (REQ-020).
> - A program whose one process owns several windows finds each window once, by a token orrery gave at launch or by a marker it wrote in its own title, read from the windows query with its pid; afterwards it names the window by an attribute of its own.
> - Each key an application writes is under its own prefix, NAME/key; orrery's own keys have no prefix (DEC-490). A convention: orrery does not enforce it.
> - An application clears the link and the facts it wrote when the link ends. Orrery checks no link when an attribute is read: an application's attribute is right as of its asserter's last report.
> - No consumer reads a title as identity: not orrery, not a classifier, not a picker. Only the application's own side reads the marker it wrote (DEC-497).
> - Where one window shows several of an application's things, it holds what was reported last. Nothing promises one thing per window.

### PRD-003: § 6 Behaviour, one new flow

After (added below "Promoting a prototype"):

> **Linking a window to an application's thing.** An application's side wants
> to write a fact about one of its things onto the window that shows it, or to
> let the user go to that window. It finds the window by one of three
> handshakes, according to how the application relates to its windows:
>
> - by process, when each window has a process of its own, as a terminal has:
>   it names the window by a process that runs in it;
> - by a token at launch, when orrery's command opens the window: the window
>   that returns the token gets the attributes the command asked for. This
>   needs the activation extension, which only the river fork has (REQ-045,
>   REQ-047). On mainline river no token arrives and the window is not tagged;
> - by a marker, when one process owns every window: it writes a marker in its
>   own title, finds the window with its pid and that marker, and writes its
>   attribute to that window by id.
>
> After the handshake every consumer names the window by the attribute. The
> application's side writes the link again on each report and clears it when
> the thing leaves the window. Known limits: a window is not addressable
> between opening and the first write; a window that shows several things
> holds the last one reported; a reused pid can name the wrong window.

### PRD-003: § 7 Verification, one new paragraph

After (added below the platform paragraph):

> Orrery's side of the linking requirement is verified with REQ-020: tests of
> the process designator, the `pid` field and attribute writes. The
> application's side is a convention between programs. It is checked by review
> of each integration, not by orrery's tests.

### SPEC-007: the diagram

Before:

> ```mermaid
> flowchart LR
>     river[River compositor] --- wm[WM process]
>     lisp[Other Lisp consumers] --> projects[Shared project registry]
>     wm --> projects
>     projects --> exports[Versioned snapshots]
>     tools[External tools] --> exports
> ```

After:

> ```mermaid
> flowchart LR
>     river[River compositor] --- wm[WM process]
>     apps[Applications and their agents] -->|control socket| wm
>     lisp[Other Lisp consumers] --> projects[Shared project registry]
>     wm --> projects
>     projects --> exports[Versioned snapshots]
>     tools[External tools] --> exports
> ```

### SPEC-007: one new section, at the end

After:

> ## Applications and their windows
>
> An application's side reaches the WM only through the control socket
> (SPEC-001 § Control interface). The relation between an application's things
> and its windows belongs to the application (PRD-003 § 3; DEC-496).
>
> | the application's side | the WM |
> |---|---|
> | knows its things and which window shows each | knows windows; learns no application |
> | finds its own window by a handshake | resolves an `@id`, an attribute or a process to one window |
> | writes the link and its facts under its own prefix (DEC-490) | holds what was written; checks no link on read |
> | writes again on each report; clears by its own sweep | serves each window's `pid` so that a sweep can test descent |
>
> There are three handshakes, one for each way an application relates to its
> windows:
>
> | handshake | fits | the WM's means |
> |---|---|---|
> | by process | one process per window (a terminal and the session attached in it) | the `process=PID` designator |
> | by a token at launch | a window the WM's own command opens (an editor frame) | a window claim with an activation token (SPEC-003 § Window claims); needs `river-activation-v1`, which is in the river fork only |
> | by a marker | one process that owns every window (a browser) | the `windows` query's `pid` and `title`, then a write by `@id` (DEC-497) |
>
> A reporter that cannot see the host's processes, such as one in a jail, sends
> its value to a host process that holds the thing's name. That process finds
> the windows. No pid crosses the boundary.
>
> An application's attribute is right as of its asserter's last report, not as
> of the read. A window that shows several things holds what the last reporter
> wrote.

### SPEC-007: `spec-007.toml`, `responsibilities`

After (one entry added):

> "State the division of work between the WM and an application that writes facts onto its windows.",

## As landed

The user agreed to the drafts on 2026-12-26 ("yes"). The new requirement is
REQ-075. Three passages cite it where the draft said "the linking requirement"
or cited nothing: PRD-003 § 2 and § 7, and SPEC-007's new section. The rest is
as drafted. The user noted that IMP-248 (the Firefox handshake) is being built
in another thread; until it lands, the config's `bin/firefox-tabs` does not
meet REQ-075's title criterion.
