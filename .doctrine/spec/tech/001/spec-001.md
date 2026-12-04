# SPEC-001: orrery WM process

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

orrery runs as one SBCL process: a Wayland client of river that holds the
`river_window_manager_v1` global (ADR-001). This spec is the container-level
*how* of that process. It covers the source layers, the WM thread and how
other threads reach it, the manage and render sequences, operations and
appliers, failure containment, and start and stop. Terms follow PRD-002;
§ Terms lists the ones this spec adds.

Posture: retrospective. Everything below describes shipped code unless it is
marked **planned** or listed under § Concerns as a gap.

```
           ┌──────────────── SBCL process ─────────────────────────┐
 REPL ────►│ REPL thread(s) ──post message──► mailbox ─┐           │
 (SLY)     │        │                                  │ take-all  │
           │        └──send manage_dirty (via gate)──┐ ▼           │
           │                                         │ WM thread   │
           │                                         │ (owns state)│
           └─────────────────────────────────────────┼─────▲───────┘
                                                     ▼     │ events
                                                   river ──┘
                                     manage_start … manage_finish
                                     render_start … render_finish
```

Placement in the corpus: this spec descends from PRD-001 and has no parent.
The component specs, "Arrangement engine" and "Input: seats, focus and key
bindings", take this spec as their parent (IMP-034). They own their own
mechanism, and this spec names them only where the manage sequence calls
into them.

## Responsibilities

- Connect to river, bind window management, and run one WM thread that owns
  all WM state until river finishes with it.
- Give other threads one way in: a message on the mailbox, run in the next
  manage sequence (`call-in-wm`, `refresh`).
- Run the manage sequence and the render sequence in a fixed order of steps.
- Keep decisions pure (L1) and appliers thin (L2).
- Contain failures: always answer river, report and skip a failing message
  or evaluation, and offer `skip-event` on every event.
- Hold the source to six layers and a facade.
- Tear down in an order that no other thread can race.

## Structure: layers and packages

ADR-003 sets six layers. DEC-014 makes each one a package. A package uses
only `cl` and the packages below it (`src/packages.lisp`).

| layer | package | files | holds |
|---|---|---|---|
| L0 | `orrery.foreign` | `src/foreign/` | CFFI bindings (libxkbcommon) |
| L1 | `orrery.model` | `src/model/` | pure decisions: tree, rules, plan, keys, keymaps, reconcile, focus history; and the mailbox and gate as data |
| L2 | `orrery.wm` | `src/wm/` | WM state (`wm`, `window`, `output`, seats, the cell), the manage and render steps, appliers |
| L3 | `orrery.river` | `src/river/` | event handlers: methods on the generated protocol generic functions |
| L4 | `orrery.session` | `src/session/` | connect, the WM thread, `call-in-wm`, `start`/`stop`/`refresh`/`spawn`, keymap API |
| L5 | `orrery.commands` | `src/commands/` | commands and the default keymap |
| (6) | `orrery` | `src/packages.lisp` | the facade: re-exports the REPL API, has no code |

Rules:

- **Upward flow is by generic function.** river's events reach L2 through
  methods defined in L3. There is no hook machinery.
- **Commands are data below L5.** Keymaps hold command symbols. L2 only
  `funcall`s them, so L5 is never a static dependency.
- **L1 sends nothing and holds no global WM state.** It may hold a mutex as
  data (the mailbox, the gate).

Enforcement: an unqualified upward reference interns a fresh symbol and
SBCL warns, which fails `just lint` under POL-001. `scripts/layers.lisp`
holds the layer table and pure checks. `scripts/lint.lisp` runs them over
package inheritance and explicit `orrery.<layer>::` references. Tests in
`t/` are exempt. Known hole (ADR-003): a lower-layer `defmethod` on a
higher-layer generic function name silently defines a new generic function.

Build: `orrery.asd` loads the layers bottom-up. `justfile` runs `test`,
`integration`, `lint` and `gate`.

## The WM thread and the mailbox

ADR-002. One WM thread owns all WM state. It blocks in
`wl_display_dispatch` and runs every event handler.

- **The mailbox** (`src/model/mailbox.lisp`) is the only state shared
  between threads: a mutex and a list of messages (thunks). `post` adds a
  message. `take-all` removes every message, oldest first.
- **`refresh`** sends `manage_dirty` through the gate and flushes. river
  answers with `manage_start`, which wakes the WM thread. There is no wakeup
  pipe and no polling.
- **`call-in-wm`** posts a message, sends `manage_dirty`, and waits for the
  WM thread to run the message. It returns the message's values, or signals
  the message's error again in the caller.
  - On the WM thread itself, it calls the function directly.
  - Each call has a claim, `:pending`, that becomes `:running` (the WM thread
    took it) or `:abandoned` (the caller gave up), whichever comes first.
    So a message runs at most once, and never after its caller has gone.
  - After `timeout` seconds unclaimed, the caller abandons it and gets
    `no-answer`. If the gate closed first, the caller gets `not-running`.
- **The thread guard.** `current-cell` and `fresh-plan` signal an error off
  the WM thread, naming `call-in-wm` (`check-wm-thread`). Seats share the
  guard.
- **The gate** (`src/model/gate.lisp`) guards the connection that the WM
  thread tears down while other threads send on it. Every send from another
  thread passes `through-gate`. Closing the gate waits for any sender inside
  it, and nothing passes after that.

`*wm*` is set from `start` until the WM thread has torn down. While it is
set, orrery is running; `running-wm` signals `not-running` otherwise.

## The manage sequence

river allows window-management changes only between its `manage_start`
event and orrery's `manage_finish` request (ADR-002). `manage`
(`src/wm/wm.lisp`) runs these steps in order:

```
manage_start
  1. run messages, contained       commands and call-in-wm work: edit state
  -- if end-session ran in step 1, stop here: send nothing more --
  2. reap closed windows           drop from the tree (and stored plan), destroy proxies, forget in seats
  3. adopt new windows             insert into the tree, focus, set tiled
  4. reconcile bindings            each seat's binding objects ← its active keymap
  5. reap removed seats            destroy seat proxies after their bindings
  6. arrange                       evaluate, store the plan, propose sizes
  7. send focus                    each seat's focused window
manage_finish                      always sent (unwind-protect)
```

Why this order:

- Messages run first, so a command's edits and a REPL `bind` reach river
  in the same sequence.
- Reaping precedes adoption and arrangement, so nothing plans a closed
  window.
- Bindings are reconciled before seats are reaped, so binding objects are
  destroyed before their seat's proxy.
- Focus is sent last, so a command's focus change and the fallback after a
  close go out in the same sequence.
- After `end-session` (river's `stop`), river leaves later-created objects
  uncreated, and using them is a protocol error (ISS-005). So the rest of
  the sequence sends nothing.

A key press reaches step 1 as a message: the `pressed` handler posts it and
does not send `manage_dirty`, because river always follows `pressed` with
`manage_start` (DEC-009). The message runs the binding target with `*seat*`
bound. So commands always run inside a manage sequence.

## The render sequence

Between `render_start` and `render_finish`, `render` sends the stored plan:
`:show`, `:position` and `:hide` for each window entry, in plan order, then
`:top` for the primary seat's focused window if it has a visible entry. It
reads each window's last reported size to centre it. It keeps no memory of
what it sent last. `render_finish` is always sent (unwind-protect).

The render sequence changes no WM state. It reads only the stored plan, the
reported sizes and the focused window.

## Operations and appliers

A pure L1 decision returns operations: lists that name one change to river
state. A thin L2 applier sends one river request per operation, and decides
nothing (ADR-003).

| decision (L1) | operations | applier (L2) |
|---|---|---|
| `arrange-operations plan` | `(:propose window w h)` | `send-operation` |
| `render-operations plan size-of focused` | `(:show w)` `(:position w x y)` `(:hide w)` `(:top w)` | `send-operation` |
| `binding-operations live desired` | `(:destroy . key)` then `(:create . key)` | `reconcile-bindings` |

The plan itself is the arrangement engine's (ADR-004, DEC-035). This spec
owns where it is stored and when it is written:

- The cell (`src/wm/cell.lisp`) holds the tree, the stored plan and the
  insertion hint. `edit-tree` is the only writer of the tree. `replan` and
  `cell-remove-windows` are the only writers of the stored plan.
- `plan-inputs` is the one place that chooses an evaluation's inputs: the
  area (`wm-area`) and the primary seat's focus history.
- A fresh plan (`fresh-plan`) is evaluated on demand, stored nowhere, and
  sent nowhere.

Not every step is converted yet. Reaping (`destroy`), adoption
(`set_tiled`) and send focus (`focus_window`) still send their requests
directly from L2. ADR-003 converts one step at a time.

## Failure containment

PRD-001 REQ-021: an error must not end the session. These are the
containment points, where a failure is caught, reported and passed:

| where | catches | then |
|---|---|---|
| `manage`/`render` handlers | any non-local exit | `manage_finish` / `render_finish` still sent |
| `run-contained` (each message) | `error` | warning names the message and condition; later messages still run |
| `evaluate-cell` (arrange) | `error` | warning; the stored plan is empty; send focus still runs |
| `dispatch-wayland-event :around` | — (offers a restart) | `skip-event` skips the event and keeps dispatching |
| `call-in-wm` message | `error` | signalled again in the calling thread |

State stays sound through a failure:

- **The stored plan names only windows whose proxies are live**, at every
  exit from the manage sequence. `cell-remove-windows` empties it before
  reaping destroys the first proxy. `replan` empties it before it
  evaluates, so a condition that escapes evaluation leaves it empty.
- A failure in steps 2–5 skips the later steps. `manage_finish` is still
  sent, and the render sequence sends the stored plan as it stands, which
  names only live windows.

With a debugger attached, an error outside these points stops the WM
thread in the debugger. river gets no answers until the developer picks a
restart, usually `skip-event` (ADR-002, QUE-001).

## Start and stop

```
start ── connect ── roundtrip, bind river_window_manager_v1
   │                and river_xkb_bindings_v1 (advertised version)
   │                failure: release what was bound, disconnect
   ├─ *wm* := wm
   └─ thread "orrery": run
        loop: wl_display_dispatch until finished-p
        unwind-protect:
          close gate → destroy xkb_bindings → destroy manager
          → disconnect → *wm* := nil (CAS, only if still this wm)
```

- `finished-p` is set by river's `finished` event, or by `unavailable`
  (another WM holds the global), which also warns.
- `stop` runs `end-session` through `call-in-wm`, then joins the WM thread
  for up to `timeout` seconds. Called on the WM thread (from a command), it
  does not wait: the thread ends after the current manage sequence.
  `end-session` sends `stop` at most once.
- The gate closes before any proxy is destroyed, so no other thread's send
  can use a freed proxy or display.
- `start` refuses while `*wm*` is set. `spawn` runs a shell command with
  `WAYLAND_DISPLAY` set to the managed display.

## Protocol layer

The protocol bindings are vendored and patched (DEC-001, DEC-002).
`vendor/cl-wayland-client` generates a Lisp class per interface and a
plain function per request from protocol XML at build time.
`vendor/asdf-generated-system` makes each protocol an ASDF system.

- Requests are plain functions, so tests cannot fake them by subclassing
  (ADR-003). L2 behaviour is tested against headless river.
- Events are generic functions. L3 defines methods on them.
- A protocol system is loaded only as a dependency of orrery (DEC-015).
  Reloading one by hand replaces orrery's event handlers (ISS-003).

No separate spec covers this layer (IMP-034 item 4).

## Concerns

Gaps, as evidence against REQ-021 and the protocol rules:

- **No debugger: nothing chooses `skip-event`.** Only the integration
  harness invokes it (`t/headless.lisp`, `with-skipped-wm-errors`). In a
  process run with the debugger disabled, an error outside the containment
  points (an event handler, steps 2–5, an applier) reaches
  `*invoke-debugger-hook*`, and SBCL exits. REQ-021 is not met there.
  *Inference* from the code and SBCL's documented `--disable-debugger`
  behaviour; not yet shown by a test.
- **Serious conditions escape.** `run-contained` and `evaluate-cell`
  handle `error`, not `serious-condition`. A rule that recurses without
  bound exhausts the stack and reaches the debugger (RSK-003).
- **A failure in step 1 that escapes `run-contained`** (a non-`error`
  condition) skips steps 2–7 for that sequence.
- **Errors are reported only as warnings** on the WM thread's
  `*error-output*`. The on-screen notice REQ-021 asks for is **planned**.
- **Off-thread reads.** `check-wm-thread` guards the cell and seats, not
  every accessor. The facade exports some readers (`wm-windows`,
  `wm-area`) that are racy off the WM thread. Callers must use
  `call-in-wm` (ADR-002).
- **One cell, one area.** `wm-area` is the first sized output. Contexts and
  outputs (ADR-005, IMP-003, IMP-004) will change `plan-inputs`, the cell
  lookup and the render sequence. ADR-003's revisit trigger applies.
- **Latency.** A REPL change waits for a round trip to river (ADR-002).
  REQ-023 (50 ms p95) is not yet measured.

## Hypotheses

- river always follows `pressed` with `manage_start`
  (`river-xkb-bindings-v1.xml`, cited in DEC-009). If not, a press would
  wait for the next unrelated manage sequence.
- A `manage_dirty` sent while a manage sequence is running still yields a
  later sequence, so a message posted then is not lost. Not stated in the
  protocol text read so far; `call-in-wm`'s timeout bounds the damage.
- Events river sent before it saw `stop` do no harm after `end-session`
  (SL-002 design: not verified).

## Decisions

- **Spine.** This container spec descends from PRD-001 and has no parent.
  The tech-spec shape puts a container under a context spec. orrery has
  none, and `spec validate` refuses a PRD as a tech spec's parent. The user
  chose descent (2026-12-04). A context spec can adopt this one later.
- **The cell's storage rules live here.** `src/wm/cell.lisp` is anchored
  to this spec, not the arrangement engine's, because the stored-plan
  invariant is a manage-sequence invariant.
- **Contracts that later slices must keep are requirements** (user,
  2026-12-04): WM state only on the WM thread (REQ-027), the `call-in-wm`
  contract (REQ-028), river always answered (REQ-029), contained steps
  (REQ-030), the stored plan names only live windows (REQ-031), nothing
  sent after the session ends (REQ-032), and the layer rule (REQ-033).
  The manage step order stays prose: it is the current design, and a
  slice may reorder it with reason.

Project-global decisions are in ADR-001 (language and client), ADR-002
(threads), ADR-003 (layers); slice decisions in DEC-009 (presses), DEC-014
(packages), DEC-015 (protocol reload).

## Verification

- Unit (`just test`): mailbox under concurrent posting and contained
  messages (`t/mailbox.lisp`); gate (`t/gate.lisp`); cell writers
  (`t/cell.lisp`); layer checks on fixture packages and the real tree
  (`t/layers.lisp`).
- Integration (`just integration`, headless river with foot): layouts
  reach real windows; failing handlers are skipped and the WM keeps
  managing (`t/arrangement.lisp`); senders refuse after stop, a timed-out
  `call-in-wm` never runs later, a pending call fails promptly when the WM
  stops, `refresh` racing `stop` (`t/shutdown.lisp`).
- Lint (`just lint`): zero warnings (POL-001) and no layer violations.
- Not covered: request ordering inside L2 except through headless river;
  seat arrival and removal (headless river has one seat); running with the
  debugger disabled.

## Open Questions

- **OQ-1: Session WM and crash survival** (QUE-001, PRD-001 OQ-7). When
  orrery is river's WM, does it start an embedded slynk server, and how
  does the session survive the WM thread stopping in the debugger or the
  process exiting? Settles the startup path that `start` does not cover
  today, and what replaces "stop in the debugger" when no developer is
  attached.
- **OQ-2: External interface** (QUE-002, PRD-001 OQ-6). An eval socket, or
  a command protocol (umbriel's) served by orrery? Either adds a thread
  that reaches the WM thread through `call-in-wm`, and a lifecycle this
  spec must own.

## Terms

Terms this spec adds. To be recorded in PRD-002 by revision.

| term | meaning |
|---|---|
| layer | One of L0–L5 (ADR-003). A layer is a package; code may use its own layer and those below it. |
| facade | The `orrery` package: re-exports the REPL API and has no code of its own. |
| WM thread | The one thread that owns all WM state and runs every event handler. |
| mailbox | The mutex-guarded queue of messages, the only state shared between threads. |
| message | A thunk posted to the mailbox, run in the next manage sequence. (Code says "item"; CHR-007 renames it.) |
| gate | The lock that other threads send to river through. The WM thread closes it before teardown. |
| containment point | A place that catches a failure, reports it, and lets the WM go on. |

*Manage sequence* and *render sequence* are river's terms and keep river's
meaning.
