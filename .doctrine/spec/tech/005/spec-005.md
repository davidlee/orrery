# SPEC-005: Extension API

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

The **extension API** is what orrery offers to config and to the REPL: the
`orrery` package (the **facade**) and the **extension kinds** reached through
it. PRD-003 gives the product intent: orrery is part product, part SDK, and
config defines layouts, policies and context setups and overrides every
default without editing orrery's source. DEC-223 gives the model: an extension
point is a named kind, and every kind has one shape.

It is a component of the WM process (SPEC-001), beside the arrangement engine
(SPEC-002) and contexts and the display (SPEC-003). SPEC-001 owns the source
layers and the facade's place above them (ADR-003). Each kind's mechanism
belongs to the spec that owns it: rules to SPEC-002, commands and the command
table to SPEC-001 § Control interface, pads to SPEC-003. This spec owns what is
common: the facade's contract, the shape every kind must have, and each
kind's registration surface.

**Posture.** Most of the kind shape is not built. Each section says what holds
today and what is intended, and names the backlog item that builds it. A
slice that builds a kind amends this spec when it lands; until then the
intended parts are not verified.

```
 config package / REPL                       control socket
        │  exported names only                     │  command table
        ▼                                          ▼
 ┌──────────────────────── orrery (facade) ───────────────────────┐
 │ curated names from L0–L4  ∪  every orrery.commands export      │
 └────────────────────────────────────────────────────────────────┘
        │ a kind = defining form + registry + contract + mark + listing
        ▼
  rules · policies · commands · keymaps · context setups · style · classifiers
  (SPEC-002) (IMP-107) (SPEC-001)  (L4)      (SPEC-003 pads)  (*style*)  (L2)
```

## The facade

The facade is the `orrery` package (`src/packages.lisp`). It uses the six
layer packages and exports two sets:

- a curated list of names from the layers below the commands, and
- every name `orrery.commands` exports, computed at read time, so a command
  defined and exported in its layer is in the facade without a second edit.

`t/layers.lisp` pins the result in both directions: `*facade-exports*` is
the curated list, and `facade-exports-public-api` asserts that the facade
exports exactly that list and the commands layer's exports.
`every-command-is-in-the-facade` asserts that every command the commands
layer owns is exported.

**The facade is the whole public API.** Config, in its own package (PRD-003
OQ-3, CHR-030), needs only names the facade exports. The layer packages are
not public. That is the target (REQ-060), reached by promotion, not a rule
config must obey first. A prototype reaches past the facade on purpose
(`PROTOTYPE.md`, the config rung): `orrery::name` or `orrery.model:name`
works, and each reach marks a gap, either a missing extension point or a
promotion candidate (DEC-223, PRD-003 § 6). Promotion pushes down what the
prototype proved it needs, as an export or an extension point, until the
config needs none of its reaches.

Two rules follow; they closed IMP-035 and IMP-097:

- **Rule authors use the facade** (DEC-292). It exports the rule constructor
  and trait readers, `rule-axis`, `axis-step`, `entry-predecessor`, the plan
  readers, and the four default direction handlers `default-move-edge`,
  `default-step`, `default-beside` and `default-entry`, so a custom handler can
  fall back to a default. Every `rule-traits` reader is exported, including
  `rule-traits-root-only-p` and `rule-traits-child-insets`.
- **Every settable style slot has a public reader** (DEC-293). For each
  keyword `set-style` accepts, the facade exports the `style-` reader of that
  slot. It also exports `style-with`, which builds a style without installing
  it. The other style helpers (`colour`, `gap-shares`, `reserved-width`,
  `rings-width`) stay in `orrery.model`.

### The exports

The curated list, by group, as `src/packages.lisp` has it.

| Group | Names |
|---|---|
| Session | `start` `stop` `refresh` `call-in-wm` `spawn` `*wm*` `main` `not-running` `no-answer` `still-running` `start-control-socket` `stop-control-socket` `*project-registry-file*` `*project-json-export-file*` `*project-toml-export-file*` `recent-errors` `skipped-error-condition` `skipped-error-backtrace` `skipped-error-time` `skipped-error-report` `skipped-error-kind` |
| Command authoring | `defcommand` `defquery` `refuse` |
| Keymaps and modes | `bind` `bind-keys` `unbind` `defkeymap` `*root-keymap*` `parse-key` `invalid-key` `enter-keymap` `leave-keymap` `*cancel-keys*` `entered-keymap` `*scroll-threshold*` `*scroll-cooldown*` |
| Rules | `share-h` `run-h` `share-v` `master-stack` `overlay` `tabbed` `accordion` `placement` `rule-params` `rule-params-key` `container-with-param` `rule-defaults` `rule-default` `rect` `rect-x` `rect-y` `rect-width` `rect-height` `split-weighted` `rule-traits` `make-rule-traits` `rule-traits-with` `rule-traits-axis` `rule-traits-transparent-p` `rule-traits-move-edge` `rule-traits-step` `rule-traits-beside` `rule-traits-entry` `rule-traits-cross-rule` `rule-traits-mirror` `rule-traits-reserve` `rule-traits-style-params` `rule-traits-root-only-p` `rule-traits-child-insets` `rule-axis` `axis-step` `entry-predecessor` `default-move-edge` `default-step` `default-beside` `default-entry` |
| Style | `*style*` `*cursor-theme*` `make-style` `style-with` `make-ring` `ring-width` `ring-focused` `ring-unfocused` `ring-reserved-p`, and a `style-` reader per slot: `inner-gap` `padding` `rings` `bar-height` `title-bars` `dialog-title-bars` `tab-focused` `tab-active` `tab-inactive` `bar-focused` `bar-active` `bar-inactive` `bar-minimised` `bar-border` `font-family` `font-size` `selection-width` `selection-colour` `pad-dim` `float-offset` `float-margin` `float-shadow` `inner-border` `outer-border` `container-border` `embed-border` `nested-gap` `strip-centre` `strip-centre-fitting` `title-badge` `pinned` `classified` `split-width` `split-colour` `layout-icons` `icon-size`; and `pinned-style` and `*layout-icons*` |
| Reading a rule's children and a plan | `child-item` `child-weight` `container-rule` `container-children` `container-params` `placement-rect` `placement-visible-p` `plan-placement` `clamp-transfer` `trade-weight` |
| The cell | `presented-cell` `showing-cell` `cell-tree` `cell-plan` `edit-tree` `*rules*` `*default-rule*` `*new-window-policy*` `*double-click-interval*` `*linger-margin*` |
| Tree edits | `container` `child` `tree-windows` `tree-set-rule` `tree-set-param` `tree-clear-param` |
| WM state, read-only | `wm-windows` `window-width` `window-height` `window-app-id` `window-title` |
| Contexts, pads, claims | `current-context` `find-context` `context-new-window-policy` `pinned-context` `ensure-pad` `summon-pad` `pad-shown-p` `shown-pad` `tier-shown-p` `reveal-float` `add-window-claim` `window-claim-pending-p` `remove-window-claim` `*activation-wait*` `trailing-context` `sequence-context-p` |
| Classifiers | `defclassifier` `*classifier-budget*` |
| Attributes | `checked-merge-attributes` (pure preview of a merge, never signals) `windows-with-attribute` `window-attribute`; from the commands layer `set-context-attributes`, `context-attributes` and `contexts` |

The commands layer's exports join the facade whole. Beside its commands they
include the defining forms and defaults `define-pad`, `pad-definition`,
`define-shell-commands`, `*pads*`, `*default-pad-box*`, `*entry-policy*`,
`*jump-behind-hold*`, `*resize-step*`, `*column-width-presets*`,
`*switcher-keymap*`,
`*passthrough-keymap*` and the mode
keymaps, the context readers `context-attributes` and `contexts`, the query
function `outputs`, and the functions `move`, `join`, `set-rule`, `group-span`,
`apply-rule`, `set-style`, `pin-window`,
`transfer-window` and `toggle-selection-floating`. For projects and
applications they include the roles `*file-manager*`, `*editor*` and `*terminal*`,
the terminal adapters `foot-terminal`, `ghostty-terminal` and `kitty-terminal`,
`open-terminal`, the file picker's `*project-file-source*`, `*file-actions*` and
`default-file-actions`, and the readers `current-project-id`, `current-project`,
`current-project-root` and `current-working-directory`. The commands
themselves are listed by the command table, not here.

The context readers and setter, `trailing-context` and `sequence-context-p`
signal unless called on the WM thread (`call-in-wm`). Readers return records
that share nothing with live state; the context's raw `extension-record`
accessor stays in the WM layer (DEC-417, DEC-421). Context attributes are data
on a context, not an extension kind (§ Extension kinds). The application roles
are settings, not a kind either: the file manager and the editor are each a
program, an argv or a function that returns one, and the terminal is an adapter
function (DEC-462, DEC-475). The project readers may be called from any thread.

**Changing this list.** A name not marked stable may be added, renamed or
removed, and this section updated in the same change, without a revision
(REV). A name marked stable changes only through a revision and with a
deprecation period (REQ-046). Today no name is marked stable, so every change
to this list is the first kind. `t/layers.lisp` is the checked copy: the two
must agree.

**Conventions.** IMP-130 writes the command surface's conventions (naming,
argument order, return shapes, implicit versus explicit subjects) and decides
which names ship as commands, which as primitives for config, and which as
bindings only. Its standard lands in this section, and it sets the criteria
for this list. Until it does, nothing is marked stable: marking freezes a
name, and the exercise exists to reshape names.

### Stability marks

**Stability marks** (REQ-046). Every exported name will carry a mark, stable
or provisional. Provisional is the default while orrery is personal (PRD-003
OQ-5). An unmarked name is a defect, not a stable one. Today no name is
marked. IMP-104 builds the marks, their REPL display and the check that every
export carries one. How a mark is stored is its design.

## Extension kinds

DEC-223 names six kinds and gives each one shape. A further kind needs a new
decision; classifiers are the seventh, by DEC-491 and DEC-500. Built-ins are entries of their kind like any other: a built-in that
needs something config cannot reach shows a missing point.

| Element | What it means |
|---|---|
| Entry | a named thing of the kind, with documentation |
| Defining form | how config, the REPL or orrery itself registers an entry |
| Registry | where the kind's entries are held, each with where it came from (built-in or config) |
| Contract | what an entry must satisfy, stated by the spec that owns the kind |
| Stability mark | stable or provisional, on the entry and on its exported name |
| Listing | at the REPL, the kind's entries, their origin, documentation and mark (REQ-044) |

DEC-223 keeps DEC-019's limits: no hook machinery (an observer is added only
for a real consumer, as a kind of its own), and no in-process bar, launcher or
notifications (external programs use the control socket and the state feed).
Internal infrastructure (restart state, the river protocol, chrome painting)
is not a kind.

What each kind has today:

| Kind | Defining form | Registry | Listing | Owner of the contract | Builds the rest |
|---|---|---|---|---|---|
| Rules | none: `defun` and `(setf (rule-traits …))` | none; traits on the symbol; `*rules*` is a cycle | none | SPEC-002 (REQ-034, REQ-035) | IMP-105, IMP-106 |
| Placement policies | none | none; closed keyword sets | none | this spec, when built | IMP-107 |
| Commands | `defcommand`, `defquery`, `define-parameter-type` | `*command-table*` | `commands` query, socket only | SPEC-001 § Control interface | IMP-104 (listing, marks) |
| Keymaps | `defkeymap`, `bind`, `bind-keys`, `unbind` | none; one variable per keymap | none | this spec | IMP-104 |
| Context setups | none (pads: `define-pad`, `*pads*`) | none (pads: `*pads*`) | `contexts` query, socket only | SPEC-003 | IMP-108 |
| Style | `set-style`, `make-style` | `*style*`, one value | none | SPEC-010 | IMP-104 |
| Classifiers | `defclassifier` | `*classifiers*` | `classifiers` query, socket only | this spec (§ Classifiers) | IMP-104 (origin, marks) |

### Rules

A rule is a pure function named by a symbol, with traits that answer the
direction questions (SPEC-002). DEC-294 separates two things that `*rules*`
does today:

- **The registry** holds every defined rule, with its documentation, origin
  and stability mark. A rule can be defined without being cycled; `run-h` is
  one today.
- **A cycle** is an ordered list of registered rule names. `*rules*` is the
  default cycle, which `cycle-rule` steps through. A command may cycle through another cycle where it makes sense.
  Every entry of a cycle names a registered rule.

A new root's rule is neither: it is `*default-rule*`, which no cycle need list
(DEC-507). Set in the init file, it reaches the first context and the pinned one too,
unless the file edited their roots (SPEC-004). After that a change affects only
contexts made later.

A rule's params have defaults in one table, which config reads with `rule-defaults`
and changes with `(setf rule-default)`. A changed default shows at the next manage
sequence, in every container whose value comes from there (SPEC-002).

A rule's traits include `:collapses`, which declares that the rule places its
minimised children itself; every built-in rule declares it (DEC-316). Without
it a user's rule works unchanged: after the rule answers, the evaluator gives
each minimised child a bar at the top of its slot, so the rule frees no space.
`rule-traits-with` copies traits with some slots changed and keeps every other
slot, so a rule derived from a built-in keeps `:collapses` and `:style-params`
(IMP-181, SL-036).

Registering a rule appends it to the default cycle unless its defining form
opts out. Removing a rule from a cycle stops that cycle offering it; it stays
defined, and containers using it keep it (REQ-040). A saved tree that names a
rule config no longer defines restores under a built-in and reports it
(IMP-106).

Under DEC-243 a cycle is sugar over a setter and a query: `set-rule` takes
the rule, `container-rule` reads it, and the cycle supplies the next one.

Today `*rules*` is both registry and cycle, and the user's config prototypes a
second cycle by binding `*rules*` around `cycle-rule`. IMP-105 designs the
defining form, the opt-out, and how a command names its cycle.

### Placement policies

Today a policy is a keyword. The new-window policy is one of `:first`,
`:last`, `:after-focused` and `:first-in-focused` (the `new-window-policy`
type), global in `*new-window-policy*` and per context in
`context-new-window-policy`. The entry policy is `:last` (the default) or
`:after-recent`, in `*entry-policy*`. It says where a join puts a window into a
container across its axis, and nothing else (DEC-404). The column rule is a rule's
name and not a keyword: what a scrolling strip makes its columns of, in
the default of `run-h`'s `:column-rule` param, or for one strip in that param of its
root (DEC-410, DEC-503).
A one-shot insertion hint from `split` wins over the
new-window policy while its target is focused. Intended (REQ-041, IMP-107): a policy is a function under a
stated contract, the built-in keywords become entries, and a policy that
signals places the window by the built-in default and reports the error.

### Commands

`defcommand` and `defquery` register into the command table, which the REPL,
key bindings and the control socket share (SPEC-001 § Control interface).
Redefining a command republishes it.

**Contract: a command is a unit** (ADR-006). A command dispatched by a
binding, the control socket or `call-in-wm` runs as one unit: if it fails,
the WM's owned state is put back, nothing it deferred is sent, and the
failure is reported once. A command called inside a unit joins that unit.
SPAWN, a direct `setf` of a setting and redefinitions are not undone.

**Contract: a toggle is sugar** (DEC-243). Every command that changes state
has a query and a setter as its primitives; a toggle or a cycle, where
wanted, is composed from them, and a setter over several choices takes the
value. DEC-282 is the pad case: setters and `pad-shown-p`, with
`toggle-show-pad` as exported sugar. The tiers are a second case:
`tier-shown-p` and its setter, with `toggle-show-tier` as sugar (SPEC-003
§ Hidden tiers). `toggle-floating`,
`toggle-floating-in-cell`, `toggle-maximized` and `cycle-rule` are
primitives today; each is a candidate for demotion, case by case (IMP-129 for
the overlay commands, IMP-130 for the rest). A primitive that reports what it
did returns an outcome, as `move-window-to-cell` does (`:moved`, `:detached`,
`:unchanged`, nil on refusal; DEC-269); whether that becomes the general
shape is IMP-130's. Intended (IMP-104): a REPL listing of
the table with origin and mark, beside the socket's `commands` query.

Three commands minimise and restore, with default root keys (SL-036, IMP-191):
`minimise` marks what the selection covers, `restore-last` opens the most recently
used suppressed window of the current context, the shown pins and the shown pad,
on the focused output (IMP-200), and `detach-minimised` takes every suppressed
window of the focused output's cell of the current context out of it. There is no
toggle, because a minimised window never has the focus.

### Keymaps

`defkeymap` defines a keymap variable with its mode options (exit rule,
cancel, eat) and its documentation; `bind`, `bind-keys` and `unbind` edit a keymap. The shipped keymaps are
`*root-keymap*`, `*switcher-keymap*`, `*passthrough-keymap*` and the modes
defined in the commands layer. `*keymap-names*` holds the variable of every
keymap set, without its origin or a stability mark, and nothing lists it. Intended: keymaps are registered by `defkeymap`, and listed with
their bindings (IMP-104). `bind`, `bind-keys`, `unbind` and `defkeymap`
inside a unit are undone with it: the keymap's global value, a first
registration included, comes back.

### Context setups

A context carries its own tree and root rule, a name, a role and a
new-window policy. Pads are contexts with a definition (`define-pad`,
SPEC-003 § Pads). Intended (REQ-043, IMP-108): a context, by name or as a
template for new contexts, carries a default rule and its own bindings, which
apply while it is current and fall through to the global keymap.

### Style

The style is one immutable value (SPEC-010 § The style) in `*style*`, replaced
by `set-style` or by setting `*style*`; `*cursor-theme*` sits beside it. Its
readers are public (DEC-293). `set-style` inside a unit is undone with it: the global value of
`*style*` comes back. A direct `setf` of `*style*` is not undone. Whether
style has entries beyond the one value (named styles, per-context style) is
open.

SPEC-010 lists the slots, with their checks and fallbacks. `:classified` is the slot that
ties the style to classifications (§ Classifiers): a list of entries, empty by default,
each giving colours to the windows of one classification. `docs/configuration.md` gives
its grammar, SPEC-010 § Changes laid over a style how entries merge, and SPEC-003
§ Contexts the order against the other style changes.

### Classifiers

A **classifier** is a function of one window that config registers under a name.
It answers a **classification**: the value, one attribute string or nil, and as a
second value the source, what decided it (DEC-495). orrery ships none. The kind
is provisional until IMP-104 gives it an origin and a mark.

`defclassifier` defines the function and registers it under its name in lower
case, which must be a legal attribute key. A docstring is required. Defining the
name again replaces the entry with a fresh one; there is no removal form.
`*classifiers*` holds the entries, in L2 (`src/wm/classifiers.lisp`). A unit that
fails puts the registry back.

**Contract.** A classifier is a function of WM state: no writes, no I/O, and quick.
orrery calls it on every open window in every manage sequence, on the WM thread
(SPEC-001 § Manage sequence), and never while drawing (DEC-491). The contract is
documented, not enforced: there is no timeout, so one that never returns hangs the
WM.

**Failure.** Each classifier's pass over the windows is one contained step. One
that signals, answers anything else or enters the debugger is reported once and
disabled for every window until it is defined again, and nothing it said in that
pass counts. The others are unaffected (DEC-493).

**Budget.** `*classifier-budget*` is the milliseconds one pass may take, 1 by
default; anything that is not a real number is no limit. The third pass in a row
over it is reported, once for each definition. Nothing is disabled (DEC-494).

The model and chrome receive the values as data and call no classifier (DEC-498).
The `classifiers` query lists each entry with its health (SPEC-001 § Control
interface).

## Defaults

REQ-042 asks that every default be replaceable from config. Every shipped
default is a special variable or a registry entry. Those marked ‡ are
exported from a layer package but not from the facade, so config reaches
them past it today:

| Default | Where | Replaced by |
|---|---|---|
| Key bindings and modes | `*root-keymap*`, `*switcher-keymap*`, `*passthrough-keymap*`, the mode keymaps, `*cancel-keys*` | `bind`, `bind-keys`, `unbind`, `defkeymap`, `setf` |
| Style | `*style*`, `*cursor-theme*` | `set-style`, `setf` |
| Rule cycle | `*rules*` | `setf` |
| A new root's rule | `*default-rule*` | `setf` |
| Rule params, the column rule included | `rule-defaults` | `(setf rule-default)`, `(setf rule-defaults)`; per container, `tree-set-param` |
| Policies | `*new-window-policy*`, `*entry-policy*`, `*new-window-floats-p*` | `setf`; for the first, per context, `context-new-window-policy` |
| Commands | the command table | `defcommand` with the same name |
| Pads | `*pads*`, `*default-pad-box*` | `define-pad`, with `:travels`, true by default (SPEC-003 § Pads); `setf` |
| A jump to a window behind a hold | `*jump-behind-hold*`: `:release` (the default), `:bring` or `:refuse` | `setf` |
| Application roles | `*file-manager*`, `*editor*`, `*terminal*` | `setf` |
| File picker | `*project-file-source*`, `*file-actions*` | `setf` |
| Project files | `*project-registry-file*`, `*project-json-export-file*`, `*project-toml-export-file*` | `setf`, from the next load; NIL writes no export |
| Tunables | `*resize-step*`, `*column-width-presets*`, `*minimum-share*`‡, `*client-maximize*`‡, `*double-click-interval*` (milliseconds, 300 by default), `*classifier-budget*` (milliseconds, 1 by default) | `setf` |

A test that reads one of these supplies it (STD-001).

## Source boundaries and verification

| File | Holds |
|---|---|
| `src/packages.lisp` | the `orrery` package: the curated exports and the commands layer's |
| `src/wm/classifiers.lisp` | the classifier kind: its form, registry, guard and budget |

`src/packages.lisp` is shared with SPEC-001, which owns the layer packages in it.
The other kinds' defining forms are anchored by their owning specs: `src/model/rule.lisp`
and `src/model/builtin-rules.lisp` (SPEC-002), `src/session/command-table.lisp`
(SPEC-001), `src/commands/pads.lisp` (SPEC-003). Cited, not governed:
`src/session/keymaps.lisp`, `src/model/style.lisp`, `src/wm/cell.lisp`
(`*rules*`, `*default-rule*`, `*style*`, `*new-window-policy*`).

| What to check | Evidence |
|---|---|
| The facade's export set, both directions; every command exported | `t/layers.lisp` |
| Every `set-style` keyword has a facade reader (DEC-293) | `t/layers.lisp` (`every-settable-style-slot-has-a-facade-reader`) |
| Classifiers: the form, the registry, the guard, the budget | `t/classifiers.lisp` |
| `:classified`: its check, merging and rising | `t/style.lisp`, `t/plan.lisp` |
| Each kind's shape | the tests of IMP-104 to IMP-108, as they land |

User documentation: `docs/session.md` (the init file), `docs/layout.md`
(rules and their defaults, `*rules*`, `*default-rule*`, policies), `docs/keys.md` (bindings, modes),
`docs/configuration.md` (style), `docs/contexts.md`, `docs/control-socket.md`
(`defcommand`, `defquery`).

## Decisions

- The model: DEC-223 (supersedes DEC-019).
- The facade: DEC-292 (rule-author API), DEC-293 (style readers).
- Rules: DEC-294 (registry and cycles).
- Classifiers: DEC-491 to DEC-495, DEC-498 to DEC-500.
- Policies today: DEC-065, DEC-097, DEC-404, DEC-410.

## Concerns

- **Reaches are invisible today.** The user's config files are
  `(in-package #:orrery)`, so a reach past the facade needs no `::` and cannot
  be seen. The `pin` and `unpin` it had were such reaches: they called
  `move-window-to-context`, `toggle-floating-in-context` (as they were then named)
  and `current-seat`, which no facade name covers. SL-035 moved both commands into
  `src` (IMP-155). CHR-030
  moves config into its own package and makes each reach that is left
  visible; IMP-129 is where the known ones are pushed down.
- **The facade has no name for a monitor.** `context-cell` needs one, so a config
  that calls it reaches inside (`focused-monitor`).
- **No REPL listing of commands.** The command table is listed only through
  the socket's `commands` query. A user at the REPL has to call the socket's
  handler or read the table.
- **The facade is wide.** About 270 names, half of them commands. Every one
  needs a mark (REQ-046), so the default of provisional matters.

## Open questions

- **OQ-1:** How a stability mark is stored and shown (IMP-104). No name is
  marked stable before IMP-130's conventions land.
- **OQ-2:** How a command names a cycle other than `*rules*`, and how a rule
  opts out of the default cycle (IMP-105).
- **OQ-3:** Whether style is a kind with entries (named or per-context
  styles) or one value with public readers.
- **OQ-4:** Whether keymaps get a registry of their own or are listed from
  the variables `defkeymap` defines.
