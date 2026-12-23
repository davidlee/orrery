<!-- doctrine:section sec-1 -->
## Overview: three rules, one per kind of work

SL-051 makes each failure inside a manage sequence cost only the work that
failed. The work falls into three kinds, each with its own rule:

| kind | rule | decision |
|---|---|---|
| a *unit*: user-reachable WM mutation dispatched as one piece (a command, a press, a posted item, a call from another thread) | atomic: a unit that does not return normally leaves the WM's owned state as it was before the unit, and sends nothing it deferred | DEC-441, DEC-443, DEC-446 |
| a *contained* step: river's own input thunks, per-item loops in arrange and render, chrome cleanup, work on other threads | contained: a serious condition is stopped and reported once; what the step had already done stays | DEC-442, DEC-444, DEC-447, DEC-448 |
| an ordinary manage step | unchanged: a failure ends the sequence through `skip-event` and is logged | DEC-447 |

Terms used throughout:

- **Image**: the values of every owned slot (DEC-445) of every record
  reachable from the WM, read when a unit starts.
- **Restore**: writing an image back into the same objects.
- **Commit**: a unit's body returned normally; its image is dropped and its
  commit actions run.
- **Commit action**: an effect a unit defers to its commit (DEC-446): a window
  close, op_start, a mailbox post, a stop or exit latch.
- **Sink**: the one function every containment point reports through
  (DEC-444).

There is one atomic scope per unit and scopes do not nest (DEC-441,
amended). Code that a unit runs, including a DEFCOMMAND body and a
same-thread `call-in-wm`, joins that unit's scope. A CALL-UNIT reached
inside an open scope only calls its thunk, with no containment of its own:
its failure fails the open unit whole, as a same-thread `call-in-wm` does.
If config code catches a failed inner call and goes on, it keeps that call's
partial edit. That is a named limit, not a defect.

```mermaid
flowchart TB
  subgraph M["manage (binds the abort status)"]
    SR["settle-restore — step rule"] --> D
    subgraph D["drain: each message CALL-CONTAINED (L1)"]
      P["post-to-manage item → CALL-UNIT"]
      K["key / button press → prelude CALL-UNIT, then target CALL-UNIT"]
      C["cross-thread call-in-wm → CALL-UNIT; caller released after commit"]
      W["workspace activation → CALL-UNIT"]
      F["drag-finish → CALL-UNIT (drop / click), END-DRAG in cleanup"]
      R["other river input thunks → contained only"]
    end
    D --> AD["reap, adopt (each claim callback → CALL-UNIT), reconcile-* — step rule"]
    AD --> AP["act-on-presses: each bar press → CALL-UNIT"]
    AP --> AR["arrange: each shown cell CALL-CONTAINED, empty-plan fallback"]
    AR --> REST["settle-drags, propose-drops, send-focus, exit — step rule"]
    REST --> CL["cleanup: stop re-request; unless aborted: settle-keyboards, publish-state"]
  end
  subgraph RN["render"]
    AF["advance-folds: each cell CALL-CONTAINED"] --> DC["chrome destroys: each surface CALL-CONTAINED"]
    DC --> AC["apply-chrome: each operation CALL-CONTAINED"]
    AC --> RA["raise list: each operation CALL-CONTAINED"]
  end
```

### The unit boundaries

| unit | where its scope opens | anchor |
|---|---|---|
| a mailbox item posted by a command or config | `post-to-manage` wraps the item in CALL-UNIT before posting it | `src/session/session.lisp:264-274` |
| a key, button or wheel press | `press-work`'s thunk: the one-shot `leave-mode` prelude as one CALL-UNIT, then the target as another, run only when the prelude committed (DEC-441 item 5, DEC-054) | `src/wm/bindings.lisp:106-119,146-157` |
| a bar press | `act-on-presses`: one CALL-UNIT around each `press-chrome`; the `shiftf` that consumes the interaction stays outside, and the slot is excluded (E6), so a rollback cannot unconsume it | `src/wm/seat.lisp:498-507` |
| a cross-thread `call-in-wm` | the posted thunk: CALL-UNIT inside the claim, its outcome set from the unit's result after the commit actions ran, then the semaphore | `src/session/session.lisp:336-380` |
| a window claim's callback | `settle-adopted-claims`: one CALL-UNIT per callback, after the settled claims are removed | `src/wm/claims.lisp:132-157` |
| a drag's drop or click | `drag-finish`: CALL-UNIT around the click and drop edit; `end-drag` in an `unwind-protect` cleanup outside it (DEC-441 amendment) | `src/wm/drag.lisp:481-516` |
| a bar's workspace activation | the thunk `activation-work` returns: CALL-UNIT around `switch-to-context` | `src/wm/workspaces.lisp:118-127` |

The last row is this design's reading of "a bar press" (DEC-441): river
posts it on a bar's request, and it runs a command. It is listed for review.

Two internal posts are not units: `release-restore-hold`
(`src/session/session.lisp:276-281`) and `record-init-file-load`
(`src/session/main.lisp:41-47`) write lifecycle slots, which a command
unit does not own (DEC-445 item 3). They use the plain post, which
`post-to-manage` is built on.

Every other river-posted thunk (`drag-step`, `click-focus`, `record-press`,
`modifiers-changed`, the lock thunk, `client-minimises`, pointer position,
`retire-chrome-pointer`, `chrome-button`, `unbound-key`) is contained by the
drain but is not atomic. It keeps its ordered steps (DEC-441 amendment, cut
S2).

A scope opens only on the WM thread. `call-in-wm-if-running` and
`define-shell-commands` keep their any-thread promise: off the WM thread no
scope is open, and deferred effects run at once.

<!-- doctrine:section sec-2 -->
## The atomic scope

The L2 function CALL-ATOMICALLY (THUNK) is the atomic scope (DEC-443). It
opens one scope, or joins the scope already open on this thread.

```
CALL-ATOMICALLY thunk                         ; src/wm/scope.lisp
  scope open on this thread? → join it: (funcall thunk)
  image ← (wm-image *wm*)                     ; read only: pointer copies
  scope ← (image, commit actions '(), owned globals '())
  without-interrupts
    let *scope* ← scope                       ; the model phase
      unwind-protect
          with-local-interrupts
            values ← (multiple-value-list (funcall thunk))
          committed ← t                       ; still without interrupts
        cleanup: unless committed → (restore-image image)
                                    restore signals → fatal exit (below)
    ;; the effect phase: *scope* is no longer bound; still without interrupts
    dolist action in (reverse commit actions) ; registration order
      (call-contained label
        (lambda () (with-local-interrupts (funcall action)))
        :kind :effect)
    (call-contained "draining interrupts at a commit"
      (lambda () (with-local-interrupts nil)) :kind :effect)
  (values-list values)
```

The model phase and the effect phase are separate:

- **The scope ends at the commit.** The binding of `*scope*` is left before
  the first commit action runs. An action that defers another effect, or the
  failed op_start's `end-drag`, therefore runs with no scope open:
  `at-commit` calls it at once, and nothing is appended to the list being
  run.
- **A committed unit stays committed.** Interrupts stay disabled from the
  commit through the effect phase; each action alone runs with interrupts
  enabled, inside its own CALL-CONTAINED. A serious condition in an action,
  an interrupt included, is logged with kind `:effect` and the next action
  still runs. A pending interrupt cannot be delivered between the commit
  and an action's handler. A last contained step only enables interrupts,
  so one pending since the commit is reported as an `:effect` failure
  there. CALL-ATOMICALLY returns the body's values, so the unit's caller
  sees the committed outcome. One exception: an interrupt arriving after
  that last step, before WITHOUT-INTERRUPTS exits, is delivered at the exit
  and reports the committed unit failed (sec-12).

- **Rollback does not depend on the condition's type.** Any non-local exit
  (a condition caught further out, a throw, a restart, `call-unwound`) runs
  the restore before the exit goes on (DEC-441 item 1).
- **All multiple values are kept** (DEC-443 item 4).
- **Interrupts.** The body is interruptible. The restore, and the step from
  the body's return to `committed`, run with interrupts disabled, the pattern
  of `src/session/main.lisp:171-179`.
- **The restore only writes.** The image is prepared on entry, so the
  restore allocates as little as possible and calls no user code, sends
  nothing, calls no ordinary mutator and reports nothing until it is done
  (DEC-443 item 3).
- **Identity is kept.** Values go back into the same objects, so every
  reference held elsewhere (trees, histories, caches) stays valid. A record
  made inside the unit becomes unreachable when the lists are restored, and
  its ids stay issued (DEC-085). A record dropped inside the unit comes back
  with its old slots.

### Owned slots: one L2 macro per type

`define-owned-slots` (TYPE &key OWNED EXCLUDED) generates TYPE's image
function (a simple vector of the owned slots' values) and its restore
function (writes them back through the slot accessors), and records the
classification for the coverage check. EXCLUDED is a list of (SLOT REASON),
each REASON one of DEC-445's tags E1..E7. There is no generic MOP loop: the
macro never names a read-only slot or the minter. A read-only slot is in
neither list and is never imaged. One is written: window id, set once by
INSTALL-RESTORE on a window not yet adopted, in a manage step outside every
unit (lifecycle, sec-3's dash tag).

Each declaration sits beside its type's definition, so a new slot is
classified where it is added:

| type | defined at |
|---|---|
| `wm` (class) | `src/wm/wm.lisp:115` |
| `window` | `src/wm/wm.lisp:6` |
| `cell` | `src/wm/cell.lisp:80` |
| `seat` | `src/wm/seat.lisp:10` |
| `context` | `src/wm/context.lisp:33` |
| `window-claim` | `src/wm/claims.lisp:10` |

`wm-image` walks from the WM: its own owned slots, each context and its
cell, each seat, each window of `wm-windows`, each window claim. It gathers
every image into one vector of (object . values) pairs.
`restore-image` writes them back in order, then restores the owned globals
(see "What a unit owns").

**Coverage check** (DEC-443 item 6). One unit test lists every slot of each
participating type through the MOP and fails on a slot that is neither owned
nor excluded with a reason. The MOP is used in the test only, not in the
shipped code.

### A failed restore ends the WM thread

A restore that signals leaves state no one can trust (DEC-443, amended):

1. The cleanup's handler sets the **abort status**, a special that MANAGE
   binds to NIL for its own extent.
2. It reports the failure through the sink, contained.
3. It calls `sb-thread:abort-thread`, the exit that `end-wm-thread`
   (`src/session/skipping.lisp:64-72`) already uses. River's init starts a
   fresh orrery, which restores from the last saved state.

The thread's unwind runs the cleanups already on the stack. A waiting
cross-thread caller is released by `call-in-wm`'s own `unwind-protect` with
`call-unwound`. MANAGE's cleanup (`src/wm/wm.lisp:470-474`) checks the abort
status. When it is set, the cleanup skips SETTLE-KEYBOARDS and PUBLISH-STATE,
so no subscriber sees the partly restored state, and the saver
(`src/session/saver.lisp:21-28`) does not either. No other boundary checks
the status, and it is not stored in any slot.

Every scope opens inside MANAGE, since every unit runs in the drain or in a
manage step, so the abort status is always bound when a scope opens.

<!-- doctrine:section sec-3 -->
## What a unit owns

A slot is classed by what it means, not by who writes it (DEC-445).
**Owned** is what orrery decided about the session. Every owned value is an
immutable value or a list replaced whole, so its image is one pointer.

| type | owned slots |
|---|---|
| cell | tree, floating, plan, camera, hint |
| context | ordinal, name, new-window-policy, visited-p, floats-shown-p, style-changes, extension-record |
| wm | contexts, overlays, current-pad, pad-shown-p, pad-summoner, window-claims, copied-windows, copied-context-id, tile-drag-since-render-p |
| seat | keymap, gesture, %focus-history, %active-cell, %selection, drag, pressed-modifiers, clicks |
| window | attributes, remembered-box |
| window-claim | window |

Every other slot of these types is **excluded**, with one reason:

| tag | reason | examples |
|---|---|---|
| E1 | identity or protocol object | ids, proxies, nodes |
| E2 | a fact river reported | window geometry, title, app-id, closed-p, client requests; outputs; seat removed-p, pointer-position, modifiers, known, layer-focus, keyboard-window, chrome-buttons; locked-p, river-locked-p, finished-p |
| E3 | a projection of owned state onto river that a later step derives again | sent-focus, requested-focus, sent-cursor-theme, watched, eating-p, informed-zoom, proposed-p, seat bindings, workspace-group, layer outputs, chrome, unmapped, rendered-layers, drawn-strips, drawn-folds |
| E4 | a memo cache checked by EQ | cell shown, context derived-style |
| E5 | monotonic issuance | the minter (DEC-085) |
| E6 | consumed input | seat shell-interaction, interaction-instant, chrome-press |
| E7 | machinery with its own lifecycle, not rolled back | mailbox, gate, thread, handoffs, published-state, state-subscribers, the SL-049 stop machinery, the exit latch |
| — | lifecycle, excluded for command units (DEC-445 item 3) | wm-windows, wm-seats, window new-p, pending-restore, restored-p, held-p, quiet-adoption-p, config-loaded |

The invariant behind the exclusions: a unit may write an excluded slot only
if the value is river's truth, is derived again by a later step, only grows,
or records consumed input, or it is machinery (E7) with a lifecycle of its
own. The one E7 slot a unit writes today is `wm-state-subscribers`: a socket
subscription is a cross-thread `call-in-wm` that runs ADD-STATE-SUBSCRIBER
(`src/session/control.lisp:362-389`, `src/wm/restore.lisp:340-351`). A
rollback leaves the subscriber registered; its own lifecycle cleans up, as
now: SUBSCRIBE closes the queue when the hand-over fails, and the next
publish removes a subscriber whose queue is closed (RV-289 F-4). The
lifecycle rows get the dash tag; the coverage check accepts it as a reason.

The record types reached only through excluded slots (output,
workspace-group, chrome surfaces) are not imaged, so they do not take part
in the coverage check.

### Two owned globals

Two supported running APIs write globals, and a unit owns them (DEC-445
item 4):

- SET-STYLE's `*style*` (`src/commands/commands.lisp:759-769`).
- UPDATE-KEYMAP's keymap symbol value and its `*keymap-names*` entry
  (`src/session/keymaps.lisp:12-21`).

Before its write, each writer calls `own-global` (SYMBOL). Inside an open
scope, this records the symbol's *global* value
(`sb-ext:symbol-global-value`) the first time the scope sees that symbol. It
also records that the symbol was unbound, if it was, so a rollback undoes a
name's first registration. With no scope open, `own-global` does nothing.
The restore writes the recorded global values back, or makes the symbol
unbound again. Recording the global value, not the current one, keeps a
rollback from writing a temporary dynamic binding into the session: if
config LET-binds `*style*` and a SET-STYLE inside that binding fails, the
setter wrote only the binding, the global value is unchanged, and restoring
it changes nothing (RV-289 F-2). This is the one undo-on-write in the design,
and it stays flat: one record list per scope.

### External effects that are not restored

These are named limits, not defects: a direct SETF of a setting; DEFUN or a
redefinition; config loading; writes from other threads; rule traits;
`*pads*`; `*command-table*`; a process SPAWN has launched.

<!-- doctrine:section sec-4 -->
## Containment: one primitive and three handler classes

### The primitive, in two layers

**L1 CALL-CONTAINED** (WHAT THUNK &key ON-FAILURE (KIND :contained)) is the
one containment handler (DEC-444 item 1). It replaces the old
`call-contained` (`src/model/mailbox.lisp:20-25`) and `call-guarded`
(`src/wm/restore.lisp:8-15`), and moves to a new L1 file
`src/model/contain.lisp`. RUN-CONTAINED stays, as its loop.

```
CALL-CONTAINED what thunk
  handler-bind SERIOUS-CONDITION:
      frames ← (unless STORAGE-CONDITION (frame-names))   ; before unwinding
      exit to the block with the condition                ; the unwind runs any restore
  normal return → thunk's values
  on exit → report once to the sink (KIND, WHAT, condition, frames)
          → (funcall on-failure condition), or NIL
```

The report happens after the unwind, so a unit's restore is done before
anything is reported (DEC-444 item 2). ON-FAILURE exists for `call-in-wm`,
which turns the condition into the caller's outcome. A STORAGE-CONDITION's
handler does no work on the exhausted stack: it takes no frames and exits
at once.

**L2 CALL-UNIT** (WHAT THUNK &rest KEYS) is CALL-CONTAINED around
CALL-ATOMICALLY: the unit of DEC-441. Work with no WM state, on other threads
(subscribers, the ticker) or in render, uses CALL-CONTAINED alone.

### What a containment point stops (DEC-442)

A containment point stops every SERIOUS-CONDITION: stack and heap
exhaustion (STORAGE-CONDITIONs), `sb-sys:interactive-interrupt` and
`sb-ext:timeout` included (research.md § Probe). Rollback releases the
failed unit's work, which gives a storage condition its best chance of
recovery. Containing an interrupt is the user's escape from a looping
command. Recovery from a signalled heap exhaustion is best effort. A
developer at the REPL loses the debugger for an interrupt inside a unit, as
for an ERROR today.

### Every handler in src/, classed

Three classes (DEC-442): **containment** (stops a failure of a piece of
work, SERIOUS-CONDITION, through the primitive); **judging** (concludes
something about its input, and keeps a type that excludes interrupt and
timeout); **preview** (keeps its own policy). This design adds two classes
for handlers that are not about WM work: **report guard** (stops a fault in
the act of reporting, so a report never becomes the fault it reports) and
**I/O and API** (named conditions of an external resource, or an outcome
mapped for a caller; these are judging in DEC-442's sense, and are
unchanged).

| site | today | class | after |
|---|---|---|---|
| `model/mailbox.lisp:20` `call-contained` | ERROR, warns | containment | becomes the L1 primitive in `model/contain.lisp` |
| `model/mailbox.lisp:58` drain, per message | via `call-contained` | containment | CALL-CONTAINED; a serious condition costs only its message |
| `wm/restore.lisp:8` `call-guarded` | SERIOUS, type on stderr | containment | removed; every caller moves to CALL-CONTAINED |
| `wm/bindings.lisp:116` `press-work` | ERROR, warns | containment | prelude CALL-UNIT, then target CALL-UNIT |
| `session/session.lisp:359` `call-in-wm` capture | SERIOUS | containment | CALL-UNIT with ON-FAILURE giving `(:error . c)` |
| `wm/claims.lisp:154` claim callback | `call-guarded` | containment | CALL-UNIT |
| `wm/chrome.lisp:412` `apply-chrome` | ERROR, warns | containment | CALL-CONTAINED per operation |
| `wm/bindings.lisp:206` `cancel-eating`, `wm/wm.lisp:406` `leave-for-stop` | `run-contained` | containment | RUN-CONTAINED (now SERIOUS) |
| `wm/wm.lisp:448,472` drain's request, stop's re-request | `call-guarded` | containment | CALL-CONTAINED |
| `wm/restore.lisp:283` greeting a restored window | `call-guarded` | containment | CALL-CONTAINED |
| `wm/restore.lisp:349,478,487` publish and subscribers | `call-guarded` | containment | CALL-CONTAINED |
| `session/ticker.lisp:28,34,36` | `call-guarded` | containment | CALL-CONTAINED |
| `session/subscribers.lisp:93-118` | `call-guarded` | containment | CALL-CONTAINED |
| `session/main.lisp:12` `call-reporting-failure` | SERIOUS, prints text | containment (startup) | replaced by CALL-CONTAINED; same contract: values, or NIL after a report |
| `wm/cell.lisp:291` `evaluate-cell` | ERROR, empty plan | containment | removed: evaluation propagates; the fallback moves to arrange and advance-folds ("Manage steps") |
| `wm/claims.lisp:112` claim predicate | `call-guarded` | judging | ERROR only, reported to the sink, counts as no match |
| `wm/restore.lisp:304` `settle-restore` | `restart-state-fault` | judging | unchanged; its report moves from `report-guarded` (removed) to the sink |
| `session/restart-state.lisp:96,136-139,180` reads | named, `restart-state-fault` | judging | unchanged |
| `model/restart-state.lisp:203,525`, `model/attributes.lisp:122`, `model/style.lisp:179,231`, `model/plan.lisp:298` | ERROR or TYPE-ERROR over parsed input | judging | unchanged |
| `model/drop.lisp:380` `hint-box` | ERROR, NIL | preview | unchanged |
| `wm/restore.lisp:21` `say-guarded`, `session/restart-state.lisp:159` | SERIOUS, silent | report guard | unchanged; they still write the restore's notes |
| `session/skipping.lisp:51,70` hook and `end-wm-thread` | SERIOUS / ignore-errors | report guard | unchanged in shape; the hook renders with the shared renderer |
| `session/control.lisp:330` internal reply | SERIOUS, silent | report guard | unchanged |
| `session/control.lisp:44` `reply-from-wm` | `(or call-unwound error)` → failed | API | `(or call-unwound serious-condition)` → failed, text from the renderer |
| `session/session.lisp:320` stop, `:385` `call-in-wm-if-running` | named | API | unchanged |
| `model/control.lisp:349` `perform-call` | collects warnings | API | unchanged |
| `session/control.lisp` sockets and files (140-209, 283, 294, 426, 453, 584-605), `session/subscribers.lisp:35` | named I/O conditions | I/O | unchanged |
| ignore-errors on close, shutdown or unlink (`control.lisp:442-526,604`, `restart-state.lisp:260-263`, `subscribers.lisp:143`) | ERROR | I/O | unchanged |
| `session/restart-state.lisp:79,213`, `session/saver.lisp:62,101` | SERIOUS, report via `report-restart-state` | containment, SPEC-004's own reporter | unchanged |
| `session/session.lisp:238`, `session/main.lisp:73` | handler-bind that declines | observer (stops nothing) | unchanged |

No handler is replaced wholesale by a broad SERIOUS-CONDITION catcher.

<!-- doctrine:section sec-5 -->
## Reports and the error log

A failure is reported once, by the containment point that stopped it, after
any restore (DEC-444 item 2).

### The sink

`*report-contained*` is an L1 special in `src/model/contain.lisp`. Its value
is a function of (KIND WHAT CONDITION FRAMES):

- The session sets its **global value** (not a dynamic binding) at start,
  and resets it at stop, so every session thread reports through it.
- With no session, the default writes one stderr line, guarded as
  `say-guarded` (`src/wm/restore.lisp:17-24`) guards its line.
- The session's sink logs an entry in `*error-log*` and writes one stderr
  line.
- The sink is called inside a report guard. A sink that fails is silent.

L1 holds only the variable and its default, and knows nothing of the session
above it. This is the ADR-003 note DEC-449 asks for: the diagnostic sink is a
callback set from above, so there is no compile-time dependency upward.

### Rendering

`condition-report` (CONDITION), in L1, renders a report string once
(DEC-444 item 4, amended):

- `princ-to-string` with `*print-length*`, `*print-level*` and
  `*print-circle*` bound, and `*print-readably*` NIL, inside its own report
  guard. Newlines are collapsed and the length is capped.
- If rendering signals, the report is the condition's type with the step
  label.
- A STORAGE-CONDITION is reported by type only.

A custom `:report` or PRINT-OBJECT is trusted extension code. It is
documented as such, and runs only after the restore. There is no safe-data
renderer and no allow-list of format directives (cut S4). The `skip-event`
hook, `reply-from-wm`'s failed reply and the sink all use `condition-report`.

### Frames

The backtrace is frame names only, through `sb-debug:map-backtrace` over
`sb-di:debug-fun-name`, at most 40, inside its own guard. It is taken in the
HANDLER-BIND before unwinding, and not for a STORAGE-CONDITION (DEC-444
item 5). The skip hook moves from `print-backtrace` to the same function.

### Error-log entries

The log keeps its API (SPEC-005 facade): SKIPPED-ERROR-CONDITION still
returns the condition object. Each entry gains two immutable slots (DEC-444
item 6):

| slot | value |
|---|---|
| REPORT | the string `condition-report` made when the failure happened |
| KIND | `:skipped` (the skip hook), `:contained` (a containment point), `:effect` (a commit action that failed after commit) |

The `skipped-errors` query (`src/commands/queries.lisp:345-354`) carries
REPORT in its condition field, so no report code runs when the query is
read, and gains a `kind` field. The accessors SKIPPED-ERROR-REPORT and
SKIPPED-ERROR-KIND are exported beside the existing three, in
`orrery.session` and the facade.

### Cross-thread calls

A failed cross-thread `call-in-wm` message is logged once, on the WM side.
The condition signalled again in the caller, or the socket's failed reply,
is the call's outcome, not a second report. `reply-from-wm` answers `failed`
for any serious condition, not only an ERROR. Refusals stay refusals.

<!-- doctrine:section sec-6 -->
## Effects across the commit

What river has been sent cannot be taken back (DEC-446, amended). A unit
therefore defers the void requests, posts and latches it can reach to its
commit. A committed unit sends them in order. A failed unit sends nothing.

### Commit actions

`at-commit` (WHAT ACTION), in L2, pushes ACTION onto the open scope's one
flat list. With no scope open, it calls ACTION at once. After the commit,
CALL-ATOMICALLY runs the actions in registration order, each under
CALL-CONTAINED with kind `:effect`. They run before the next message and
the later manage steps. A failed action is logged once and is not rolled
back. A waiting `call-in-wm` caller is released after the actions have run,
and it sees the committed outcome (DEC-446 item 5 withdrawn).

| effect | site | after |
|---|---|---|
| `river-window-v1-close` | `request-close`, `src/wm/seat.lisp:747-750` | `at-commit` |
| `river-seat-v1-op-start-pointer` | `install-drag`, `src/wm/drag.lisp:223` | `at-commit`, with the failure disposition below |
| a mailbox post | `post-to-manage`, `src/session/session.lisp:264-274` | `at-commit` for the post and its manage request |
| END-SESSION's `:requested` latch | `src/wm/wm.lisp:386-391` | `at-commit` |
| REQUEST-EXIT's latch | `src/wm/wm.lisp:495-498` | `at-commit` |
| `manage_dirty` | `send-manage-dirty` | at once: an idempotent wake |
| op_end | `end-drag`, `src/wm/drag.lisp:457-463` | at once: `end-drag` runs outside every unit |

Order holds because each effect is deferred at its own site. It does not
rely on any assumption about flushing: SEND flushes on every call
(`src/session/session.lisp:247-253`).

The two latches stay excluded machinery (E7). Deferring their writes keeps a
failed STOP or `exit-session` from ending the session. A drain message's
actions run before manage's second LEAVE-IF-REQUESTED, so SL-049's
two-sequence stop is unchanged.

No unit makes a constructor request (research/raw/request-sites.md). A
constructor request added inside a unit later must be owned by a registry
that reaps it, or be deferred (DEC-446 item 7).

### SPAWN stays immediate

SPAWN (`src/session/session.lisp:397-401`) is an irreversible external
effect, and its process-info is a result the caller may use. A rollback
undoes WM state and accepts the launched process. LAUNCH-INTO-PAD keeps its
semantics (DEC-287): the user's spawn callback runs inside the unit, and a
failed launch's claim is removed at once by its own `unwind-protect` and by
the rollback, so the next show launches again.

### Drag dispositions

- **A drag's release.** `drag-finish` runs its click and drop edit as one
  unit. `end-drag` runs in an `unwind-protect` cleanup outside that unit, so
  a config rule that fails on release (`put-dropped` → `insert-beside`,
  `src/model/drop.lisp:285-303`) rolls back the drop and still releases the
  pointer. `end-drag` sets the seat's drag to `:ending` after the restore,
  and sends op_end at once.
- **A failed op_start.** The op_start commit action handles its own
  failure: it retires the local drag (the seat's drag becomes `:ending`, its
  chrome press NIL) and sends a best-effort op_end. River ignores an op_end
  when no operation runs, so this is safe either way. There is no owed-op_end
  slot and no retry state.
- **A failed command that starts a drag** is rolled back entirely, and its
  op_start is never sent.
- `end-drag` is never called inside a unit: today's callers are `drag-step`
  (a contained thunk), `settle-drags` (a manage step) and `drag-finish`'s
  cleanup. A later caller inside a unit would send op_end before a possible
  rollback; `end-drag`'s docstring states the rule.

Residual: a failed op_end send can strand the pointer until a restart.

<!-- doctrine:section sec-7 -->
## Manage steps and plan evaluation

### Steps keep their rule (DEC-447)

No new step-level containment. Outside the units, a failure in any manage
step ends the sequence through `skip-event` and is logged, as SPEC-001
allows today. Per-item containment is added only where an item loop exists
and the slice names it: arranged cells, folded plans and chrome (next
section).

Residual, for the acceptance brief: a persistent fault in a non-message step
skips the rest of every sequence, and is logged each time. Step-level
containment (each state-only step an atomic unit, with its own lifecycle
ownership and preconditions) is offered as a follow-up backlog item.

### Plan evaluation propagates (DEC-442)

EVALUATE-CELL (`src/wm/cell.lisp:287-295`) loses its ERROR handler. An empty
plan because a cell has no area stays normal. Its shared callers then
propagate a failure:

- FRESH-PLAN and DISPLAY-PLAN (`src/wm/wm.lisp:753-770`), and through them
  `install-drag`, `lift-box`, `leaving-box` and the `commands.lisp` callers.
  A command's failed evaluation reaches its unit and rolls the command back.
  It no longer goes on with an empty plan, under which `install-drag` could
  pass its zoom check and send op_start.
- Outside a unit, evaluation is reached by manage steps, which keep the
  step rule, and by the arrange and fold loops, which fall back per cell
  (below). A bar's drag (`press-chrome` → `press-bar-region` → `grab-bar` →
  `install-drag`) runs inside the bar press's unit and rolls back with it.
  `drag-step` reads the drag's stored plan and evaluates nothing. The plan
  audits every other caller of FRESH-PLAN and DISPLAY-PLAN (RV-289 F-5).

The fallback moves to the two loops that show plans:

| loop | per item | fallback |
|---|---|---|
| ARRANGE (`src/wm/wm.lisp:780-786`) | each shown cell: CALL-CONTAINED around SHOWN-PLAN-INPUTS and REPLAN | store the empty plan, even when gathering failed before REPLAN ran; the committed camera is kept, as REPLAN keeps it now (`src/wm/cell.lisp:297-310`) |
| ADVANCE-FOLDS (`src/wm/wm.lisp:1024-1042`) | each cell: CALL-CONTAINED around the input and CALL-WITH-FOLDS | an entry at rest on the cell's stored plan, with no folds; never the older one |

REQ-031 holds: arrange still stores, for every shown cell, a plan that names
only live windows.

<!-- doctrine:section sec-8 -->
## Chrome cleanup

A chrome surface that fails to destroy keeps what it has not released and
stays listed. Every other surface is still destroyed (DEC-448).

```
render ─ destroy-unmapped-chrome ─┐
reap  ─ destroy-window-chrome  ───┼─► destroy-listed-chrome (wm, pick)
teardown ─ destroy-all-chrome  ───┘     for s in (remove-if-not pick unmapped)   ; a fixed snapshot
                                          CALL-CONTAINED:
                                            destroy-chrome-surface s
                                            unmapped ← (remove s unmapped)        ; only on normal return
```

1. **Transfer first.** DESTROY-WINDOW-CHROME (`src/wm/chrome.lisp:211-225`)
   first moves the closed window's live strips from WM-CHROME onto
   WM-UNMAPPED, without unmapping them. The list cell is allocated before the
   live entry is removed, and the two writes run without interrupts, so a
   strip is never in neither place. DESTROY-ALL-CHROME (`chrome.lisp:227-233`)
   moves every live surface the same way.
2. **One shared loop.** The three callers share one loop over a picked
   subset of a fixed snapshot of WM-UNMAPPED, each surface its own L1
   CALL-CONTAINED. A surface is removed from the list only after its destroy
   returns. A failed surface keeps its remaining handles for the next render
   or teardown, and is not retried in the same pass. DESTROY-UNMAPPED-CHROME
   (`chrome.lisp:201-203`) no longer empties the list with `shiftf` first.
   CALL-UNIT is not used here: its rollback would put cleared handle slots
   back and release them twice.
3. **At most once per handle.** RELEASING (`chrome.lisp:25-29`) stays as it
   is. DESTROY-CHROME-SURFACE (`chrome.lisp:187-199`) keeps the current
   buffer in its slot until FREE-BUFFER returns, as FREE-RETIRED
   (`chrome.lisp:180-185`) does. The order stays node, role, viewport,
   wl_surface, buffers. A surface's releases stop at its first failure.
4. **Each raise on its own.** Render's raise list (`src/wm/wm.lisp:1095-1096`,
   SEND-RAISE-OPERATION at `wm.lisp:846-852`, the former RAISE-TAB-BARS):
   one CALL-CONTAINED per operation, `:top` included. APPLY-CHROME's
   handler (`chrome.lisp:407-418`) becomes CALL-CONTAINED. Render's
   SEND-OPERATIONS keeps the ordinary step rule.
5. **No bound on retries.** The invariant is retained ownership, and never
   repeating an attempted handle. A persistent fault before a slot is
   cleared may fail, and be reported, on every render.

Out of scope: reap's window and node destroys (`src/wm/wm.lisp:543-545`);
teardown's containment as such, which only shares the loop; RSK-006's create
and draw cleanup, which stays open.

<!-- doctrine:section sec-9 -->
## Code impact

New files:

| file | layer | holds |
|---|---|---|
| `src/model/contain.lisp` | L1 | CALL-CONTAINED, RUN-CONTAINED (moved from `mailbox.lisp`), `*report-contained*` and its default, `condition-report`, `frame-names` |
| `src/wm/scope.lisp` | L2 | `define-owned-slots`, CALL-ATOMICALLY, CALL-UNIT, `at-commit`, `own-global`, `wm-image`, `restore-image`, the abort status |

Changed files:

| file | change |
|---|---|
| `orrery.asd` | `contain` before `mailbox` in the model module; `scope` before `cell` in the wm module; the new test files |
| `src/packages.lisp` | export the new names; drop `call-guarded` and `report-guarded`; export SKIPPED-ERROR-REPORT and SKIPPED-ERROR-KIND from `orrery.session` and the facade |
| `src/model/mailbox.lisp` | the old CALL-CONTAINED and RUN-CONTAINED move out; DRAIN contains each message with the new one; its docstring loses the ERROR-only clause |
| `src/wm/restore.lisp` | CALL-GUARDED and REPORT-GUARDED removed; callers moved to CALL-CONTAINED; `settle-restore` reports to the sink |
| `src/wm/wm.lisp` | owned slots of `wm` and `window`; MANAGE binds and checks the abort status; ARRANGE per-cell fallback; ADVANCE-FOLDS per-cell fallback; render's raise loop per operation; END-SESSION and REQUEST-EXIT latches through `at-commit` |
| `src/wm/cell.lisp` | owned slots; EVALUATE-CELL without its handler |
| `src/wm/context.lisp` | owned slots |
| `src/wm/seat.lisp` | owned slots; REQUEST-CLOSE through `at-commit`; ACT-ON-PRESSES one CALL-UNIT per press |
| `src/wm/claims.lisp` | owned slots; the predicate a judging handler; each callback a CALL-UNIT |
| `src/wm/bindings.lisp` | PRESS-WORK: prelude unit, then target unit; RUN-TARGET split at its one-shot leave |
| `src/wm/drag.lisp` | INSTALL-DRAG's op_start through `at-commit`, with its failure disposition; DRAG-FINISH a unit with END-DRAG in its cleanup |
| `src/wm/chrome.lisp` | the transfer; one shared destroy loop; DESTROY-CHROME-SURFACE keeps the buffer until FREE-BUFFER returns; APPLY-CHROME through CALL-CONTAINED |
| `src/wm/workspaces.lisp` | ACTIVATION-WORK's thunk a CALL-UNIT |
| `src/session/session.lisp` | CALL-IN-WM's thunk a CALL-UNIT; POST-TO-MANAGE posts a unit through `at-commit`, over a plain internal post that the two lifecycle posts use; START sets the sink, teardown resets it |
| `src/session/skipping.lisp` | entries gain REPORT and KIND; the hook uses `condition-report` and `frame-names`; the session's sink |
| `src/session/main.lisp` | CALL-REPORTING-FAILURE replaced by CALL-CONTAINED; `record-init-file-load` uses the plain post |
| `src/session/control.lisp` | REPLY-FROM-WM: any serious condition is `failed`, rendered by `condition-report` |
| `src/session/ticker.lisp`, `src/session/subscribers.lisp` | CALL-GUARDED → CALL-CONTAINED |
| `src/session/keymaps.lisp` | UPDATE-KEYMAP calls `own-global` before its writes |
| `src/commands/commands.lisp` | SET-STYLE's update calls `own-global` |
| `src/commands/queries.lisp` | `skipped-errors`: condition from REPORT; a `kind` field |

Tests (see Verification): `t/fixtures/faults.lisp` (new),
`t/fixtures/requests.lisp`, `t/tree-literal.lisp` (CALL-WITH-DEFINITIONS
moves out), `t/restore.lisp`, `t/mailbox.lisp`, `t/skipping.lisp`,
`t/chrome-applier.lisp`, `t/scope.lisp` (new),
`t/fixtures/config-homes/overflow/orrery/init.lisp`.

Witness migrations, declared design-target in the selector registry
(RV-298 F-7): the tests notes.md § Plan-time inventory lists, PHASE-05's
oracle and its fixtures (`t/fixtures/oracle.lisp` and
`t/fixtures/workspaces.lisp`, new), and the helpers PHASE-06 and the audit
fixes moved into `t/fixtures/`.

Unchanged on purpose: DEFCOMMAND and the command table (no savepoint, cut
S1); river's input thunks other than `drag-finish` and workspace activation;
the restart-state and saver handlers (SPEC-004); the control socket's I/O
handlers.

<!-- doctrine:section sec-10 -->
## Verification

Each settled decision gets a test that would fail if the decision were not
implemented. Tests are judged by behaviour (STD-002), at the lowest level
that can show it (STD-005), wait on events (STD-004), and share helpers
through `t/fixtures/` (STD-003). DEC-450 as amended governs this section.

### The fault fixture

`t/fixtures/faults.lisp`: nth-call injection of a named internal step,
before or after that step runs. It is built on CALL-WITH-DEFINITIONS, which
moves from `t/tree-literal.lisp:127-140` to the fixtures and learns to wrap
the old definition. It is not a second restoration mechanism, and there is no
fault hook in the shipped image. Each trial:

- starts from a fresh fixture;
- records that the fault fired exactly once;
- observes that the edits made before the fault were really made before the
  rollback;
- has a positive control: the same fixture without the fault, showing that
  the asserted outcome changes.

### The oracle

Each command row has independent behaviour readers, chosen for that
command's writes: both seats' resolved focus and history membership, a fresh
plan's geometry under the style, a real key lookup and bind reconciliation,
a hint's next insertion, a remembered float, a clipboard paste, a claim
retry. Subscriber publication is read too. The oracle is never the last
published snapshot alone (STATE-SNAPSHOT, `src/wm/restore.lisp:425-469`,
omits the secondary seat, selection, plan, hint, clipboard, claims and
style), and never an image or equality of images.

Command rows: `detach-from-context` (IMP-099,
`src/wm/membership.lisp:327`); SL-018's container move (RV-078 F-3); a
context switch; a keymap edit and a style edit through CALL-IN-WM.

### Targeted rows

| # | row | falsifies |
|---|---|---|
| 1 | a real key binding that signals: the one-shot leave is committed, the failure is reported once, the next press is healthy | DEC-441 prelude, DEC-444 |
| 2 | cross-thread CALL-IN-WM, error and success: the waiting caller is not released before the commit and its actions (semaphores, STD-004); multiple values come back | DEC-441, DEC-443 item 4 |
| 3 | a unit that binds a key or sets the style, then fails: the globals are restored, a first registration included; the same inside a config LET-binding of `*style*` or a keymap variable leaves the global value as it was, seen at the next sequence by style and key lookup | DEC-445 item 4, RV-289 F-2 |
| 4 | a non-local exit (throw, restart) rolls back; an interrupt and a timeout are contained and roll back | DEC-441 item 1, DEC-442 |
| 5 | a failed restore ends the WM thread, and no publish reaches the saver | DEC-443 amendment |
| 6 | an ordinary TYPE-ERROR's report; a report whose printing fails falls back to the type; a sink that fails; the query reads the stored report; exactly one log entry | DEC-444 |
| 7 | a real socket call that fails with a non-ERROR serious condition answers `failed` | DEC-444 item 2 |
| 8 | a commit action that fails is logged once with kind `:effect`, and the next action still runs; an interrupt raised at the first action's entry, and one inside an action, are each logged as `:effect` and the later actions still run; in both, the caller sees the committed outcome | DEC-446 amendment, RV-289 F-1 |
| 9 | a config rule that signals during a drop: op_end is sent, and the drop's cells are as before | DEC-441 amendment |
| 10 | a failed op_start retires the drag and sends op_end; a later drag starts normally | DEC-446 amendment |
| 11 | a failed unit sends no deferred request: the request fixture records whether a scope is open at each call; no close, op_start or post is recorded while a scope is open, and commit actions run with no scope open (an action that defers runs at once) | DEC-446 item 8, RV-289 F-1 |
| 12 | a mailbox post from another thread during a unit that rolls back survives | DEC-445 E7 |
| 13 | a river input thunk that is not a unit (e.g. `drag-step`) signals: the failure costs only its message, it is reported once, and the later messages and the rest of the sequence run; no convergence is claimed for it (drag release is row 9) | DEC-441 cut S2, RV-289 F-5 |
| 14 | chrome: a failure inside FREE-BUFFER after the wl_buffer release; the retained buffer's pool, mapping and fd are finished later; no live or raiseable orphan; a closed window's live strip moves to WM-UNMAPPED and is never in neither place; one failing raise does not stop the next | DEC-448 |
| 15 | IMP-040: a destroy that signals for one surface; the others are destroyed, the failing one stays on WM-UNMAPPED, and a later render finishes it without a second release (extends `t/chrome-applier.lisp:980-1015`) | DEC-448 |
| 16 | arrange: a rule that fails stores the empty plan and keeps the camera; send-focus runs; advance-folds gives an entry at rest on the cell's stored plan | DEC-447 |
| 17 | coverage: every slot of every participating type is owned or excluded with a reason | DEC-443 item 6 |

### ISS-009

Same-sequence continuation is proven at unit level with a real stack
overflow. `t/restore.lisp:42-62` (`an-item-after-one-that-unwinds-still-runs`)
and the release-behind-overflow case at `t/restore.lisp:2602` change
expectation (red first): one MANAGE-RECORDED in which all three messages
run, arrange and focus send real changes (not no-op fixtures), and nothing
is stranded. The same holds for a non-ERROR SERIOUS-CONDITION and for
`sb-sys:interactive-interrupt`.

The river overflow test keeps one purpose, real session integration: the
real SBCL and its hook survive, and one CALL-IN-WM answers. The retry loop
in `t/fixtures/config-homes/overflow/orrery/init.lisp:21-27` is dropped. The
river test claims no same-sequence continuation.

### Fixture changes

- QUIET-P (`t/fixtures/requests.lisp:188`) also checks the sink, which the
  fixture records as `(:contained label condition-type)` in the call list.
  Every "nothing was sent" assertion pairs with QUIET-P or a named report
  count (`mem.test.a-manage-sequence-swallows-what-escapes`).
- `*manage-requests*` gains `:close`, the deferred-close witness. Existing
  consumers keep their call shape; scope and order are recorded separately.
- The CALL-IN-WM helper (`t/shutdown.lisp`) and the stack helpers
  (`t/restore.lisp`, `t/fixtures/stack.lisp`) are reused, and move to
  `t/fixtures/` where a second file needs them.

### Cost

The plan records the measured cost of one unit's image and of a rollback,
at typical and at large context and window counts (DEC-443 item 7, read
for one scope per unit now that nesting is withdrawn).

<!-- doctrine:section sec-11 -->
## Governance

### The ADR

ADR-006, "A command is a transaction over WM state", is drafted beside this
design with status proposed (DEC-449). It is accepted by the user as a
separate act that names it. Its scope is qualified: it governs WM mutation
dispatch, the units above. It names the rules that are deliberately
different: chrome cleanup, ordinary manage steps, judging predicates, river's
input thunks, and SPAWN.

### Revisions at reconcile

By REV:

| target | change |
|---|---|
| SPEC-001 § Failure containment | the table gains units and the one primitive; SERIOUS-CONDITION replaces `error`; cell evaluation's row moves to arrange and advance-folds; the chrome row loses "outside that boundary (IMP-040)"; RSK-003's stack-exhaustion sentence goes |
| SPEC-001 § The WM thread and the mailbox | an item that fails loses only itself and is reported; only an item that is a unit (sec-1's boundary table) has its owned state restored; `call-in-wm`'s caller is released after the unit's commit actions |
| REQ-030 (SPEC-001 NF-002) | a message that signals any serious condition is reported once through the error log, and the later messages and the rest of the sequence run; a message that is a unit is also undone |
| REQ-028 (SPEC-001 FR-002) | the caller gets any serious condition or `call-unwound`; a same-thread call joins the caller's unit; the outcome comes after the commit actions; a failed action is logged, not part of the outcome |
| SPEC-001 § Control interface | `skipped-errors`: the condition field is the stored report, a `kind` field is added, and no printing happens at query time |
| ADR-003 Negative consequences | partial application after an error is now tested at unit level; a note that the diagnostic sink is a callback set from above, so there is no upward compile-time dependency |
| ADR-002 | a minimal cross-link in the sentence that says an error is signalled again in the caller, to ADR-006 |
| SPEC-005 | command-authoring: a command dispatched by a binding, the socket or `call-in-wm` runs as a unit and is undone when it fails; a command called inside a unit joins that unit; live keymap and style API contracts (owned globals); facade exports SKIPPED-ERROR-REPORT and SKIPPED-ERROR-KIND, and the pin list |

Not by REV:

- DEC-009 gains a dated body amendment (a REV row cannot target a DEC): a
  press's one-shot prelude commits on its own, its target runs as a unit
  and is undone on failure, and the press itself stays consumed.
- RSK-003 gains a note that SL-051 retires its residual (ISS-009).
- RSK-006 gains a note that destroys now retain on failure, and stays open.
- IMP-040's text (`raise-tab-bars`, `wm.lisp`) is corrected.
- REQ-021 (PRD-001 NF-001) is unchanged.

<!-- doctrine:section sec-12 -->
## Residuals and non-goals

Named residuals, for the acceptance brief:

| residual | from |
|---|---|
| A persistent fault in a non-message manage step skips the rest of every sequence, logged each time. A follow-up backlog item for step containment is offered. | DEC-447 |
| A failed op_end send can strand the pointer until a restart. | DEC-446 amendment |
| An interrupt delivered in either of two windows, each a few instructions wide, reports a failed unit although it committed: after the effect phase's last drain step, before WITHOUT-INTERRUPTS exits; and after CALL-ATOMICALLY returns, before CALL-IN-WM records the caller's outcome. | RV-289 F-1, RV-298 F-4 (below the likely-case threshold) |
| Config code that catches a failed inner call and goes on keeps that call's partial edit. | DEC-441 amendment |
| River's input thunks other than a drag's drop are contained but not atomic: a half-done step stays. | DEC-441 amendment |
| A persistent chrome destroy fault is retried, and reported, on every render. | DEC-448 item 5 |
| A user cleanup that makes its own non-local exit during the abort's unwind can cancel the thread's end. MANAGE's cleanup still skips the publish, but the sequence's later steps may run. | DEC-443 amendment (no checks at other boundaries) |
| External effects (SPAWN's process, a direct SETF of a setting, redefinitions, config loading, other threads' writes, rule traits, `*pads*`, `*command-table*`) are not undone. | DEC-445 item 4, DEC-446 item 3 |
| A custom `:report` or PRINT-OBJECT runs when a failure is reported, after the restore. A runaway one rendered during a step's own stack-exhaustion unwind can end SBCL; accepted. | DEC-444 amendment; RV-298 F-8, RSK-006 |

Non-goals, from the slice: river's protocol limits (ISS-031, ISS-049,
ISS-026); undo or redo for the user; taking back requests already sent;
stop and restart (SL-049) and the config's load (IMP-179); a watchdog for a
command that runs forever; containment of each manage step as its own
unit; RSK-006's create and draw cleanup.

