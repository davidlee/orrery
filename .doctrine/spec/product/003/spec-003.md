# PRD-003: Extending and integrating orrery

<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## 1. Intent

PRD-001 makes orrery live-editable: any behaviour is reachable from a REPL or
the init file. It does not say what a user may build on, what orrery promises
about it, or what it costs to run orrery in a given environment. Today the
answer is "anything the `orrery` package exports, with no promise": the user's
init file works inside orrery's own package, layouts and policies cannot be
added through any stated route, and a change to orrery may break a config
without warning.

orrery is part product, part SDK (IDE-023). As a product it ships a usable
window manager. As an SDK it offers named extension points that the user's
config, the REPL and external programs build on, with a stated promise at each.

Three surfaces meet orrery's boundary:

```
 in-process      Lisp config and REPL: rules, policies, commands,
                 keymaps, contexts, style
 out-of-process  external programs: the control socket and CLI, bars,
                 pickers (PRD-001 REQ-020)
 platform        what orrery runs on and ships with: river (upstream or a
                 fork), protocols, external tools, packaging
```

The desired end state:

- A user can add a layout, a placement policy or a per-context setup in config,
  and use it as if it were built in.
- A user knows which names are safe to build on, and is warned before one
  changes.
- A feature can be prototyped in config, without orrery's tests and
  governance, and promoted into orrery when it works.
- Each platform dependency, such as a river fork for scroll-wheel bindings,
  states what it costs the user and which features need it.

## 2. Scope

In scope:

- The extension points of the in-process surface: what config may define,
  register and override, and how it discovers them.
- The stability promise on every name offered to config, the REPL or external
  programs.
- The path by which a feature prototyped in config moves into orrery.
- The out-of-process surface as a boundary with a promise: what an external
  program may rely on, and what an application that writes facts onto its
  windows owes in return (REQ-075). The query and command interface itself stays in
  PRD-001 (REQ-020); this spec adds its stability promise and the division
  of work between orrery and an application.
- Pickers made by the user: listing any command's rows and acting on the one
  chosen, with no change to orrery (REQ-083).
- The platform surface: declared dependencies, their install and upkeep cost,
  features that need a non-upstream platform, and how orrery behaves without
  them.

Out of scope:

- The behaviour of any particular layout, policy or command: PRD-001 and its
  descendants own those. This spec governs how they are defined and exposed.
- The design of a river fork or its patches. This spec states what orrery
  requires of the platform and how it degrades, not how river is changed.
- Hook machinery as a general mechanism (ADR-003, DEC-223); see § 4.
- A configuration language other than Lisp (PRD-001).
- Distributing third-party extensions, for example through a package registry. See
  OQ-5.

## 3. Principles

- **Built-ins use the public extension points.** orrery's own rules,
  policies, commands, keymaps and context setups, the kinds a user can also
  define, are defined through the same extension points a user's config uses.
  A built-in of these kinds that needs something config cannot reach is a
  defect: a missing extension point. Internal infrastructure (restart state,
  the river protocol, chrome painting) is not an extension point and gets no
  SDK surface (OQ-2).
- **Every boundary states its promise and its cost.** A name is stable or
  provisional. A dependency states what it costs to install and which features
  need it. Nothing in between is implied. While orrery is personal, most names
  are provisional; what matters is that the mark is there (OQ-5).
- **Prototype in config, promote what works.** Config is where features are
  tried without the weight of tests and governance. When a prototype is
  promoted it gains tests and governance, and the config copy is retired.
  Config lives in its own package and uses exported names. Reaching orrery's
  internals stays possible (`orrery::name`, or working inside `#:orrery`):
  it is the escape hatch when a gap turns up mid-work, and each use is
  visible as a candidate extension point or promotion (OQ-3).
- **An extension point is a name, not a hook.** A user extends orrery by
  defining or registering a named, documented thing (a rule, a policy, a
  command, a keymap), not by attaching code to events (DEC-223).
- **Mainline river is enough.** Whether to fork river is undecided. If orrery
  forks it, orrery must keep working on mainline river, without the
  functionality the fork adds. A fork may add features; it may never become
  required (user, 2026-12-08).
- **Orrery learns no application.** An application knows its own things: a
  session, a frame, a browser window. The side that knows a thing links it to
  its window and keeps the link true. Orrery offers general means to name a
  window and to hold attributes. It parses no application's arguments or
  titles, and it has no designator, table or rule made for one application
  (DEC-496).

## 4. Requirements

The functional and quality requirements this capability must satisfy are
recorded as requirement entities and appear under the synthesized Requirements
section below. This section carries only the constraints and invariants that
bound every valid implementation.

Constraints:

- Configuration is Lisp, and the init file and the REPL use one interface
  (PRD-001).
- An extension runs on the WM thread's terms: it reaches WM state only as
  ADR-002 allows, whether defined in config or in orrery.
- No general hook machinery (ADR-003, DEC-223). An observer hook is added only
  where a real consumer needs one, as a named extension point with a stated
  promise.
- A layout rule is a plain function over printable arrangement state
  (ADR-004); a user rule is held to the same contract (REQ-035).

Invariants:

- A failing extension never ends the session: it leaves the previous behaviour
  in force and is reported (PRD-001, "Failure pauses; it never destroys").
- A user extension cannot make arrangement state unrestorable: a saved tree
  that names a rule or policy no longer defined still restores, falling back
  to a built-in.
- A stable name works until its deprecation period ends.

## 5. Success Measures

- The user's own config defines at least one layout rule, one placement policy
  and one per-context setup through the extension points, from its own
  package. Each remaining internal (`::`) reference is a known gap with a
  backlog item.
- A feature prototyped in config is promoted into orrery once, and the
  promotion needs no change to the user-visible names.
- An orrery release changes no stable name without a deprecation warning
  appearing in a config that uses it.
- orrery runs on mainline river with the fork-only features absent and
  reported, and on the fork with them present.

Acceptance gate: the stability marks and the extension-point inventory exist
and the REPL can show them (REQ-044, REQ-046) before any name is promised to a
third party.

## 6. Behaviour

**Defining a layout.** In the init file or at the REPL, the user defines a
rule and registers it. The rule-cycling key now offers it. A container cycled
into it is arranged by it on the next refresh. An error in the rule leaves the
container's previous arrangement shown, and the error is reported.

**Defining a policy.** The user defines a placement policy and selects it
globally or for one context. New windows land where it says. An error in the
policy places the window by the built-in default, and the error is reported.

**Overriding a default.** The user replaces a default (a binding, the style,
the rule cycle). The replacement takes effect at once. A config that overrides
nothing yields the shipped behaviour.

**Configuring a context.** The user gives a context, or a template for new
contexts, a default rule and bindings. While that context is current its
bindings apply, and keys it does not bind fall through to the global keymap.

**Classifying windows.** The user defines a classifier, which says what state a
window is in, and lists colours by its answer in the style. Bars, tabs and
borders take those colours, and change as the answer changes. No window moves. An
error in the classifier disables it until it is defined again, and is reported.

**Discovering.** At the REPL the user lists extension points, their entries,
which entries came from config, and each one's documentation and stability.

**Upgrading orrery.** A config that uses a deprecated stable name keeps working
and warns, naming the replacement. A config that uses a provisional or internal
name may break. That is the promise it accepted.

**Restoring with a missing extension.** orrery restarts and the saved state
names a rule that config no longer defines. The container restores under a
built-in rule, and the user is told which rule was missing.

**Fork-only feature on mainline river.** The user binds a scroll-wheel action
on mainline river. orrery refuses the binding with a warning that the feature
needs the fork, and everything else works.

**Reaching past the SDK.** Mid-work, the user needs something no exported
name offers. They reach it with `orrery::name`, or by working inside
`#:orrery`, and carry on. The reference stays visible in config and marks a
gap: a missing extension point, or a prototype ready for promotion.

**Promoting a prototype.** A feature that lives in the user's config is moved
into orrery with tests and governance. The config copy is deleted, and the
user-visible names stay the same. A promotion may move only the mechanism and
leave the user's policy in config. SL-048 moved context attributes, the merge
preview and two readers into orrery. The project registry, root resolution and
launchers stayed in config then; SL-053 has since promoted them, and left the
project declarations and the choice of applications in config. The config's private state (a weak table) and its
reaches into layer packages were deleted.

**Making a picker.** The user wants to choose from a list orrery knows nothing
about, such as terminal sessions or commits. They write a command that prints the
rows, and name it in a request with the action to run on the one chosen. The
picker lists, filters and previews them as it does orrery's own lists. A command
that fails shows its problem in the panel. It needs noctalia and the picker
plugin (REQ-047).

**Linking a window to an application's thing.** An application's side wants
to write a fact about one of its things onto the window that shows it, or to
let the user go to that window. It finds the window by one of three
handshakes, according to how the application relates to its windows:

- by process, when each window has a process of its own, as a terminal has:
  it names the window by a process that runs in it;
- by a token at launch, when orrery's command opens the window: the window
  that returns the token gets the attributes the command asked for. This
  needs the activation extension, which only the river fork has (REQ-045,
  REQ-047). On mainline river no token arrives and the window is not tagged;
- by a marker, when one process owns every window: it writes a marker in its
  own title, finds the window with its pid and that marker, and writes its
  attribute to that window by id.

After the handshake every consumer names the window by the attribute. The
application's side writes the link again on each report and clears it when
the thing leaves the window. Known limits: a window is not addressable
between opening and the first write; a window that shows several things
holds the last one reported; a reused pid can name the wrong window.

## 7. Verification

The in-process requirements (REQ-040 to REQ-044) are verified by pure and
headless tests that define a rule, a policy, an override and a context setup
from a test config, never the user's own (STD-001, IMP-036), and observe the
result through the same REPL names a user would use. Error containment is
verified by extensions that signal on purpose.

The stability promise (REQ-046) is verified by a check that every exported
name carries a mark, and by a review step at release: a diff of stable names
against the previous release.

The platform requirements (REQ-045, REQ-047) are verified by running orrery's
session tests on mainline river, by a test that a fork-only binding is refused
with its warning, and by a review of the declared dependency list at release.

Orrery's side of REQ-075 is verified with REQ-020: tests of
the process designator, the `pid` field and attribute writes. The
application's side is a convention between programs. It is checked by review
of each integration, not by orrery's tests.

REQ-083 is verified by the picker's own tests of requests, rows and flow
(SPEC-009), and by hand for the panel.

The success measures about the user's own config and promotions are checked by
review, not by tests.

## 8. Open Questions

- **OQ-1 — Stability tiers.** Settled by OQ-3: two marks, stable and
  provisional. A name exported only for the REPL or tests is provisional or
  unexported; config reaches anything else through `::`. Open, deferred until
  the first name is marked stable: what a "release" is (a tag, a version
  number, a date), which REQ-046's deprecation period counts in.
- **OQ-2 — Built-ins through public points.** Settled (user, 2026-12-08):
  only the kinds a user can also define, as a rule (§ 3). No SDK surface for
  internal infrastructure such as restart.
- **OQ-3 — Config boundary.** Settled (user, 2026-12-08): config in its own
  package, using exported names, is the near-term goal. It is advised, not
  enforced. Reaching internals stays open as the escape hatch that unblocks
  work when a gap turns up; Common Lisp packages cannot close it anyway
  (`::` always resolves).
- **OQ-4 — Whether to fork river.** Settled: a fork is never required (§ 3,
  REQ-045). Open: whether to fork at all (e.g. for scroll-wheel bindings,
  IMP-064), or wait for upstream. Decides whether REQ-047's fork rows exist
  yet. Settled preference: a fork's patches are always offered upstream.
  Acceptance is uncertain: in the user's reading, river's maintainers are
  unreceptive to LLM-generated code (2026-12-08). So a fork must be planned
  as possibly long-lived, which REQ-045 already allows for.
- **OQ-5 — Distribution.** Settled (user, 2026-12-08): orrery is for its
  author for now, and must not be hostile to others. Unstable names are
  acceptable and no stability is promised yet, provided every name is clearly
  marked (REQ-046). The stance is expected to change as orrery settles, since
  it looks worth sharing; promoting names to stable is that change.
  Third-party extensions stay out of scope until then. **Amended 2026-12-30 (REV-071;
  SL-057):** orrery itself is packaged, for Arch and for Nix, from one release archive.
  Neither package is published yet. No name is promised as stable by this.
- **OQ-6 — Policies as functions.** Settled (user, 2026-12-08): a placement
  policy is a function with a contract, like a rule. The built-in policies
  (today the keywords of DEC-065 and DEC-097) become named entries of the same
  kind (OQ-2). The contract's shape is design work (REQ-041).
- **OQ-7 — DEC-019 refinement.** Settled (user, 2026-12-08): DEC-223
  supersedes DEC-019. Extension points are named kinds (rules, placement
  policies, commands, keymaps, context setups, style, and since DEC-491
  classifiers, the seventh) with one shape: name,
  documentation, registration, contract, stability mark. DEC-019's no-hooks
  and no-in-process-shell-UI stances carry over unchanged.
