# gliver vs argen: interaction surfaces, models, and tradeoffs

Research note for orrery. Written by reading source and docs, not by running either
WM (see §9). Evidence is cited by file path; inference is marked *inference*.

Intended location: `~/dev/orrery/notes/gliver-vs-argen.md`. The writing session could
only write inside this gliver checkout (`~/dev/orrery` and the rest of `$HOME` were
read-only to it), so this file sits here as an untracked scratch note. Move it with:

    mkdir -p ~/dev/orrery/notes && mv GLIVER-VS-ARGEN.md ~/dev/orrery/notes/gliver-vs-argen.md

- gliver: `~/.local/src/gliver` — Guile Scheme WM client for river, StumpWM/Emacs
  heritage, ~10.8k lines Scheme (core + contrib) plus generated Wayland bindings.
- argen: `~/.local/src/argen` — Zig WM client for river, task-oriented contexts,
  ~8.8k lines Zig plus a 49-line Python CLI.

---

## 1. One-line characterisations

| | gliver | argen |
|---|---|---|
| Organising idea | a live Lisp program you modify while it runs | a state model you reach through a command protocol |
| Interaction form | evaluate expressions against an in-process object graph | send one of a fixed set of argv commands over a socket, get a typed answer |
| Config | `init.scm`, the same language as the implementation | `~/.config/argen/init`, a shell script of `argenctl` calls |
| Workspace metaphor | workspaces + containers (spatial, StumpWM-shaped) | named contexts as task environments (temporal, task-shaped) |
| Extension seam | hooks and new commands/layouts in Scheme | new bindings and rules over a closed command set; new layouts require Zig |
| Discovery | `describe-variable` / `describe-command` / `describe-key`, which-key, palette | man pages, `argenctl` grammar, `--json` queries |

They are not two implementations of one idea. gliver's *surface is open*: a user can
add verbs, nouns and semantics at runtime. argen's *surface is closed but complete*:
every state change has a verb, and no verb adds semantics.

---

## 2. Interaction surfaces, side by side

| Surface | gliver | argen |
|---|---|---|
| Keys | key **sequences** with sticky prefix keymaps (`s-SPC h ?`), per-keymap modes, `#:persist`, passthrough map for hotkey grab (`gliver/core/keymap.scm`, `keybinding.scm`) | one chord → one action, per **input mode** (`normal`, `locked`, user-declared), `--repeat` for held keys (`doc/argenctl.1.scd`) |
| Binding target | command symbol, Scheme procedure, prefix keymap, shell string | any `argenctl` action (argv stored in the binding) |
| Pointer | no window-management pointer bindings; pointer input only on gliver's own surfaces (gleui) | `pointer-binding set` for `move-window` / `resize-window` / `scroll` and plain actions (`PointerBinding.zig`) |
| Parameterised commands | interactive specs are declared in `<command>` but unimplemented (roadmap v0.0.7 "implement `#:interactive` key"); parameters today come from in-process palette/prompt | relative/absolute value syntax (`n`, `+n`, `-n`) so one binding can drive a parameter (`layout set primary-ratio +0.05`) |
| Prompting / pickers | in-process: gleui palette, free-text prompt, toasts, launcher, notifications, statusbar, which-key, container tabs and borders (all self-drawn over layer-shell + cairo) | external: bind `sh` to `argenctl … | fuzzel -d` / `jq` pipelines (`example/init`); in-process UI is only overlay labels, capture bar, welcome screen |
| Query | none structured; you `eval` Scheme and print (`manager-print-tree`, `window-all-list`) | first-class: `window|context|output|rule list/get` with tab-separated picker output, `--json` detail, `--watch` re-emits a full snapshot on change (`query.zig`, `Ipc.zig:emitFrames`) |
| External control | (a) REPL socket: Guile `system repl server`, Geiser-compatible, arbitrary eval, on its own thread; (b) IPC socket: s-expression `(cmd arg …)` or `(eval expr)`, replies `(ok …)` / `(error …)` | one socket: `u32le` length + NUL-joined argv in, `u8 status + u32le length + payload` out. The grammar lives in the WM (`cmd.zig`), so any language needs ~49 lines to speak it (`argenctl.py`) |
| Introspection | docstring registries for commands and variables, `#:inherit` variable inheritance, hooks with docstrings | `rule list`, `config` values echoed by queries; no docstrings, no hook inspection |
| Notifications of change | hooks (~1500 lines of hook declarations in `gliver/core/hooks.scm`), `*manager-tick-hook*` each loop iteration | `--watch` snapshot diffing per loop iteration; no callbacks |
| Rules | contrib `window-rules.scm`: alist match on app-id/title/class/instance, actions workspace/container/fullscreen; float and focus actions are stubs (roadmap: "fix window-rules module") | built in: `rule add float|no-float|context|tearing` with `*`-globs, last-match-wins per category (`doc/argenctl.1.scd` RULE COMMANDS) |
| Errors to the caller | `(error "…")` string for IPC; REPL errors go to the REPL | typed error names returned as text (`Error executing action: ContextExists`), exit status 1 |

Two findings worth stating plainly, because they affect any "argen has a CLI, gliver has
a REPL" summary:

1. gliver's **IPC command socket is dead code as shipped**: `ipc-start!` binds it
   (`contrib/debug/ipc-server.scm`) but `ipc-poll!` is never called from
   `river-event-loop!` (`river/connector.scm:166`), so only the REPL socket works.
   gliver's real scripting interface is "eval in the REPL".
2. argen's CLI carries **no grammar of its own**. `argenctl` serialises `sys.argv`
   verbatim; `cmd.zig` parses. One parser, one man page, one error vocabulary — which is
   why a 49-line client is sufficient, and why `binding set … sh 'argenctl …'` composes.

---

## 3. What characterises each

### gliver: the WM as a lisp machine

- Every behaviour worth tuning is a variable with a docstring and, often, an inheritable
  default (`define-var … #:inherit *theme-font*`), readable and settable at runtime.
- Every action is a registered command, callable from a key, the palette, the REPL.
- Layouts are *modules with hook subscriptions*: `layout-manual-*` exports 14 handlers
  (`window-created`, `container-destroyed`, `output-dimensions-changed`, …) plus its own
  `?`/`make-config`/`get-param` trio. A layout is therefore a participant in the event
  flow, not a function.
- UI is in-process, so "choose a context", "describe a variable" and "pick a window"
  are WM operations, not shell pipelines. Numbers shown in the tab indicator are the
  same numbers `window-pull-by-number` accepts.

Consequence: the surface is as large as Scheme. There is nothing to document that stays
documented, and nothing to validate that stays valid.

### argen: the WM as a capability protocol

- Named **contexts** replace workspaces: switch by name (fuzzy-searchable), one current
  context spanning all outputs. A window may be attached to several contexts, so shared
  tools appear inside the task rather than beside it (`Context.zig`, `ContextWindow.zig`).
- The command set is the product surface: window actions, context actions, output
  actions, layout actions (with named parameters), config, modes, rules, bindings,
  queries, exec/sh, exit. Errors are part of the vocabulary.
- Queries are shaped for composition: one item per line for `fuzzel`/`rofi`/`dmenu`;
  `--json` for `jq`; `--watch` for bars and watchers.
- Everything config-like is data: layout parameters, rules, mode→binding tables,
  colours, fonts, repeat rate. Reload = re-run the init script.
- Visual feedback is deliberately narrow: overlay labels for stack position (transient
  or while a modifier is held), capture indicators, borders. The bar is someone else's
  program.

Consequence: the surface is a spec. It cannot express "swap these two windows if the
title matches `/foo/` and the second output is rotated" without a new verb.

---

## 4. Capability asymmetry

### gliver can, argen cannot

| Capability | Evidence |
|---|---|
| Add commands, data types, or behaviours at runtime in the implementation language | `define-command`, `define-var`, hooks; `eval-cmd` command; REPL |
| Change layout *policy* without a rebuild — new layout = new module of hook handlers | `contrib/layout/{manual,alternating}.scm` |
| Introspect and mutate arbitrary live state from the same process (`manager-print-tree`, back-references) | `core/types.scm` printers, `doc/hacking.org` state tree |
| Key sequences and sticky prefix maps, keymap stack, passthrough mode, which-key hints | `core/keymap.scm`, `contrib/ui/overlay/which-key` |
| Directional (geometric) navigation: focus/move to the container that lies *left/up* of this one, nearest by centre distance, across all outputs | `core/container.scm:container-active-global`, `container-in-direction`, `container-pick-closest` |
| Container-level structure ops: split/merge frames explicitly, destroy frame, keep empty frames | `contrib/commands/container.scm`, `layout/manual.scm` |
| Workspace grid navigation and per-output *independent* workspaces; cross-output syncing is opt-in | `workspace-direction`, `contrib/workspaces/workspace-group.scm` |
| Number-addressed window grabbing (`window-mark`, `window-pull-by-number`), jump to last-focused window | `contrib/commands/window.scm` |
| In-process bar, notifications, launcher, palette, toasts — one process, no external deps | `contrib/ui/gleui/*` |
| Variable inheritance and docstring-driven help | `define-var #:inherit`, `describe-*` |
| Hook into any lifecycle event to add parallel policy | `core/hooks.scm` |

### argen can, gliver cannot

| Capability | Evidence |
|---|---|
| Windows attached to several contexts at once; attach/detach/toggle from a key or the CLI | `ContextOutput.attachWindow`, `window attach/detach/toggle` |
| Contexts global across outputs; every context keeps its own per-output window order *and* layout for when you return | `context_outputs` persists with `output = null`; `window_memory` stores window ids |
| Machine-readable state: tab-separated lists, `--json` tree of contexts→outputs→windows with geometry, stable 32-hex window ids and 16-hex output ids | `query.zig`, `Window.zig:id` (ext-foreign-toplevel-list) |
| `--watch`: a client is pushed a new snapshot whenever state changes | `Ipc.zig:emitFrames` |
| Every action reachable identically from key and CLI, because bindings store argv | `XkbBinding`/`PointerBinding` hold `cmd.Action` |
| Relative parameter deltas without any prompt (`+0.05`), so resizing is bindable | `NumberValue`, VALUE SYNTAX in `argenctl(1)` |
| Input modes incl. a `locked` mode driven by session lock; key repeat rate/delay | `Config.setParam`, mode actions |
| Pointer-driven window move/resize and layout panning, with per-layout resize math | `PointerBinding.zig`, `ContextOutput.resizeTiled` |
| Declarative window rules: float, context routing at spawn, vsync/tearing policy | `rule add`, `routeContextRule` |
| Column model: vertical stacking inside a column, merge/split left/right, per-column widths | `WindowStack.zig` column tags, `mergeLeft/splitRight` |
| Usable-space-aware columns and an infinite horizontally scrolling strip | `layouts/Scrolling.zig`, `scrollByDelta` |
| Screen-capture awareness in the border colour plus a bar overlay indicator | `Config.capture_indicator`, `CaptureOverlay.zig` |
| A single statically-typed binary with bounded socket resources (64 clients, 64 KiB requests, 4 MiB write queue) | `Ipc.zig` constants |

Neither has: automated tests of note (argen tests only its globber; gliver's `make test`
is a stub that runs `tests/runner.scm` if it exists), scratchpads (gliver: no; argen: no),
tag-style multi-view (gliver's tag bitmask is an identifier, not a view — `workspace-visible?`
is "is this the one current workspace on my output"), context persistence across restarts.

---

## 5. Core modelling decisions

### 5.1 The visible-set model

gliver — a tree per output, one branch visible:

```
*manager*
└─ <output>              workspace-current / workspace-previous
   └─ <workspace>        ordered list; layout = config alist
      └─ <container>     x y w h + usable-x/y/w/h; window-current / window-previous
         └─ <window>     ordered stack of windows in the container
+ flat manager-windows for iteration; + per-seat focused window
```

A window is in exactly one workspace. What you see on an output is that output's
current workspace. Cross-output synchronised switching is a contrib module
(`workspace-group.scm`) that reacts to switches.

argen — a matrix of contexts × outputs, one column visible:

```
WindowManager
├─ contexts[]                 + MRU list
│  └─ Context                 focused: ?*ContextOutput   (the focused output in *this* context)
│     ├─ context_outputs[]    one per output ever seen; keeps layout, params, order, window_memory
│     │  └─ ContextOutput     output: ?*Output
│     │     ├─ WindowStack    two orderings: layout order, focus order
│     │     └─ layouts{}      every layout instantiated, so params survive switching
│     └─ haven[]              windows parked when no output is connected
├─ windows_by_object, windows_by_id
└─ Window  ──< ContextWindow >── ContextOutput    many-to-many: a window is in N contexts
```

A window is in 0..N contexts. What you see globally is the current context, laid out
per output. Attach is a first-class relation, not a move.

Tradeoff: argen's matrix makes "shared window in every task" and "remember my order
for this task on this monitor" free, and forces one globally consistent view. gliver's
tree makes independent per-output workspaces and geometric navigation free, but a window
can only be in one place and cross-output sync must be bolted on.

### 5.2 Structure inside an output

| | gliver | argen |
|---|---|---|
| Container | real object with stored geometry, addressable, may be empty | none; a *column* is a tag (`u32`) on adjacent stack nodes, plus a per-column width |
| Nesting | depth 1 (workspace → container → window stack), enough for tiled + tabbed | none (a flat ordered list); layouts that need 2×2 compute it from list index |
| Window order | container list + window stack inside container | one doubly-linked list per order (`layout_links`, `focus_links`) inside one `Node` |
| Geometry | stored: layout *mutates* container x/y/w/h, windows follow | derived: layout recomputes `tiled_rect` per tiled window each manage sequence; `floating_rect` is stored user state |

Both keep a per-window render intent (`pending_render` / `with-manage-sequence` thunk).

### 5.3 Geometry as state vs geometry as derivation

This single decision explains most of the interaction differences.

- gliver (geometry stored) can answer "what is left of this container?" by comparing
  rectangles in global coordinates (`container-in-direction`), so it supports directional
  focus and move, closest-centre picking, and a workspace grid. Cost: everything that
  resizes must keep geometry consistent; `container-size-set!` even *predicts* the new
  usable area (`%container-usable-width-set! … (+ usable dw)`) before the caller updates
  it, which is an invariant waiting to drift.
- argen (geometry derived) can reflow from order alone, so `next`/`prev`/`swap`/`zoom`
  are index operations on a list and are trivially correct. Cost: no spatial commands at
  all — with two outputs and a 2×2 layout, "go to the window below" has no verb. Resize
  also has to be pushed into each layout (`resize` is an *optional* method discovered with
  `@hasDecl`, so Grid2x2 silently ignores drag-resize).

orrery's current `(count area) → rects` is the argen side of this trade. Choosing it means
choosing order-based navigation unless a geometry cache is added later.

### 5.4 Focus and history

| Concept | gliver | argen |
|---|---|---|
| Focused window | per **seat** (`seat-window-focused`), plus container `window-current` | `WindowStack.focus_first`; `focus_requests` counter so an interactive drag does not count as a focus change |
| Focused output | one global `manager-output-current` | per context (`Context.focused`), so switching back restores the output you were on |
| Jump back | `*-previous` pointers at output/workspace/container level, `window-focus-last` | context MRU list; `context switch --last` |
| Interactive pointer op | `seat-pointer-op?` flag | `interactive_op` argument threaded through focus |

argen's per-context focused output is a small decision with real interaction value: it
makes two outputs behave like "my pair of screens in this task" rather than one global
pair.

### 5.5 Deferred protocol work — three shapes of the same constraint

river only accepts management changes inside a manage sequence. Each codebase encodes
that differently:

```
gliver   action fn mutates records immediately
         └─ with-manage-sequence: if already in a sequence run now,
            else append thunk to *wm-manage-queue* + manage_dirty
argen    action fn mutates records immediately, sets pending_manage/pending_render intents
         └─ on manage_start: compute layout for every context, commit current context,
            then flush every window's pending intents
orrery   action closure posted to mailbox + manage_dirty
         └─ on manage_start: run mailbox, then manage body
```

gliver's queue is a plain list mutated from the *REPL thread* as well as the WM loop
(`with-manage-sequence` in `core/hooks.scm`), with no lock. argen has no second thread,
so its pending-intent structs need no synchronisation. orrery's mailbox is the only one
of the three that is explicitly designed for a second thread.

### 5.6 Layout contract

| | gliver | argen |
|---|---|---|
| Unit | a module that subscribes to hooks | a value with `compute`, optional `resize`, optional `scroll`, `setParam` |
| Input | whatever the module reads from the workspace/output | `(stack, area, border_width, label_height)` |
| Output | mutates container geometry, then hooks | writes `tiled_rect` into each `ContextWindow`, classifies visibility (`visible`/`clipped`/`offscreen`) |
| Parameters | layout-specific `*-get-param` over a config alist | named key/value parsed generically; defaults live in `Config.layouts`, per-context-output copies live in `ContextOutput.layouts` |
| Adding one | write a module (no core change), but every consumer that wants its params must know its names | edit `layout.zig` union + a Zig module (core change), but then `layout set <key>` and `config set <layout> <key>` work for free |

argen's uniformity is what makes "layout parameters as bindable, scriptable data"
possible. gliver's openness is what makes "a layout is whatever you can express" possible.

### 5.7 Addressing and identity

- gliver: session-scoped integer ids (`*window-number-next*`, `*container-id-next*`),
  numbers surfaced in the UI and accepted by `window-pull-by-number`; lookups by record,
  proxy pointer, name or id (`output-find`, `window-at-location`, …).
- argen: window id = the 32-character `ext-foreign-toplevel-list-v1` identifier; output id
  = 16 hex characters derived from name+make+model+serial. These are stable enough to be
  *embedded in a key binding* (`binding set normal Super U window toggle <id>`, in
  `example/init`) and to be persisted in `window_memory` so order survives an unplug/replug.

Reloading gliver's config after a restart renumbers windows; argen's ids survive a
monitor swap and can be stored in a shell script.

### 5.8 Configuration and state

| | gliver | argen |
|---|---|---|
| Init | `init.scm` evaluated inside a manage sequence | executable shell script that replays `argenctl` commands |
| Reload | `config-reload!` re-evaluates and re-applies | re-run the script (bound to `Super+Shift+C`) |
| Persisted preferences | none; state is live | none; state is live |
| Unknown parameter | silently ignored (a plain setter call) | `UnknownLayoutParam` / `UnknownConfigParam` returned to the caller |

### 5.9 Runtime, threading, failure

| | gliver | argen | orrery |
|---|---|---|---|
| Runtime | Guile 3, interpreted/byte-compiled, GC | Zig, compiled, manual allocation | SBCL, compiled, GC |
| Threads | WM loop + REPL server thread(s) sharing globals unsynchronised | one thread | WM thread + caller threads via mailbox |
| Wakeup | poll on the Wayland fd with a **16 ms timeout**, so a tick hook fires ~62×/s even when idle | `poll(-1)` on 4 fixed fds (wayland, listen socket, repeat timer, label timer) + all client fds | blocks in `wl_display_dispatch` |
| Error containment | hook callbacks isolated per function; an error anywhere else in the loop iteration unwinds to the loop's `catch` which sets `*river-connected?* #f` and ends the session (README ships a `while true; make run` wrapper for exactly this) | errors returned as text to the IPC caller; `fatal()` for protocol-level failures | `skip-event` restart; `manage_finish` always sent; debugger pause |
| Unbounded evaluation | yes: REPL/IPC `eval` runs arbitrary Scheme in the WM process | no: no eval, no plugins | yes: REPL (with `call-in-wm`) |

The reliability difference is structural, not a matter of care: gliver's external
interface *is* arbitrary execution in the WM's address space; argen's is a bounded verb
list. orrery already sits on the gliver side by design (ADR-001) and pays for it with
ADR-002's mailbox and restart discipline.

### 5.10 Directional navigation: geometry query vs list position

"Directional navigation" means different things in the two codebases, and the difference
follows directly from §5.3.

**gliver — direction is a query over stored geometry.** `core/container.scm`:

1. `container-active-global` builds `(con x0 y0 x1 y1 cx cy)` for every container on the
   *current workspace of every output*, mapped into one global coordinate space
   (`output-x + container-x`, …).
2. `container-in-dir?` keeps candidates whose centre is beyond mine on the axis
   (`> tcx ccx` for `right`) and, in the strict pass, whose near edge is at or past my far
   edge (`>= tx0 (- cx1 1)`); a second non-strict pass catches diagonal neighbours.
3. `container-pick-closest` takes the minimum squared centre distance (`container-dist-sq`).
4. `container-focus-direction` focuses the winner; `window-container-move-direction`
   moves the focused window *into* that container (`window-move-to-container!`).

Consequences: direction is layout-independent (it works for any arrangement, including a
hand-placed one), it crosses monitor boundaries for free (one coordinate space), and
"move left" has exactly one meaning — the layout already expressed its intent as final
rectangles, so nothing reinterprets the word. The prices: a reflow recomputes geometry and
overwrites a hand-placed result, so directional *move* is durable only in the `manual`
layout (where the WM stops creating/destroying containers); and the query trusts stored
rectangles to still match the screen between manage sequences. `window-swap` is a stub.

**argen — direction is a position in the list, and it is indexed.** Window verbs are
`focus next|prev|<id>`, `swap next|prev|<id> <id>`, `zoom`, `merge left|right`,
`split left|right`, `send next|prev|<output>`, `resize`, `float`, `fullscreen`,
`attach/detach/toggle`, `close`. There is no direction parameter anywhere. Where left/
right vocabulary appears it names a list position:

```
mergeLeft():  prev_col_last = columnFirst(focused).layout_links.prev
              insert focused after prev_col_last, join its column
splitRight(): insert focused after columnLast(focused), own column
```

Even `next` is not a direction. Stacktile `compute` places index 0 full-height left, index
1 top-right, index 2 bottom-right, index 3+ overlaid on that last cell (labels shrink):

```
stacktile, 3 windows            focus next:  0 -> 1   (right)
+------+------+                             1 -> 2   (down)
|  0   |  1   |                             2 -> 3   (same cell, label only)
|      +------+
|      |  2   |
+------+------+
```

This is deliberate: the layout author already decided where order goes, so the WM exposes
order. All five layouts keep order spatially monotone (scrolling strip, columns, row-major
2x2), which is why `next`/`prev` reads as intentional movement without a direction verb.

**Could argen do "move this left/right/up/down"?** As shipped, no. Its *model* allows the
focus form cheaply: `computeLayout` already writes `tiled_rect` per window each manage
sequence (`floating_rect` holds user placement), and `computeRenderOrder`/`classifyRect`
already walk rects per output, so `focusInDirection` is the same ~40 lines as gliver's over
`(window, rect)` plus the output offset. The caveat is that the source is derived state, so
the query must run after a compute or tolerate one sequence of lag.

The *move* form is where the model bites, because a geometric result must be translated
back into an index operation, and there are three non-equivalent translations:

| translation | operation | visible effect |
|---|---|---|
| swap with the geometric neighbour | order swap | stacktile: columns trade places; scrolling: bubbles past a column; monocle: nothing |
| insert before/after the neighbour | list move | same, shifting everything in between |
| join the neighbour's column | column tag change | the window stacks *inside* the left column |

Only in Stacktile do all three coincide with "one step left". In Monocle the move is
unobservable; in 2x2 it may jump a row. So argen could implement the verb but not one
meaning for it — the meaning must be fixed by choice or delegated per layout. gliver does
not face this because "left" resolves against the layout's *output*, not its internal
ordering.

Two designs if a future WM wants it: **generic geometric** (direction → target window →
reorder relative to it; written once, works for floating too, but layout-dependent and
sometimes invisible) or **layout-supplied neighbour** (each layout answers "who is my
neighbour in direction D" from its index maths; precise per layout, but one implementation
per layout).

### 5.11 Can River supply the geometry instead?

No. River has no geometry to hand back. Its geometry surface, from
`river-window-management-v1.xml` (v5 in argen, v4 in gliver, same shape):

| Fact | Direction | Interface |
|---|---|---|
| window content size | compositor → WM | `river_window_v1.dimensions` (width, height) |
| size constraints | compositor → WM | `dimensions_hint` (min/max w/h) |
| output size, position, usable area | compositor → WM | `river_output_v1.dimensions`, `position`, `non_exclusive_area` |
| pointer position | compositor → WM | `river_seat_v1.pointer_position` (since v2) |
| drag deltas | compositor → WM | `op_delta` after `op_start_pointer` |
| **window position** | **WM → compositor, write-only** | `river_node_v1.set_position` |
| window size request | WM → compositor | `propose_dimensions` |

The `set_position` description is explicit: "Set the absolute position of the node in
the compositor's logical coordinate space. […] **If this request is never sent, the
position of the node is undefined by this protocol and left up to the compositor.**"
There is no getter and no position event; `river_node_v1` offers only `set_position` and
the four `place_*` calls. Even an interactive move sends deltas, not coordinates — argen's
`moveByDelta` and gliver's `wm-node-position-set!` both add them to their own rectangles.
No third-party source exists either: `ext-foreign-toplevel-list-v1` carries app-id, title
and output, no rectangle.

So x/y is *authored, never observed*, and a direction query cannot be sourced from River.
This also reframes §5.3: the stored-vs-derived contrast is not about who owns geometry
(both WMs own it), but about whether geometry is an **input** to the next layout pass
(gliver: containers persist and get nudged) or an **output** of it (argen/orrery:
recomputed from order).

The best-of-both shape that does work is to publish the plan once per manage sequence as
a first-class structure and let every consumer read it:

```
plan  =  [window -> (rect, output, visibility, confirmed-size)]
         rect = planned x/y + confirmed w/h
```

- `arrange` (L1) produces it from `(windows, area, params)`; `render` writes
  `set_position` and `propose_dimensions` from it. orrery already splits manage/render
  this way (`src/wm.lisp:70-99`), which is the right seam.
- Direction queries become the pure function of §5.10 — gliver's algorithm (centre beyond
  mine, strict far-edge pass, then nearest by squared centre distance) — with no
  containers and no drift, because the plan is regenerated rather than mutated.
- The same structure serves click-to-focus hit-testing, `--json` geometry, labels,
  borders and clipped-window classification. One structure, five consumers: that is the
  cohesion win over gliver, which keeps container geometry, usable area and window
  "actual" size in three places that must agree.

Two correctness details:

1. **Reconcile the size.** `propose_dimensions` is a request; a client may answer with a
   different size, which arrives later as `dimensions`. A plan entry should be
   `(planned-x, planned-y, confirmed-width, confirmed-height)` and marked stale while
   `confirmed != requested`, so direction and hit-test maths use the rect actually shown.
2. **Filter offscreen entries.** `set_position` accepts negative and off-screen
   coordinates without complaint — the reason argen has `classifyRect`
   (`.visible`/`.clipped`/`.offscreen`). A direction query must exclude `.offscreen`
   windows or an invisible window can capture focus.

What this does **not** buy is arbitrary geometry as input: manual/free placement, frame
surgery, or drag-resize that survives a reflow. Those need per-window stored intent, which
is `floating_rect` in argen and a container in gliver — the same idea keyed differently.

The boundary is therefore:

| Need | Order-derived plan | Stored geometry |
|---|---|---|
| directional focus, click-to-focus, queries, labels | yes, pure function of the plan | yes |
| directional *move* with one meaning per layout | no (needs the per-layout decision in §5.10) | yes |
| manual/free placement, resize persistence | no | yes |

For orrery, given the layouts the spec lists, that boundary falls entirely in the left
column — with the caveat that resize for tiled windows has to remain a layout parameter
(argen's `primary-ratio` model), not a per-window rectangle. §5.12 shows that this caveat
does not cost the "grab an edge" feel.

### 5.12 Frame surgery vs layout-supplied resize

"Frame surgery" is not gliver's phrase — *frame* is StumpWM's name for what gliver calls a
**container**. It means the user edits the container set directly instead of a layout
computing it (`contrib/commands/container.scm`):

| command | effect |
|---|---|
| `container-split-horizontal` / `-vertical` | halve the focused container, insert a new one beside/below it, honouring gaps and usable area |
| `container-destroy` | remove a container; its windows migrate to a neighbour |
| `container-destroy-others` | absorb every other container's windows into the current one, then resize it to fill the usable area |
| `container-move-windows-to-container!`, `container-swap-windows!` | move/swap windows between existing containers |
| `window-container-move-left/right/up/down`, `-next/-prev`, `pull-by-number` | the directional operations of §5.10 |

Every one bails out unless `layout-type-manual?` (they log "Layout-type is not manual" and
return). That mode is documented as "StumpWM-style manual layout where the window manager
doesn't automatically create/destroy containers or rearrange windows", and
`layout-manual-update` as "the only automatic action is placing new windows into the
currently focused container". A workspace is born with exactly one full-area container
(`workspace-add!`), so you start with one frame and subdivide; `layout-manual-reload` only
rescales existing rectangles for output changes, it never re-splits.

So frame surgery means **the user is the layout algorithm**: geometry stops being a function
of order and becomes edited data. That is exactly the capability a derived model cannot
have, and exactly why directional *move* is durable only there (§5.10).

It is *not*, however, what makes drag-resize pleasant. Umbriel is order/fraction-derived
(scrolling, dwindle, master) and still supports `Mod+Right-drag`, because the drag edits
the layout's parameters through a session the layout itself creates — `src/layout/layout.h`:

```cpp
struct ResizeGrab {
  virtual void applyDelta(double dx, double dy, const wlr_box& usable) = 0;
  virtual const Layout* ownerLayout() const = 0;   // stale-grab detection
};
struct TiledResizeGrab {                           // src/input/cursor.h
  View* view; Workspace* workspace;
  double startX, startY; uint32_t edges;
  std::unique_ptr<ResizeGrab> session;             // created by the layout
  bool deferred;                                   // client-redraw lockstep
};
```

Pointer motion calls `session->applyDelta(cursor - start, usable)` and then `markArrange`.
The layout's `ResizeGrab` subclass maps deltas onto its own numbers; per `docs/user/layout.md`,
"Scrolling: primary changes column extent; secondary changes a row. Dwindle: primary
adjusts horizontal splits; secondary adjusts vertical splits. Master: primary changes the
master fraction; secondary changes a row. Floating: primary changes width; secondary
changes height." Nothing is stored per window: the plan stays a pure function of order and
fractions, which is why resize survives a reflow there and cannot in gliver's manual mode.

So a window-level drag is not the same thing as window-level geometry. Three separable
*tiers*:

| tier | what the drag edits | contract cost |
|---|---|---|
| T1 keys only (`primary-ratio +0.05`) | a layout parameter | a parameter delta on one command |
| T2 pointer drag, tiled (Umbriel's shape) | the same parameter, from pointer deltas | one layout method — "this window, this edge → resize session with `applyDelta`" — plus a grab state in input |
| T3 window-level free rectangles (gliver manual) | stored rects; layout bypassed | per-window stored geometry and a manual mode; loses reflow, and reopens what "left" means |

T2 does not touch the model: the plan stays `(windows, area, params) -> rects`, and the drag
edits `params` between plan evaluations. It also supplies the per-layout vocabulary §5.10
needs — a layout that can say "this edge maps to my column extent on axis X" can also say
"who is my neighbour on side X" — so the two features share one widening of the contract.

Two wrinkles T2 inherits, both visible in Umbriel's code and better budgeted than
discovered:

1. **Grab identity.** `ownerLayout()` exists so a layout-mode change or config reload
   mid-drag cancels the session instead of applying deltas to a stale layout.
2. **Client-redraw lockstep.** `deferred` exists so a frame is never shown with a buffer
   stretched to a box it was not drawn for (`windows_resize.wait_for_redraw`).

Recommendation for orrery: T2 only. It buys nearly all of the feel for one method plus a
grab state, and every layout on the list (scrolling, columns, stacktile) has an axis to
drag. T3 buys arbitrary geometry and costs the derived model, the single meaning of
"left", and reflow altogether; defer it, and treat it as a separate mode rather than a
widening of the layout contract.

#### 5.12.1 Stacking mode: T3 by delegation

Umbriel's stacking mode *is* T3 — drag-resize there is per window — but it is T3 by
delegation, which is much cheaper than gliver's version. `src/layout/stacking.h` is almost
entirely no-ops:

```cpp
void arrange(const wlr_box&) override {}
wlr_box targetBox(const View*) const override { return {}; }   // stacking.cpp
bool setWidthFraction(int, double) override { return false; }
double widthFraction(int) const override { return 1.0; }
```

The layout computes nothing; each view owns its box, and the write path differs from the
tiled one:

| | tiled (T2) | floating / stacking (T3) |
|---|---|---|
| session | `layout.beginResize(view, edges, usable)` → layout-owned `ResizeGrab` | `FloatingResizeGrab { geometryX/Y/W/H snapshot, edges }`, owned by input |
| delta becomes | a layout parameter (extent, split, master fraction) | a new pixel box: `processResize()` rebuilds it from snapshot + cursor, clamps to `sizeHints()`, calls `resizeFloating(box)` |
| staleness | `ownerLayout()` cancels on layout swap | none needed — the box is the state |
| stored as | nothing per window | fractions of the usable area: `rememberPositionFraction`, `floatingFractionSize`, `resizeFloatingFractions`, `resizeFloatingEdge` |

Two things make this cheaper than gliver's manual mode:

1. **It is relative, not absolute.** `m_floating` keeps position and size as fractions of
   the usable area, so output resize, strut changes and scale jumps rescale for free (with
   clamping to the grabbable margin). gliver stores absolute pixels per container and
   rescales proportionally only in `layout-manual-reload`.
2. **Both representations coexist per view.** `m_tiled` is a flag, and a window keeps its
   floating box while it lives in a tiled workspace and gets it back on return
   (`restoreFloatingPosition`, `restoresTiledOnUnpin`, and the docs' "keeps its normal size
   and position when moved through a tiled workspace").

The design point: **T2 vs T3 is a per-layout property, not a global architecture.** It is
decided by whether a layout *writes* boxes or *reads* them. The plan contract therefore
needs one addition — a layout may decline to produce a rect for a window, and the plan
falls back to that window's own stored box. Direction queries (§5.10) stay uniform because
they read the published plan (§5.11) either way, and the plan discriminates the resize
path the same way Umbriel does.

The cost is what Umbriel pays openly: two resize paths, two placement paths, and one
stale-state rule (does this window restore its tiled or its floating home?). The trap is
the one gliver's global coordinate space hides: once rects come from two sources the plan
must stay **workspace-scoped**, because the same window can be free in one workspace and
tiled in another — so no global "one rect per window" index.

### 5.13 Would proportional coordinates repair gliver's model?

Partly, and gliver already converts to them on every reload. `layout-manual-reload`
(multi-container branch) normalises absolute pixels against the bounding box of all
containers, then multiplies back by the available area:

```scheme
(bbox-w  (- max-x+w min-x))                      ; bounding box of all containers
(rel-x   (/ (- (container-x c) min-x) bbox-w))   ; absolute -> relative
(rel-w   (/ (container-width c) bbox-w))
(new-w   (* rel-w avail-width))                  ; relative -> absolute again
(container-size-set! c new-w new-h)              ; floors it on the way in
```

So the fraction model is not an alternative gliver declined; it is a round trip gliver
performs at every reload and discards. Storing the relative form would *delete* that pass.
Three defects go with it:

| defect | cause | fix under fractional storage |
|---|---|---|
| gaps resize with the output | `rel-x`/`rel-w` normalise against a bbox that includes the gaps | gaps composed at evaluation (`fraction × usable − gap`) stay invariant |
| cumulative rounding loss | `container-size-set!`/`position-set!` floor on each pass, so every split/destroy/reload sheds sub-pixel remainders | one rounding per plan, not per reload |
| hotplug, scale and strut changes need a repair pass | absolute geometry is coupled to the output | geometry is a function of `(fraction, usable, gap, border)`; nothing to repair |

What fractions do **not** fix is the structural half. `layout-manual-container-destroyed`
is ~100 lines that recover, from pixels, the structure the model discarded: it filters the
remaining containers into `candidates-below`/`-above`/`-right`/`-left` with a tolerance of
`inner-gap + border-width + 10`, picks a group, takes the union bbox of the destroyed
container and that group, then rescales the group proportionally into the enlarged box.
`container-remove!` deliberately leaves a hole and relies on that recovery. Fractional
rects are still independently edited numbers: nothing in them states "these siblings
exactly tile that box".

| problem | fractions | nested split tree |
|---|---|---|
| output/scale/strut coupling | fixed | fixed |
| gap drift | fixed | fixed |
| rounding accumulation | fixed | fixed |
| overlapping or gapped siblings are representable | no — needs an explicit invariant check | fixed by construction |
| resizing one window moves its neighbour | no — no propagation, both sides edited by hand | fixed: one weight per split |
| destroy: who takes the space, and how | no — still a policy, still an adjacency guess | the sibling does, structurally |
| nested arrangements (left column full-height, right two stacked) | expressible, but as three unrelated rects | expressible and reflowable |
| client that refuses its proposed size | no (needs §5.11 reconciliation) | no (same) |
| empty containers needing placeholder windows | no | smaller symptom: a leaf is a slot with a window list |

Two separable ideas that are easy to conflate: **propagation** is what a tree buys and a
flat fraction set cannot. Umbriel's tiled layouts have propagation because each layout *is*
an algorithm over order; gliver's manual mode has no algorithm, so it has no propagation
and fractions do not grant it one. Also, gliver's containers carry both axes independently,
which is why the destroy heuristic searches four directions: there is no row or column to
consult. Even a flat fractional model would want an axis tag (argen's column) instead of
geometric adjacency guessing.

#### 5.13.1 The tree is a layout, not a geometry store

The tree option is more appealing than "adopt gliver's model" suggests, because it is not
that model. gliver's containers store **final absolute geometry**, and that geometry is an
*input* to the next pass. A split tree stores **structure plus weights** — a parameter set —
and geometry is *computed*. That makes it exactly as pure as Stacktile:

```
stacktile :  (ordered windows, column tags, ratios, area, gaps)  -> rects
split tree:  (leaves with weights, nesting, area, gaps)          -> rects
```

Both are "parameters in, plan out". The tree is simply a larger parameter space, so it can
live as one implementation of the layout contract without touching the architecture of
§5.11: same pure function, same published plan, same direction queries, same T2 resize.

It would also settle §5.10's ambiguity for free. In a tree, "move left" has one meaning —
lift the leaf out and re-insert it before its nearest leftward sibling, pruning the parent
that became empty — because the neighbour relation is structural and the structure is
spatial. No choosing between swap / reorder / join-column.

Its flexibility is a unification too: the named layouts become attach policies over one
geometry function. Dwindle splits the focused leaf; master keeps one designated leaf;
Stacktile is a fixed two-column shape; Monocle is one leaf with a tab group; 2×2 is a fixed
tree. One `rects` function, five rules about where a new window goes.

What it costs, stated plainly:

1. **Invariant surface moves, it does not shrink.** Prune empty parents, collapse
   single-child splits, keep focus paths valid across move/destroy/restore. That is the
   same class of bug as gliver's geometry drift, relocated into the structure — which is
   precisely the complexity argen's flat list avoids by having one level of nesting.
2. **It is not universal.** A tree partitions an area, so it cannot express Umbriel's
   scrolling strip: a sequence of extents with a camera offset, where columns may exceed
   the viewport and the total need not fill it. Nor floating. §5.14 shows why this is a
   *rule* difference rather than an algebra difference — the strip is the `run` rule, and
   the tree is `share` on both axes — so the contract keeps more than one rule, not more
   than one model.
3. **Per workspace, not per WM.** The tree is a parameter of a workspace (or a context ×
   output cell), so multi-context attachment must decide where tree state lives — the same
   question argen answers for column tags.

Recommendation: for orrery, the flat-fraction repair (option 1) is a patch to a model you
do not have, so its real value is as a diagnosis of gliver. The tree (option 2) is the more
interesting one because it is compatible with the derived-plan architecture, fixes
propagation and directional-move meaning, and can start as a single new layout behind the
existing contract. If it is adopted, adopt it as the *general* tiling case with the current
layouts as presets, prove `leaves exactly partition the area` as a property in tests, and
keep the scrolling strip as a separate algebra rather than bending it into a partition.

### 5.14 Scrolling as a placement rule, not a third algebra

§5.13.1 called the strip "a separate algebra". It is not. Given a parent extent and
ordered children, a child's `(offset, extent)` comes from one of three rules:

| rule | extent | offset | invariant |
|---|---|---|---|
| **share** | `weight × parent` | prefix sum of weights | `Σ weights = 1`, each ≥ a minimum |
| **run** | own length | prefix sum of lengths + gaps, then `− camera` | camera clamped to `[lo, hi]` |
| **place** | own length | own offset | inside the usable area |

```
place-axis(rule, parent-extent, children) -> [(offset, extent)]
  share : total = Σw; acc = 0
          each -> (acc, w/total * parent); acc += w/total * parent
  run   : each -> (acc, len); acc += len + gap
          then subtract camera from every offset
  place : each -> (own-offset, own-extent), clamped to parent
```

The models are combinations rather than alternatives:

| model | main axis | cross axis | camera |
|---|---|---|---|
| tiling tree (§5.13.1) | share | share | no |
| **scrolling strip** | **run** | share | yes — pan, reveal focus, centre an underfull strip |
| floating / stacking (§5.12.1) | place | place | no |
| (unclaimed) | share | share | yes — pannable/zoomable tiled canvas |
| (unclaimed) | place | run | yes — free strip |

The conceptual reason the strip reads as a bastard child of the other two: **it is `share`
whose sum is no longer bounded**, so the parent stops being a bound and becomes a viewport.
That one change forces a camera, and nothing else.

Both comparators already implement exactly that. Umbriel `ScrollingLayout::arrange`, main
axis:

```cpp
int runningColumnX = centeringOffset(viewportPrimary);
...
const int primarySize = columnWidth(columnIndex, viewportPrimary);   // run: own extent
const int primary = (v ? usable.y : usable.x) + edgePad + runningColumnX
                  - lround(m_scroll);                                // prefix sum - camera
```

and cross axis, in the same function:

```cpp
const double totalWeight = columnTotalWeight(column);
const int startGapPx = lround(max(0.0, column.topGapWeight) / totalWeight * stackCross);
int crossSize = lround(weight / totalWeight * stackCross);            // share: normalised
```

`topGapWeight` shows the cross axis also needs a *spacer child* — one that consumes a share
without holding a window — which the tree wants too for empty slots. `vertical()` swaps
which axis is which. argen reaches the same shape from the other side: `Scrolling.zig`
accumulates `x += col_w + ip` from per-column pixel widths, then derives the camera from the
focused column's `x0`/`x1` — pixel lengths instead of fractions of the viewport, a variant
of the same rule.

What the unification buys, restated from earlier sections:

- **Directional move (§5.10) gets one meaning across two rules.** `share` and `run` are both
  ordered, so "move left" is "reorder in the sibling list"; only the rule decides whether
  geometry follows from weights or lengths. `place` is the one unordered case, where move
  is a different verb (set a position).
- **T2 drag (§5.12) is one mapping with three branches.** Drag on a `run` axis edits that
  child's length; on `share` it edits two weights; on `place` it edits the box. Same grab
  state, same clamping.
- **Tab groups unify** with tree leaves and scrolling rows: a slot holding a list of windows,
  one visible. Umbriel already does this in both places (`column.tabs.unitCount`, stacking
  tab groups); argen already does it in `ContextWindow`.
- **A future tree layout is not a new algebra** — it is `share` on both axes, which would
  already exist.

What it does **not** absorb, stated plainly: scrolling's *policies* are functions over camera
and rects, not geometry rules — `centeringOffset`, `ensureVisible`, gesture rest offsets,
`columnBleed` (decorations overhanging the tile), and the clamp that keeps a wide column
from being focused off-screen. Those belong to the run node as parameters. The algebra gives
you `run`; it does not give you "rest flush with the viewport's trailing edge".

The cost: one node type with three rules risks becoming three algebras in a hat, with
illegal combinations to exclude and rule-specific invariants now checked in one place
(`Σw = 1` for share, camera clamp for run, usable clamp for place). That set is small and
property-testable — a better home for those bugs than N independent layouts — but complexity
is relocated, not reduced. What genuinely improves is testability: each rule asserts "the
children's boxes exactly cover / extend / sit inside the parent as claimed".

Recommendation for orrery: make the geometry core a per-axis fold with an explicit rule,
implement the three rules in L1 with property tests, and keep named layouts as presets —
attach policy, rule per axis, camera target. REQ-024's contract is unchanged; `params` grows
a rule and a camera. The strip stops being a special case and becomes the reason the rule
exists.

---

## 6. Tradeoff ledger

| Decision | Gains | Costs | What breaks first |
|---|---|---|---|
| Same language for config and implementation (gliver) | no translation layer; config can define new behaviour; one mental model | no validation, no stability guarantee for the config API; config errors can crash the WM; docs rot | the config API: any internal rename breaks user configs (gliver's contributor rules acknowledge this: "avoid APIs that break user configuration") |
| Config as replayed commands (argen) | config is idempotent-ish, inspectable, replayable, testable from a shell; every knob is documented in one man page | cannot express anything the command set lacks; multi-step logic lives in shell; no types beyond parse-time checks | the command set: any new capability needs a new verb, a parser arm, and a man page |
| Open surface / arbitrary eval (gliver) | maximum power and debuggability; introspection is free | no safety, no discoverability, no bounded resource use; races with the event loop; anything can crash the session | the session: a bad `eval` is one keystroke from a dead WM |
| Closed surface / query protocol (argen) | scriptable, safe, picker-friendly, generatable clients, stable ids | no scripting *inside* the WM; no plugins; no hooks; experiments become proposals | the protocol: new ideas are gated on `cmd.zig` |
| Stored geometry + real containers (gliver) | spatial commands, frame manipulation, empty frames, tabbed stacks | invariants across resize/move; layout code mutates foreign objects; drift bugs | `container-usable-*` consistency |
| Derived geometry + ordered list (argen) | reflow is a pure function of order; layouts are small and obviously correct; column ops are list ops | no directional commands; every layout re-implements resize math; layout is closed | adding spatial navigation later |
| Per-output workspaces (gliver) | independent screens; grid; sync is a choice | cross-output task continuity needs a module; two windows can't share a task | user confusion when "the same workspace" differs per output |
| Global contexts (argen) | task continuity by construction; per-context per-output memory | cannot show two contexts at once; cannot use output A for task X and B for task Y | multi-task-at-once workflows (orrery OQ-1) |
| Hooks as the extension seam (gliver) | any module can observe/react; layouts compose with borders, tabs, statusbar | implicit control flow; ordering hazards; re-entrancy guards appear (`*workspace-group-syncing?*`) | tracing "why did this window move" |
| Closed layout union (argen) | uniform parameter addressing from CLI/keys; testable units | new layout = core change; per-layout capability drift (`resize`/`scroll` optional) | layout feature parity |
| In-process UI (gliver) | prompts, pickers, and labels can call back into the WM with full context; no IPC round trip | owns a lot of code (~gleui); draws a bar that must be maintained | rendering/crash surface inside the WM |
| External UI (argen) | tiny code; user picks their bar/picker; each piece is replaceable | every interactive flow is a subprocess; prompts cannot be parameterised by the WM; feedback is a redraw away | interaction latency and shell quoting |
| One thread, blocking poll (argen) | no locks; deterministic ordering; simple reasoning | one slow handler stalls input; IPC work is serialised with input | a pathological command (e.g. large `--watch` snapshot) |
| REPL on a second thread (gliver) | interactive even while the WM is busy; Geiser tooling | unsynchronised mutation of WM state; the manage queue is shared | concurrent edit during a manage sequence |
| Mailbox + manage_dirty (orrery) | explicit hand-off, REPL edits land inside a manage sequence by construction | one round trip per edit; state reads must also go through the mailbox (ADR-002 "negative") | reading state directly from the REPL |

---

## 7. What is genuinely different in kind (not just feature lists)

1. **Where interaction happens.** gliver: inside the WM (palette, prompt, eval). argen:
   outside the WM (fuzzel, jq, shell). This determines who owns transient interaction
   state, and it is why gliver can implement `#:interactive` arguments while argen needs
   the `+n/-n` value syntax to keep parameterisation bindable.
2. **What a query is.** gliver: a function call whose printed result you interpret.
   argen: a rendering contract (`list`/`get`, `--json`, `--watch`) that external tools
   consume. The second is a compatibility promise; the first is not.
3. **What a window's absence means.** gliver: the window is in another workspace (one
   place, always). argen: the window may be in several places, or nowhere (orphaned, still
   reachable by `window list` and re-attachable). orrery's spec invariant ("every window
   reachable") is argen's model plus an explicit recovery verb — argen ships that verb as
   an `example/init` binding (`Super+Control+D` adopts all orphans) rather than as a
   first-class "where did my window go" UI.
4. **What a layout is.** gliver: an event participant. argen: a pure-ish transformer of
   an ordered list into rectangles. Only the second is unit-testable in the shape
   REQ-024 wants.

---

## 8. Bearing on orrery

Proposals, not decisions. Each names the artefact it would touch.

**QUE-002 (REPL socket vs command protocol).** The comparison suggests the question is
false as posed. argen spends ~2.4k lines on IPC + commands + queries largely because Zig
has no REPL, no printer, and no dynamic dispatch: it hand-writes an argv parser per verb
(`cmd.zig`) and a JSON writer per query (`query.zig`). In Lisp the parser collapses to
"read a form", dispatch to a command table you already need for key bindings, and JSON to
a library over printed plists. The expensive half of argen's IPC is a cost orrery does not
have to pay. What does *not* come free is the part worth keeping: a stable, documented,
picker-shaped **query** contract and stable ids. A cheap shape:

```
commands  (defcommand name (args…) docstring)  ->  one table
          key binding  : (name . args)
          REPL         : (call-in-wm …) or (name args…)
          socket       : argv → same table, status + payload back
queries   (defquery name …) returning a plist   ->  text lines | JSON
                                              ->  optional --watch snapshot diff
```

That keeps one grammar and one doctable, makes `argenctl`-style shell composition
possible without a second implementation, and leaves the REPL as the power tool. Socket
access should stay opt-in and owner-only (argen `umask 0o077` + `chmod 0700`).

**Modelling (REQ-006, REQ-007).** argen's contexts × outputs matrix with a many-to-many
`context-window` join is the model the spec already describes: contexts global, one
current, per-output order and layout remembered per context, attach as a relation rather
than a move. Two details worth copying: (a) `ContextOutput` outlives its output, so an
unplug/replug restores order from window ids (`window_memory`) — better than gliver's
whole-workspace-per-output-name cache, because it survives windows coming and going;
(b) a per-context focused output, so returning to a task returns you to the right screen.

**Structure within an output (REQ-009..013).** The single biggest fork. argen's "one
ordered list per (context, output) + optional column tags + layout computes rectangles"
satisfies master-stack, monocle, columns, 2×2 and scrolling with five small modules and
no container bookkeeping. gliver's containers buy directional navigation and frame
surgery, which the spec does not ask for (`OQ-1` mentions tags, not spatial commands) and
which nothing in the layout list needs. Recommendation: take argen's derivation, and keep
one stored rectangle per window purely as *cache/observation* (needed anyway for
`--json` geometry, labels and clipped-window classification). That cache is the published
plan of §5.11: one structure serving layout application, direction queries, hit-testing
and JSON. It also unblocks §5.10: `focus left/right/up/down` becomes a pure function
`(windows, rects, current, direction) -> window` over the last plan — deterministic,
unit-testable, and no stored geometry to keep consistent. Directional *move* should be
deferred, because it needs a per-layout decision about what "left" means (§5.10). Window
resize likewise stays a layout parameter; if pointer drag is wanted, take Umbriel's
`ResizeGrab` shape (T2 in §5.12), not per-window rectangles.

**Layout contract (REQ-024).** Widen orrery's `(count area) → rects` to argen's shape:
`(ordered windows, area, parameters, border width) → rects + visibility`. Keep it a
function in L1, but let it return a `(window . rect)` plan rather than a bare list, so
columns/stacking can be expressed and so the applier stays dumb. Model per-layout
parameters as a plist keyed by name with a declared schema (`(:primary-ratio :float 0.5)`),
which gives argen's "`layout set <key> <value>` works for every layout" property while
staying inside Lisp. That contract also admits a nested split tree as one implementation —
structure plus weights in, rects out, no stored geometry (§5.13.1) — which is the only
serious candidate for getting propagation and a single meaning for directional move
without leaving the derived model.

**Extension seam (ADR-003).** gliver's hook-per-layout design is the cautionary tale: it
makes layout behaviour implicit and forces each layout to duplicate its parameter
accessors. Use explicit transitions plus a small, documented command table; add hooks only
where an observer (bar, labels) genuinely needs to react. `*manager-tick-hook*`-style
per-iteration hooks are a polling cost gliver pays and orrery should not.

**Failure and threading (ADR-002, REQ-021).** Confirms ADR-002. Both comparators show the
pitfalls the mailbox avoids: gliver mutates from a REPL thread with no lock and loses the
session on an uncaught handler error; argen escapes this only by having one thread and no
eval. Keep `call-in-wm` mandatory for state reads as well as writes, and keep the socket
handler traffic in L4, never touching WM state directly.

**OQ-2 (closing a context with windows).** argen's answer: hide them, destroy the
`ContextWindow`s, leave the `Window`s alive and detached; recovery is `window list`
+ `attach`. That satisfies "never closes a client window" and "remains reachable", but it
is a poor user experience. orrery should choose a policy (move to previous context, or
refuse) and, separately, provide a first-class "orphaned windows" view. Alternatively
`OQ-3` (persistence) makes orphans rare.

**OQ-4 (scratchpad scope).** Neither comparator has scratchpads; both have the raw
material argen-style (float + a rule that routes to a context) or gliver-style (a
dedicated container). A global scratchpad implemented as a hidden single-window context
falls out of the context model for free — worth noting before inventing a new entity.

**OQ-1 (tags later).** Neither has a working tag/multi-view model. gliver's
`workspace-tag-mask` is an identifier, not a view; argen has no notion. Attach covers
"shared tool visible in the current task"; it does not cover "show task A and task B side
by side". Leaving `OQ-1` open is right; the model above does not block either answer,
because attach is a set membership, and a tag view would be "current set of contexts"
instead of "current context".

---

## 9. What this note did not verify

- Neither WM was run. All behaviour claims come from source and docs.
- gliver's `window-float-toggle` is a stub (`log-warn "Not implemented yet!"`), and its
  `window-rules` float/focus actions are stubs or TODOs; both are listed as open items in
  `doc/roadmap.org`. Statements about gliver's tiling model are therefore about the code
  as written, not a shipped behaviour set.
- argen's `--watch` cost per loop iteration (full snapshot + string compare) was not
  measured; `emitFrames` runs on every wakeup.
- Only the four protocol XMLs in `argen/protocol` and the river version gliver vendored
  (pointer-binding v4) were read; river-version differences between the two checkouts may
  explain some feature gaps.
