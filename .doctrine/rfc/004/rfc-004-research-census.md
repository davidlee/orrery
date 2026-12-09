<!--
Provenance: research artefact for RFC-004 (Evidence). Tier-5 material: a
confined researcher subagent produced this on 2026-12-09 by reading the source
tree named in its own preamble. Every claim carries a file:line; the author
marks its own inferences. Not independently re-verified, except where
rfc-004-disposition.md says a claim was checked.
Objective observations only: no recommendation lives in this file.
-->
# Doctrine backlog + RFC census for an "what can orrery learn from XMonad" RFC

Read-only survey of `/workspace/orrery/.doctrine`. Nothing was modified.

## Method (and its limitation)

No shell was available in this run, so `doctrine backlog list` / `doctrine show`
could not be executed. I mined the same data the CLI synthesises, read directly
from both storage tiers:

- structured tier: `.doctrine/backlog/<kind>/<NNN>/backlog-<NNN>.toml`
  (`id`, `slug`, `title`, `kind`, `status`, `resolution`, relations);
- prose tier: the sister `backlog-<NNN>.md`.

Enumeration of ids came from the repository's own git mirror
(`github.com/davidlee/orrery`, trees under `.doctrine/backlog/*`) cross-checked
against the local checkout by probing. **The local checkout is ahead of the
mirror**: `IMP-116`, `IMP-117`, `IMP-118` and `IDE-025`, `IDE-026` exist only
locally (verified by reading them). Local maxima probed and confirmed:
improvement 118, idea 026, issue 028, chore 030, risk 013.

Residual risk: an item that exists only in the working copy at an id *below*
the mirror's maximum would not appear in the mirror listing and could be missed
by this census. Ids below those maxima were not exhaustively probed
individually. Everything in the tables below was opened and read, so every row
is direct evidence from its own toml (status) or toml+md (summary/decision).

`status` values seen: `open`, `triaged`, `started`, `closed`+resolution
`promoted`, `resolved`+resolution (`done`, `fixed`, `mitigated`, `duplicate`,
`wont-do`, `obsolete`).

---

## 1. Census by theme

Statuses: `open` / `triaged` / `started` / `resolved:<resolution>` /
`closed:promoted`.

### A. Composable layout policies, layout modifiers, layout algebra

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-007 | Arrangement core: layout tree, rules, evaluator and published plan | resolved:done | Implements ADR-004 for a flat root: immutable tree, pure edits, rules as traits, recursive evaluator, plan. |
| IMP-009 | Nested containers: tree edits, collapse, insertion hint and directional move | resolved:fixed | Second ADR-004 cut — nested containers, `normalise` in full, pending insertion hint, rule-axis directional move. |
| IMP-010 | Min-size-aware share: rules honour client `dimensions_hint` | open | Share rules should clamp against client minimum sizes rather than raw fractions. |
| IMP-018 | `tree-cycle-weight`: step a child's weight through a preset list | open | A weight-preset verb, i.e. cycling magnitude the way `cycle-rule` cycles rules. |
| IMP-021 | Tree edits: separate whole-tree edits from window-targeted edits | resolved:fixed | Split root-level edits from window-targeted ones; no implicit "NIL means root". |
| IMP-023 | Rule params: rule-owned keys or per-rule saved params across rule switches | resolved:done | Slots now keep one params entry per rule (DEC-206/207); fixes cross-rule key collisions. |
| IMP-026 | Rule geometry: axis accessors for share/master-stack; minimum share as explicit parameter | open | Give rules honest per-axis accessors and make minimum share a declared parameter. |
| IMP-035 | Rule-author API: decide whether handler defaults and master-and-stack belong in the facade | open | Where the rule-authoring surface lives (facade vs internal package). |
| IMP-051 | Geometry algebra: one per-axis fold with share/run/place rules; named layouts as presets over it | open | Collapse the rule set into one algebra (fold over an axis with share/run/place) with named layouts as presets. |
| IMP-055 | Rule params declared: name, type, default, range, so set-param validates and a query can enumerate them | open | Machine-readable parameter declarations, enabling validation and introspection. |
| IMP-080 | master-stack: master right or centre, configurable newcomer-becomes-master | resolved:done | One `master-stack` with a `:left-max` (k) param covering left/centre/right, plus `adjust-left-max` and a new `:first-in-focused` admission. |
| IMP-101 | Scrolling, minimal: a root-only `run` rule, a cell-owned camera | resolved:fixed | Scrolling shipped as a root-only `run` rule plus a camera that scrolls focus into view. |
| IMP-102 | Scrolling on multiple outputs: off-strip windows bleed onto an adjacent output | open | Clipping/bleed bug for scrolled strips across outputs. |
| IMP-105 | Rule kind: a defining form that registers a rule, its docs and stability mark, and joins the cycle (REQ-040) | open | A `define-rule`-style front door: registers the rule so `cycle-rule` offers it, with docs and stability mark. |
| IMP-107 | Policy kind: placement policies become functions under a contract; built-in keywords become entries (REQ-041) | open | Turn `*new-window-policy*`/`*entry-policy*` keyword sets into a policy kind — functions under a stated contract. |
| IMP-116 | A bar for every window under a non-tabbed rule (opt-in per context, absent when fullscreen) | open | Chrome drawn per window driven by the rule, not only by `tabbed`. |
| IDE-003 | Panes: containers with a capacity; master layouts as composed trees instead of positional rules | open | Express master layouts as a composed tree (master pane with a *capacity* + stack) instead of a bespoke rule. |
| IDE-005 | Smart gaps and borders: drop gaps and borders when one window is visible | open | A layout modifier that reacts to child count. |
| IDE-021 | Accordion rule: the focused child fills the container, its siblings fold to strips in child order | started | A focus-dependent rule (XMonad's accordion as a rule). |
| IDE-024 | Tiled composition: a tree leaf that names a whole context | open | A leaf in a tree that stands for a whole context — composition of workspaces as structure (RFC-003 outcome: settled as a shape, not scheduled). |

### B. Rule explainability, rule-contract and plan diagnostics

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-024 | Rule-contract errors name the rule, contract and child, and keep the original condition | open | Rule failures must say which rule, which contract, which child, preserving the original condition. |
| IMP-045 | Warn when `bind` or `defkeymap` gets a target that names nothing | resolved:done | Load-time warning when a binding target resolves to nothing (supersedes RSK-010). |
| IMP-052 | Plan: record the evaluated area and distinguish on-screen, clipped and off-screen placements | triaged | Make the plan self-describing about what was evaluated and where each item landed. |
| IMP-055 | (cross-listed) declared rule params, enumerable by a query | open | Introspection surface: a query can list a rule's parameters. |
| IMP-086 | A parameter's parse can only say "did not parse", so a caller never learns which rule it broke | open | Parameter parse errors must name the constraint violated. |
| IMP-118 | Bar refinements: name the rule and child count, show minimise/maximise state, draw buttons | open | Puts the active rule's name and child count in the chrome — a visible "why is this laid out like this". |
| IDE-009 | Structure observability: ambient chrome that shows the tree, and tools to interrogate it on demand | open | Show the tree ambiently and offer on-demand interrogation (the `show-tree` config prototype is recorded here). |

### C. Command dispatch, propagation and the control surface

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-002 | Key bindings via `river-xkb-bindings-v1` | resolved:done | The binding layer: keys come from river's xkb bindings protocol. |
| IMP-006 | Modal and prefix keymaps | resolved:done | Modes/prefixes as first-class keymap machinery. |
| IMP-011 | A non-keymap value in a keymap variable stops every manage sequence | resolved:fixed | Defensive dispatch: a malformed keymap variable must not kill every subsequent sequence. |
| IMP-012 | Name the key and target when a press command fails | resolved:done | Dispatch errors identify the key pressed and the target that failed. |
| IMP-017 | Commands callable from any thread | open | Commands must be invocable off the WM thread (mailbox marshalling). |
| IMP-019 | Keymap targets that carry arguments | open | Dynamic arguments on a *bound* key (the current weight, a mark, a picker choice). |
| IMP-044 | Transparent root keys in a mode (`:through`) | open | A mode that lets unmatched keys fall through to the root map. |
| IMP-056 | Control surface: one command table behind keys, REPL and socket; text/JSON queries; relative deltas; owner-only socket | resolved:done | One command table serves key, REPL and socket; `orrery commands` enumerates; `orrery NAME ARG…` calls. |
| IMP-083 | Command discoverability: `orrery help`, and a usage line that points at it | open | Discoverability on top of the command table. |
| IMP-085 | A non-string argument to a string parameter answers "internal", not "bad-arguments" | open | Error classification in the command layer. |
| IMP-090 | Focus commands called through the control socket while a switch is pending | triaged | Ordering/`pending-switch` hazard for socket-dispatched focus. |
| IMP-113 | Commands resolve the cell that shows their window: classify the current-cell sites | open | Every command must resolve *which cell* a window is shown in; RFC-003 outcome orders this first. |
| IDEA-022 | M-x: run any command by name through the socket, with the picker as its argument surface | started | A palette over the command table (explicitly a pipeline over `commands`/`NAME ARG…`). |
| RISK-010 | No check that each shipped keymap target names a command or keymap | resolved:duplicate | Duplicate of IMP-045. |

### D. Navigation policy: geometric vs structural

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IDEA-007 | Selection extension: grow the container selection across neighbouring windows by direction; `set-rule` groups it | triaged | Span gesture over siblings; RFC-002 settles that arrows extend in *sibling order, not plan space*. |
| IDEA-008 | Directional focus between containers at the selection's level (i3 `focus left/right` with a parent focused) | open | The structural-neighbour question: a neighbour of a *container*, not of a window. |
| IDEA-016 | Overview: show every window of the current context zoomed out, pick one to focus | open | Zoom-out pick surface (geometric attention). |
| IMP-028 | Swap the focused window with any other window, across containers (last focused, or a marked window) | resolved:done | Explicit cross-container swap with designators. |
| IMP-047 | Container selection: select a window's parent and child (i3 focus parent/child), drawn as a frame | resolved:fixed | Selection raised to ancestors and lowered to children. |
| IMP-049 | History traversal commands: MRU window switching across contexts, per application and per output | open | Recency-based navigation as filters over occurrence history (RFC-002 parks it post-v1). |
| IMP-058 | Selection names its container by id, so it survives tree edits | open | Durable selection identity across edits (RFC-002 tension 3 names it as *the* clean answer). |
| IMP-076 | Move and swap the raised selection: the container, not only the focused window, takes the verb | triaged | The selection as verb subject for placement. |
| IMP-077 | Move a container, with every window in it, to another context | resolved:fixed | Container-level context transfer. |
| IMP-079 | Wrapping sibling swap: `swap-next`/`swap-previous` wrap at their container's ends | resolved:done | Sibling stepping wraps. |
| CHORE-010 | One helper for the neighbour along axis-step: `step-toward`, `trade-edge`, `swap-position` | resolved:wont-do | Consolidating neighbour helpers was declined. |
| RISK-011 | A selection kept across `edit-tree` points into the unstamped tree when the edit makes a container | resolved:done | Stale-tree stamp on the selection. |

### E. Extension-owned state and extension lifecycle

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IDEA-023 | Extensibility as a design goal: orrery as part product, part SDK | triaged | The umbrella: config should be able to define policy, define and register a custom layout cycled by a binding, override defaults, set per-context layouts. |
| IMP-069 | Per-occurrence metadata on the child (deferred until a state really differs by context) | triaged | Extension-owned state on the occurrence record, deliberately deferred. |
| IMP-084 | Windows carry extension attributes: external tools set key/value tags, socket sets them, queries list them | started | Extension-owned state on the *window*; RFC-001's named gap. |
| IMP-104 | Stability marks on every exported name, listed at the REPL (REQ-046, REQ-044) | open | A stability/API-lifecycle contract on exports. |
| IMP-106 | Restore a saved tree whose rule or policy is no longer defined: fall back to a built-in and report | open | Loading a session whose extension vanished (PRD-003 invariant). |
| IMP-108 | Context setups: per-context default rule and keymap, by name or template (REQ-043) | open | Per-context extension scope. |
| CHORE-029 | Author the Extension API tech spec under SPEC-001 (PRD-003 gap 3) | open | The governed spec for the extension surface. |
| CHORE-030 | Config in its own package: move `init.lisp` off `in-package orrery`; file each `::` reach as a gap | open | Each internal reach in config marks a missing extension point (DEC-223). |
| IDEA-017 | Sticky windows: a window shown in every context, such as a pinned floating clock | open | Presentation-vs-membership split for persistent windows (RFC-003 §9 "pinning has two independent concerns"). |

### F. Purity, transactions, undo, simulation, replay

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-008 | State-change feed for external programs (REQ-026) | open | The *event-out* surface: subscribers get a stream, not a snapshot (carries the control client's replacement with a `subscribe` mode). |
| IMP-029 | Stable container ids: a container keeps its identity across tree edits | resolved:done | Container identity survives immutable-tree replacement — the precondition for any replay/diff/undo story. |
| IMP-052 | Plan: record the evaluated area and distinguish on-screen, clipped, off-screen | triaged | Plan-as-explanation; also what a replay/diff consumer would need. |
| IMP-099 | Commands are atomic: snapshot the WM's cells, seats and context list before a command and put them back on unwind | open | Transactional commands — snapshot/rollback around a command. The nearest thing to undo in the corpus. |
| IMP-103 | Animation: a pure motion layer over the plan — time in, a frame's operations out | triaged | Purity at the presentation layer: an animation as a pure function of plan + time. |
| RISK-004 | With the debugger disabled, nothing chooses `skip-event`: an error outside containment ends the session | open | Debugger/skip-event policy — the "run it under a harness" story. |

**There is no undo, no event-log/replay, no event-sourced state and no
time-travel item anywhere in the backlog.** This is a genuine gap, not an
omission of the census (verified against all 118 improvement, 26 idea, 28
issue, 30 chore and 13 risk slugs; "undo" appears only inside IMP-099's
rollback framing).

### G. Property-based and state-machine testing

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-013 | Test commands: one recording log | open | One recording log for commands issued in tests. |
| IMP-014 | Integration helpers: one await convention | open | A single await/settle convention for integration tests. |
| IMP-015 | Binding tests: one session fixture | open | One shared session fixture for binding tests. |
| IMP-022 | Headless harness: split river lifecycle from observation; encode nesting order in `with-session` | open | The headless harness that makes behavioural WM tests cheap. |
| IMP-036 | Tests independent of the default config | resolved:fixed | Each test binds its own keymap/variable — the origin of STD-001. |
| IMP-063 | Perturbation run in parallel: one child per perturbation at once, not in series | open | POL-002's perturbation matrix run concurrently. |
| IMP-087 | Test suite wall-clock: measure, budget, and stop the growth | resolved:done | Test-suite budget regime (feeds CHORE-027/028). |
| IMP-110 | Gate the test-body warnings: lint compiles `orrery/tests` but never loads it | resolved:fixed | Static gate over test bodies under POL-001. |
| CHORE-019 | Default-perturbation run has no rows for split-mode and group-mode | open | POL-002 coverage gap in the perturbation matrix. |
| CHORE-027 | Unit suite at its 5 s budget after SL-017's saver and restore tests | open | Unit-suite budget. |
| CHORE-028 | Integration suite over its 75 s budget after SL-017 and SL-018 headless cases | open | Integration-suite budget. |
| ISSUE-018 | Assertions of the form `(is (not (nth-value 1 …)))` are FiveAM no-ops | resolved:fixed | Silently-passing assertions removed. |
| ISSUE-024 | `chrome-fills-do-not-overlap` fails at 1000 trials on some seeds; its band-reach guard is seed-marginal | triaged | Property test whose generator/guard is seed-sensitive — the live property-based-testing complaint. |
| ISSUE-028 | Integration tests leak foot clients: they outlive their headless river and pile up across runs | resolved:fixed | Test-process lifecycle leak. |
| ISSUE-017 | Parallel perturbation run can exhaust the 32 Wayland socket names in the shared `XDG_RUNTIME_DIR` | resolved:obsolete | Test isolation of Wayland sockets. |

Property-based testing *itself* is not a backlog item — it is already an
accepted practice inside IMP-007/IMP-009 (`normalise` idempotence, every window
exactly once, partition checks, random edit sequences). No item proposes a
state-machine/model-based test harness; the closest is IMP-022 (headless
harness) and IMP-099 (snapshot/rollback), which are its preconditions.

### H. Workspace and context composition

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-003 | Contexts: named task workspaces, windows attachable to several | resolved:fixed | Named contexts replace numbered workspaces; a window may belong to several. |
| IMP-004 | Multiple outputs | open | The `(cell . window)` third field / cross-output arbitration lives here (RFC-003 outcome #1). |
| IMP-062 | Bar shows contexts: publish them as workspaces over `river-workspace-v1` | resolved:done | Contexts are published to the shell as workspaces. |
| IMP-095 | Reorder contexts: move the current context up or down the sequence | resolved:done | Sequence editing. |
| IMP-108 | Context setups: per-context default rule and keymap (REQ-043) | open | Per-context defaults — composition of context + layout + keys. |
| IDEA-013 | Borrow: a transient occurrence, dropped when the user switches away (RFC-001 rec. 3; first answer to PRD-001 OQ-1) | open | Temporary occurrence of a window in another context. |
| IDE-024 | Tiled composition: a tree leaf that names a whole context | open | Composing contexts *as structure* (cross-listed with A). |

### I. Scratchpads, pads, pinning

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IDEA-015 | Scratchpads: named sets of hidden windows, toggled over the current context | open | The scratchpad idea in its classic form; RFC-003 outcome routes it through IMP-114. |
| IDEA-013 | Borrow (cross-listed) | open | The transient-visit relative of a scratchpad. |
| IMP-114 | Display overlays: a pinned layer and one pad slot, shown through floats only; contexts outside the sequence | open | The settled mechanism: pinned layer + one pad slot as contexts outside the sequence, shown via their floats. |
| IDEA-017 | Sticky windows (cross-listed) | open | Persistent presentation across contexts. |
| IMP-093 | Floating containers: a floating entry holds a container, laid out in its box | open | A float whose content is itself laid out (RFC-003 outcome step 2). |

### J. Window rules and admission policy

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-033 | Window rules: match a window by app-id, title or other attribute to set its style (rings, tab colours) and later other properties | open | The window-rule predicate layer. |
| IMP-091 | Floating interaction: modifier-drag move and resize, dialogs and parented windows float by default | open | Admission rules for dialogs/parented windows + pointer interaction. |
| IDEA-012 | Orphan landing context: a setting that names one context where orphaned windows are attached automatically | open | Admission fallback for unmatched windows. |
| CHORE-024 | SL-017's saved `new-window-policy` type must admit `:first-in-focused` (SL-019) | resolved:done | The new admission value from IMP-080 was made persistable. |
| IDEA-017 | Sticky windows (cross-listed) | open | Pinning = persistent presentation + admission policy. |

### K. Tree and zipper-style editing

| ID | Title | Status | One-clause summary |
|---|---|---|---|
| IMP-021 | Tree edits: whole-tree vs window-targeted (no implicit NIL-means-root) | resolved:fixed | (cross-listed) |
| IMP-029 | Stable container ids | resolved:done | (cross-listed) — the identity a zipper would focus on. |
| IMP-048 | Insertion hint as a selection kind: move DEC-025's hint onto the selection mechanism (CPT-005) | open | Unify insertion hint with the selection mechanism. |
| IMP-058 | Selection names its container by id (cross-listed) | open | Durable focus across edits. |
| IDEA-010 | Revisit auto-collapse: drop it, or make compaction an explicit action, once structure is observable | open | Whether implicit tree-normalising is wanted at all. |
| CHORE-006 | One definition of the most recently focused child: `entry-anchor` and `active-child` | resolved:done | De-duplicated the "which child is current" predicate. |

**No zipper or cursor-lens vocabulary exists** in the corpus (no item, no
concept named zipper). The tree API is value-based with explicit edit targets
(ADR-004, IMP-021) plus stable ids (IMP-029) — that is the substitute.

---

## 2. What the resolved items actually decided (do not re-litigate)

| ID | Resolution | What it settled |
|---|---|---|
| IMP-002 | done | Bindings come from `river-xkb-bindings-v1`; orrery does not own the key grab. |
| IMP-003 | fixed | Named contexts (not numbered workspaces); a window may belong to several contexts; focus history factored through `seat-focus-history` for later scoping. |
| IMP-006 | done | Modal and prefix keymaps are the binding mechanism (a mode is a layer; `:sticky`, `:exit`, `:eat`). |
| IMP-007 | done | ADR-004's core: immutable tree, pure edits, rules-as-traits, recursive evaluator, published plan — *not* a `(count, area) → rects` function. |
| IMP-009 | fixed | Nested containers, full `normalise` (prune empty; keep a non-transparent single child), pending insertion hint, directional move along the rule axis. |
| IMP-011 | fixed | A bad keymap variable no longer aborts manage sequences. |
| IMP-012 | done | Press failures name the key and the target. |
| IMP-020 | done | Active-child recomputation made not-quadratic per container. |
| IMP-021 | fixed | Root edits and window-targeted edits are separate verbs; NIL no longer silently means root. |
| IMP-023 | done | Slots keep **one params entry per rule** (DEC-206, DEC-207; ADR-004/SPEC-002 amended via REV-024). This is the answer to "who owns rule parameters". |
| IMP-028 | done | Cross-container swap with designators (last-focused / marked window). |
| IMP-029 | done | Containers carry stable ids that survive tree edits (chrome, feed, selection all depend on it). |
| IMP-036 | fixed | Tests must not read the default config — became **STD-001**. |
| IMP-045 | done | Binding a target that names nothing warns at load (RSK-010 closed as its duplicate). |
| IMP-047 | fixed | The selection can be raised to a parent and lowered to a child (CPT-005 + DEC-073/DEC-081). |
| IMP-056 | done | One command table behind keys, REPL and socket; queries as one-line/JSON/`--watch`; owner-only socket. **This is orrery's command registry; it exists.** |
| IMP-057 | done | Orphaned windows are a first-class view + command (every reachable window has a verifier). |
| IMP-059 | done | The minter can be seeded with ids kept across restart (IDE-014's precondition). |
| IMP-060 | done | Window-by-id lookup for the feed and control interface. |
| IMP-062 | done | Contexts are published as workspaces over `river-workspace-v1`. |
| IMP-077 | fixed | A container, with every window in it, can move to another context. |
| IMP-079 | done | Sibling swap wraps at its container's ends. |
| IMP-080 | done | One `master-stack` with `:left-max` k (0 = left, all = right, else centred), `adjust-left-max`, and `:first-in-focused` as the admission answer. Explicitly **rejected** a per-container `:newcomer` param for now. |
| IMP-087 | done | The test suite has a measured wall-clock budget that new work must respect. |
| IMP-095 | done | Contexts can be reordered in the sequence. |
| IMP-101 | fixed | Scrolling = root-only `run` rule + cell-owned camera that scrolls focus into view at the near edge. |
| IMP-110 | fixed | Lint statically gates test bodies (POL-001 applies to tests). |
| IDEA-004 | closed:promoted | Container selection idea promoted into slices (SL-012..014 / IMP-047). |
| CHORE-006 | done | One definition of "most recently focused child". |
| CHORE-010 | wont-do | Consolidating the axis-step neighbour helpers was **declined** — do not propose it again. |
| CHORE-024 | done | `:first-in-focused` admitted into the persisted `new-window-policy` type. |
| ISSUE-017 | obsolete | Socket-name exhaustion — obsolete (superseded by later harness changes). |
| ISSUE-018 | fixed | Vacuous `(not (nth-value …))` assertions removed. |
| ISSUE-028 | fixed | Test clients are reaped with their headless river. |
| RISK-003 | mitigated | Runaway recursive rule (stack exhaustion) is contained rather than fatal. |
| RISK-010 | duplicate | Folded into IMP-045. |
| RISK-011 | done | Selections are stamped against the tree they were made in. |

---

## 3. The five surfaces you asked about explicitly

| Surface | Existing rows | State |
|---|---|---|
| **Command registry / table** | **IMP-056** (resolved:done — the table itself, `orrery commands`, socket call), **IMP-083** (open — `orrery help` + usage line), **IDE-022** (started — M-x palette as a pipeline over it), **IMP-019** (open — *dynamic* arguments on a bound key), **IMP-090** (triaged — socket dispatch during a pending switch), **IMP-085** (open — argument error classification), **RISK-010** (duplicate of IMP-045). | The registry exists and works. Open work is discoverability, arguments, and edge-case dispatch, **not** the table. |
| **Event feed / subscriptions** | **IMP-008** (open; REQ-026) — the only row. It explicitly carries the control client's replacement, a long-lived `subscribe` mode with reconnection, distinct from request-reply (DEC-119: "a feature that needs more replaces the client"). `--watch` re-emission is scoped inside IMP-056. | The event-out vocabulary is held in PRD-001 OQ-8; nothing proposes internal event sourcing. |
| **Undo** | **None.** IMP-099 (open) is snapshot-and-restore *on unwind*, not undo. IMP-029 (done) gives the identity an undo would need. | Absent from the corpus. |
| **Restart / persistence** | **IDE-014** (triaged — remember context names and window membership; seed the minter), **IMP-059** (resolved:done — seeding), **IMP-106** (open — a restored tree whose rule/policy no longer exists), **IMP-114** (open — the save-format change RFC-003 outcome names: "IMP-114 adds a flag, the pinned context and the pad slot"). Slices SL-017/SL-019 built the saver/restore. | Persistence exists; extension-robustness and the new entities are open. |
| **Testing strategy** | IMP-013, IMP-014, IMP-015, IMP-022, IMP-063 (open); IMP-036, IMP-087, IMP-110, ISSUE-018, ISSUE-028 (done); CHORE-019, CHORE-027, CHORE-028 (open); ISSUE-024 (triaged, seed-marginal property test); RISK-004 (open, skip-event/debugger policy). Governing: **STD-001, STD-002, STD-003, POL-002**. | Strategy is settled and enforced by standards; what's open is harness ergonomics and budgets. A model-based/state-machine harness is **not** proposed anywhere. |

---

## 4. Does anything already propose an XMonad-style composable layout wrapper / rule combinator?

**No item proposes an XMonad `LayoutClass`-style wrapper stack** (`ModifiedLayout`,
`LayoutHints`, layout transformers composed as a chain). What exists is closer
to a *rule-with-parameters + composed tree*, and it is a live design tension in
the corpus:

- **IDE-003** — *open*. "Panes: containers with a capacity; master layouts as
  composed trees instead of positional rules." This is the closest proposal:
  a master pane *any rule* + capacity, expressed as structure rather than as a
  bespoke rule, giving multi-master, per-pane rules, and dividers as plain
  weights. IMP-080's md names IDE-003 as "the structural answer" for centred
  master and then **declines it** in favour of the `:left-max` param.
- **IMP-051** — *open*. "Geometry algebra: one per-axis fold with share/run/place
  rules; named layouts as presets over it" — a *unifying algebra* rather than
  a wrapper combinator.
- **IMP-105 / IMP-107** — *open*. Rule kind and Policy kind: registering
  something (a rule, a placement policy) under a contract so it can be cycled,
  documented and marked for stability. This is the nearest thing to a
  first-class "layout component" registry, but it is a *declaration* surface,
  not a wrapping/transformer algebra.
- **IDE-023** — *triaged*. Explicitly wants config to "define a custom layout,
  and register it with a binding that cycles through layouts" — the user-facing
  half of the XMonad story, without committing to a type.
- **IDE-024** — *open*. Composition at the *tree* level: a leaf naming a whole
  context. RFC-003's outcome settles this "as a shape, not scheduled" and
  **rejects** recursive presentation composition.

Two things to avoid re-proposing: IMP-080 already chose a parameter
(`:left-max` k) over a composed tree for master layout, and CHORE-010 was
declined. Neither is a rejection of composition in principle — IDE-003 remains
open — but a new RFC that presents "master layouts as composed trees" without
acknowledging IMP-080's decision would be re-litigating a settled one.

---

## 5. Existing RFC positions you must not restate (goal: no repeats)

- **RFC-001** *Entities, occurrences and projections* — hierarchy is a
  projection, contexts are entities, identity ≠ occurrence, "manipulating a
  projection is ambiguous — name the operations instead of guessing". It names
  its own gaps: window rules, query-derived membership, pinned windows and
  **windows carrying properties external tools can set** all reduce to one
  predicate layer (IMP-084 is that gap).
- **RFC-002** *Navigation and manipulation ergonomics* — **already compares
  orrery against i3, sway, xmonad and dwm**. Its positions, which an XMonad RFC
  must engage rather than repeat: four axes (attention, placement, composition,
  magnitude); "the selection is the verb subject"; **"the verbs are
  rule-dependent" and the rule wins** (master-stack ignores the master's weight;
  `tabbed` is `overlay` — rotate reorders tabs invisibly; `share-*` is the
  honest rule); "**i3 parity is not a goal** — orrery is layout-rule-first";
  resist a `move-selection-*` family and mode-carrying verbs; "generic *smart*
  navigation that infers intent from rules" is to be resisted; keys are a speed
  optimisation because the command table already reaches every command.
- **RFC-003** *Context, structure and presentation* — the architectural brief,
  and its **outcome (2026-12-08, interrogated with the user) is the binding
  direction**: layout roots and workspace-as-owner were **dropped** (a cell
  stays "one context on one output", ADR-005); mounts were **replaced twice**
  (overlays are display-level, floats-only → IMP-114; tiled composition is a
  tree leaf → IDE-024); elision precedence became a **fixed layer order**
  (tiles, floating, pad, pinned); the context owns its floating layer; if
  contexts are composed, **composition is tree-only and the embedded context's
  floats are not shown**; work order is IMP-113 → IMP-093 → IMP-114 → IDE-024.
  Anything an XMonad RFC proposes about scratchpads, pinned windows or
  workspace composition should be phrased against *that* order.

Also relevant to any "composability" claim: **ADR-004** (layout state is a
stored tree of containers with rules; geometry is derived into a published
plan), **ADR-002** (WM thread owns all state), **ADR-003** (layered source) and
**ADR-005** (contexts × outputs, one tree per cell).

---

## 6. Contradictions and stale-evidence flags

- **RFC-002 vs IMP-080.** RFC-002 (2026-12-07) lists IMP-080 as unimplemented
  ("two of REQ-009's three criteria are unimplemented", "Ready, unordered"),
  while IMP-080's toml reads `resolved / done`. Reading: IMP-080 was resolved
  after RFC-002 was written. RFC-002's "still thin" list is therefore **stale
  on IMP-080** (and RFC-002's Outcome does not mention it). Any RFC citing
  RFC-002's absences should re-check them.
- **RFC-003 brief vs its own outcome.** The brief's §2–§7 entity model
  (roots, workspaces, mounts) is overturned by the outcome section. Read the
  outcome; the brief's tables are historical.
- **IMP-058 (open) vs RISK-011 (done).** RSK-011's stamp handles a *shortening*
  or a replaced subtree; IMP-058 (id-named containers) is still open for the
  *lengthening* case (RFC-002 tension 3). Two different guarantees — not a real
  contradiction, but easy to mis-cite.
- **IMP-069 (triaged, child metadata) vs IMP-084 (started, window attributes).**
  Both are extension-owned state; IMP-084's md argues the *window*, IMP-069 the
  *child*, and IMP-084 says IMP-069 "proposes arbitrary metadata on the child".
  A new RFC touching extension state should take a side rather than assume the
  question is open.

## 7. Missing evidence / residual risk

- No shell, so `doctrine backlog list` itself never ran; counts come from the
  mirror's trees plus local probes (method note above).
- Relations (`needs`/`after`/`[[relation]]`) were only read incidentally; the
  dependency graph was not surveyed, so "what unblocks what" is not in this
  census.
- Slice/decision/spec ids cited above (SL-017, SL-019, DEC-206/207, DEC-223,
  REQ-040/041/043/046, PRD-003) came from backlog prose, not from reading
  those entities. If the RFC relies on a specific DEC or REQ number, open it.
