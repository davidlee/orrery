# PRD-001: orrery: a live-editable tiling window manager for river

## 1. Intent

orrery is the window manager for one person's daily Wayland desktop on the
river compositor. It must be good enough to replace the current WM (umbriel)
day to day, and its behaviour must be changeable while it runs.

Two problems drive it:

- **Workspace hunting.** Over a day, tasks accumulate across numbered
  workspaces, and finding the way back to one becomes a memory test. Shared
  tools (mail, chat, password manager) force switching away from the task.
  orrery groups windows into *named task contexts* (after argen), and lets a
  window belong to several contexts.
- **Slow iteration on the WM itself.** Tuning a layout or binding in a
  conventional WM means editing config and reloading or restarting. orrery
  is written so that a REPL attached to the running WM can redefine any
  behaviour and see the result immediately (ADR-001).

Desired end state: a session in which tasks are found by name, the common
arrangements (master-stack, scrolling, monocle, columns, grid, floating,
scratchpads) are a key press away, and the user can reshape any of it from
Emacs without losing a window.

## 2. Scope

In scope (this spec's requirements):

- Window placement, focus, visibility and ordering for a river session.
- Named contexts, attaching windows to several contexts, per-output
  arrangements.
- Arrangement as a tree of containers per context and output, built by
  layouts or by hand. Container layouts: master-stack (side or centre),
  monocle, columns, grid, scrolling. Floating windows; fullscreen;
  scratchpads; pinned windows, shown in every context.
- Key bindings, pointer move/resize of floating windows, spawning programs.
- Binding modes: a key can enter a keymap as a mode, which ends by its exit
  rule (one-shot, sticky, or on release of held modifiers) or by a cancel
  key, and which eats the keys it does not bind unless it opts out. A
  passthrough mode lets keys reach the focused window, and a hold-to-switch
  window switcher steps through the focus history.
- Configuration by a Lisp init file and live edits from a REPL.
- Multiple outputs, hot-plug, and space reserved by panels.
- Tabbed containers: a `tabbed` container shows one child at a time under
  a tab bar drawn by the WM, and with one tab it still shows its bar. An
  `overlay` container shows one child at a time with no bar. Window chrome: borders marking focus, gaps between tiles, and
  server-side decorations.
- A way for external programs to list state, invoke commands and follow
  state changes (bars, usage metrics).

Later (not required for v1; candidates for revision of this spec):

- Window rules (match app id/title to place windows on arrival).
- Overlays: on-screen labels and indicators (stack position, capture
  indicator, context name).
- Tags, or viewing several contexts at once (see §8).
- Animations, an overview.
- Stacked containers: one window shown, with a title bar per window in a
  list. Needs WM-drawn title bars (§8 OQ-9).
- Empty containers that persist without a window.

Out of scope:

- Compositing and rendering of client surfaces, input device configuration,
  session locking and
  layer-shell surfaces themselves: river owns these.
- Compositors other than river; Lisp implementations other than SBCL.
- Desktop shell features (bar, notifications, launcher): provided by other
  programs such as noctalia or waybar. orrery reserves their space and
  supplies them state; it does not draw them. What orrery itself has to say goes to
  them as a notification. When none can be shown, orrery shows one line of its own.
- A declarative configuration language: configuration is Lisp.

Boundary assumptions:

- One user, one machine, one river session at a time.
- river's window-management protocol is the only channel to the compositor;
  orrery does not require changes to river.

## 3. Principles

- **Live by default.** Any behaviour a user would want to tune is reachable
  from the REPL and takes effect without restarting the WM, river or clients.
  A feature that can only change by restart needs a recorded reason.
- **Configuration is code.** The init file and the REPL use the same
  interface. There is no second configuration language to keep in step.
- **Find work by name.** Contexts are named and switched by name; position
  and number are never the only way to reach a task.
- **Failure pauses; it never destroys.** A bug in user code or in orrery may
  stop a command, but must not close windows or end the session. The one exception is an
  installed orrery that keeps failing as it starts or soon after: with no window manager
  the user can do nothing with the windows, so the session ends (DEC-512).
- **Policy is pure.** Arrangement decisions are functions of state, testable
  without a compositor; protocol handling stays thin.
- **Arrangement is kept.** How the user grouped and ordered windows is
  state. Changing a layout, switching context, losing an output or
  restarting orrery never discards it; only an explicit command from the user
  changes it.

## 4. Requirements

The functional and quality requirements this capability must satisfy are
recorded as requirement entities and appear under the synthesized
Requirements section below. This section carries only the constraints and
invariants that bound every valid implementation.

Constraints:

- The WM must work with an unmodified river (0.5 or later) through river's
  published protocols.
- The implementation language is Common Lisp on SBCL (ADR-001).
- Window-management changes must happen only where river's protocol allows
  them; live edits must respect that rather than bypass it (ADR-002).
- The WM must run without network access or services beyond the Wayland
  session.

Invariants:

- Every window river reports is reachable by the user (in some context, as a
  scratchpad, pinned, or by an explicit "show orphaned windows" command) until the
  client closes it.
- orrery never closes a client window except through an explicit close
  command from the user.
- Exactly one context is current at any time while the WM runs.
- Changing a container's layout never changes which windows it holds, nor
  their order.
- A live edit never requires restarting river or relaunching clients.

## 5. Success Measures

Outcome:

- The author uses orrery as the session WM, in place of umbriel, for two
  consecutive weeks of normal work without switching back.

Acceptance gates for v1:

- Every functional and quality requirement in this spec is verified as
  described in §7.
- The author's daily workflows have a working equivalent: switch tasks by
  name, scrolling and centred master-stack layouts, scratchpads for signal,
  spotify, 1Password and an editor, floating dialogs, and a panel (noctalia)
  that is never overlapped and shows the current context.
- Usage metrics and event histograms are collected from the state-change
  feed, as they are from umbriel's IPC today.
- No session-ending failure (WM exit, river left without a WM, lost windows)
  during the two-week period. Paused-in-debugger incidents are counted and
  each one is understood.

Signals:

- The edit-to-effect loop (change a layout or binding in Emacs, see it on
  screen) takes seconds, not a restart.
- Context count stays manageable: stale contexts are renamed or closed
  rather than accumulating (qualitative; reviewed after the two weeks).

## 6. Behaviour

**Startup.** river runs orrery from its init. orrery loads the init file if
present; an error in it is reported and defaults apply. A first context
exists, and each output is laid out within the area panels leave free.
When river already has windows from an earlier orrery, the new one resumes the
arrangement that orrery left (FR-023): it reads the state the last orrery
saved, waits for the init file, then restores the contexts, layouts and focus,
and adopts windows that opened in the gap as new. A saved state that is
missing, unreadable, of another format or from an earlier river session is
reported once and gives a fresh start; an unreadable one is kept as `.bad`.
Startup never fails because of it.

**New window.** A new window joins the current context on the focused output,
enters the focused container at the place its layout defines (master or end
of order, as configured), and receives focus. Dialogs and windows with a
parent float.

**Layout change.** Changing a container's layout rearranges its windows.
Their order and grouping are kept, so changing back restores the previous
arrangement.

**Context switch.** The user switches by name, or back to the previous
context. Every output that is not held shows that context's windows in its
remembered arrangement; other windows are hidden. A held output is passed by.
With every output held, the switch is refused. Windows attached to several
contexts appear in each.

**Attach / detach.** Attaching pulls a window from another context into the
current one and focuses it; it stays in its original context. Detaching
removes it from the current context. A window detached from its last context
remains reachable (invariant) and is reported to the user.

**Closing a context.** Client windows are never closed by this. Windows that
were only in it become orphans: hidden, still running, and brought back by
`attach-orphans`. orrery logs how many it orphaned (DEC-098).

**Scratchpad toggle.** If the named scratchpad is shown, it hides; if hidden,
its windows show on the focused output over its context, in place of any other
scratchpad shown there; if it has no window, its command is spawned and the
window is shown when it appears.

**Pointer.** A click focuses the window under the pointer. Super plus
right-drag moves the grabbed window's nearest edges, and the layout follows
the pointer live. Super plus left-drag moves the grabbed window to where it is
dropped (REQ-069); holding Alt at the drop swaps instead, and a marker shows
the outcome before the drop. Each pointer action has a key: grow and shrink
keys resize, `swap-last` swaps the focused window with the previous one, step
moves and the insertion hint place a window, and grouping makes a tab. orrery
sets the cursor theme for itself and the programs it starts. No drag starts on
an output that shows a zoom. A press on a tile whose strip is sliding focuses
the tile and starts no drag.

**Floating and pointer.** Toggling float lifts a window above the tiled
layer at its last floating geometry. Modifier plus drag moves it; modifier
plus secondary drag resizes it.

**Fullscreen.** A client's request, or the user, makes a window fill its
output; exiting restores the previous placement.

**Outputs.** A new output gets an empty window list in each context. Two kinds
do not: an output orrery remembers gets its windows back, and one it has not
met that comes when none is connected takes over the layout used last. A
removed output's windows move to one remaining output, the one used last, in
the same context, keeping their grouping, and go back when the output returns.
With none left nothing moves. The user can *hold* an output on a context,
which it then keeps while the others switch. Focus and windows go to another
output by command or by direction.

**Live edit.** From an attached REPL, the user redefines a layout, a binding
or a command; the next arrangement or key press uses the new definition. A
live edit that signals an error leaves the previous behaviour in place.

**Failure.** An error in an event handler or command skips that step and reports it.
With a debugger attached, the WM pauses for the developer; river waits; a
restart resumes the WM. Failure modes that would leave river without a WM
make river report it rather than hang.

**External control.** A script lists contexts and windows and invokes
commands through the control socket and the `orrery` client (SPEC-001 §
Control interface); a picker built on that can switch context by fuzzy name
(`orrery contexts | <picker> | orrery switch-context -`). A program
that subscribes to the state-change feed is told of each change as it
happens; a subscriber that stops reading is dropped or skipped, never
waited for.

## 7. Verification

- **Pure policy by unit test.** Each layout and other arrangement policy is
  tested without a compositor, against the geometry it must produce
  (REQ-024).
- **Protocol behaviour by integration test.** Requirements that involve
  river are tested against a headless river with real clients (foot), as the
  spike does (EVD-001): windows report the sizes and positions the WM
  assigned, contexts show and hide the right windows, live redefinitions
  change the arrangement. Responsiveness (REQ-023) is measured in these
  tests.
- **Invariants by property-style tests.** Random sequences of events and commands
  (open, close, attach, detach, switch, close context, output removal)
  on a stepped test WM that drives the real entry points with requests
  recorded (DEC-104) check that no window becomes unreachable, none is
  closed without a close command, exactly one context is current, and every
  window appears exactly once in each arrangement it belongs to.
- **State-change feed by integration test.** A test subscriber records the
  feed while scripted commands run, and the recorded events match the
  commands (REQ-026): `t/events-headless.lisp`. `t/subscribers.lisp` shows
  that a stalled subscriber delays nobody.
- **Error containment by fault injection.** Commands and event handlers that signal
  errors are run with no debugger attached; the WM must keep managing
  windows (REQ-021).
- **By hand where tests can't see.** Frame-perfect transitions (REQ-022),
  pointer move/resize feel, panel interaction with noctalia, and the
  two-week daily-use gate are verified by the author and recorded as
  evidence (EVD records).

## 8. Open Questions

- **OQ-1: Tags or multi-context views later?** Contexts show one at a time. Is
  there a need to view several contexts together (tag-style unions), or does
  attaching cover it? Decide after daily use; affects whether contexts need a
  "peek" or a full tag model. Still open 2027-01-02 (SL-058): a held output
  shows a second context beside the current one, one on each output. Views
  that join contexts are not built.
- **OQ-2: Closing a context with windows only in it.** Answered (DEC-098):
  they become orphans, hidden and brought back by `attach-orphans`. Was: move
  them to the previous context, to an "unsorted" context, or refuse to close?
- **OQ-3: Context persistence.** Should context names (and window
  membership by app id) survive a restart, as umbriel's named workspaces do?
  Affects startup behaviour and the init file interface.
  **Resolved in part 2026-12-07 (author), REV-020:** within one river
  session, yes, by river's window identifier (FR-023). Across a session
  restart: post-v1 (IDE-014). App id was rejected as a key, because it doesn't
  identify a window.
- **OQ-4: Scratchpad scope.** Is a scratchpad global (one window across
  contexts) or per context? umbriel's are global; affects the scratchpad
  requirement's acceptance. **Resolved 2026-12-15 (SL-030; DEC-279, DEC-282),
  REV-036:** global. A scratchpad (a *pad* in the code) is a named context
  outside the sequence and may hold several windows. Each output has one slot
  and shows at most one pad, over whichever context it shows; showing another
  pad there replaces it. An application's pad comes to the output that summons
  it, and a pad with no definition has separate contents on each (DEC-526;
  SL-058, REV-074). Per-context pads were not built.
- **OQ-5: Grid with more than four windows.** Extra windows overflow how:
  a fifth row, a stack, or hidden behind a reachable indicator?
  **Resolved 2026-12-29 (user; IMP-256), REV-070:** none of these. The grid
  grows by rows and columns, so every open window has a cell.
- **OQ-6: External control form.** QUE-002 (eval socket vs command protocol
  and CLI) settles the form of the external-control requirement (REQ-020).
  **Resolved 2026-12-06 (author):** QUE-002 answered: an orrery-native socket
  and CLI. SL-011 built it.
- **OQ-7: Attaching to the session WM.** QUE-001 (embedded REPL server,
  crash survival) settles how the session-WM requirement (REQ-003) is met.
- **OQ-8: State-change feed vocabulary.** Which events, with which fields,
  and in what form (lines, JSON, s-expressions)? The author's umbriel
  metrics scripts are the reference consumer. Shares its form with QUE-002.
  **Resolved 2026-12-15 (user, DEC-304; delivered by SL-033), REV-038:** one
  JSON object a line on the control socket, after a `subscribe` request.
  `docs/control-socket.md` lists the events and their fields. They are
  provisional until panopticon has used them for a while.
- **OQ-9: Are tabbed containers needed before daily use?** The author uses
  tabbed containers in umbriel today. If they are part of the daily
  workflow gate (§5), they and the WM-drawn title bars they need move from
  "Later" into scope. **Resolved 2026-12-03 (author):** not before v1;
  wanted soon after. They stay in "Later". **Amended 2026-12-04 (author):**
  tabbed containers moved into scope; SL-004 builds the structure, SL-005
  draws the bar. Stacked containers stay in Later.
- **OQ-10: Pinned windows and scratchpads.** A pinned window shows in every
  context; so does a global scratchpad (OQ-4). One mechanism or two?
  **Resolved 2026-12-11 (user, DEC-252; delivered by SL-029):** one. A pinned
  window is a window of the pinned context, a context stored outside the
  sequence and drawn above the current one. It shows in every context on the
  output where it was pinned (DEC-521; REV-074). A scratchpad is the same kind
  of context (DEC-252; delivered by SL-030). OQ-4 is resolved.
