# Notes SL-039: Rule defaults and the default context rule

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-18, exploring)

Evidence (read-site survey of `src/`):

- Literal fallbacks for tabled keys: `master-ratio` (`:ratio 1/2`),
  `run-width`/`run-margin`/`run-duration`/`run-easing`
  (`src/model/builtin-rules.lisp`), and `(getf params :left-max 0)` at
  `builtin-rules.lisp` (3 sites) and `direction.lisp:186`.
- Raw `rule-params` callers: `plan.lisp` (reserve, rule-call-params, bar
  params), `resize.lisp`, `direction.lisp`, `animation.lisp`, `wm.lisp:865`
  (motion-param validation), `queries.lisp:123` (layout query output),
  `tree.lisp:995` (`tree-set-param` write base).
- Style-derived composition already exists: `rule-call-params` =
  `(params-over stored (style-params style))`, `plan.lisp:498`.
- `*rules*` first entry: `make-cell` (`wm/cell.lisp:81`), `resolve-rule`
  `(nil nil)` (`wm/restore.lisp:45`). `cycle-rule` also reads `*rules*`, as
  the cycle — unchanged.
- Rule traits are stored on the rule symbol's plist (`rule.lisp:126`).

Open questions: design run `inq-1`..`inq-5` (`doctrine design tree SL-039`).

Risks: a decision site left on raw params (the slice's main risk); query output
(`queries.lisp:123`) — should it report stored or effective params?

Inference, unverified: accordion's `:open-min` reads two different literal
fallbacks (0 at `builtin-rules.lisp:384`, 1 at :394/:428). Out of scope
(style-derived), noted for a backlog item.

## Design resumed (2026-12-26)

The survey above is out of date; `research/research.md` (local, git-ignored)
replaces it. What changed or was missed:

- REQ-034, criterion 4: a rule reads no special variable for policy. So a rule
  cannot consult the defaults itself; the evaluator hands it complete params.
- The accordion has defaults of its own since SL-047: `:duration` 220 and
  `:easing` `:expo-in-out` (`fold-after`). The scope does not list them (inq-6).
- `*column-rule*` exists, is exported, and is to give way to the table (DEC-410;
  inq-7).
- DEC-221 and DEC-330 chose root params without a shipped special, to keep one
  home and to spare perturbation rows. This slice reverses that part. The rows
  no longer lengthen the run: one child makes every perturbation (ISS-027).
- Several master-stack functions read a default and write the stored entry in
  one function (`direction.lisp`, `resize.lisp`): they need both values.

## Points for the draft (advisory review by orrery.113, 2026-12-26)

Received over postal; each was weighed against the code as read, none is a ruling.

- Perturbation rows build on OLD without modifying it, and give run-h and the
  accordion motion values unlike each other's and both shipped pairs. The runner
  checks only that the whole variable changed, so check that all nine defaults
  did.
- The perturbation run finds tests that read a default, not a decision path left
  with a hardcoded one. Test each path with the key unset under an unusual
  default.
- A stored value equal to the default is still an override: it survives a change
  of the default and a save and restore; clearing it then follows the new default.
- `(setf (rule-default ...))` keeps the rule's other defaults and builds a new
  value: it never modifies a shared or literal list.
- DEC-507: choose the fallback a container really gets before the restore note is
  written, since the note names it (`rule-from-saved` formats the default today).

## A further review pass (written after RV-313, 2026-12-26)

None is needed before the lock: the one pass covered all six sections, found no
blocker, and its repairs are small. They were not verified by the reviewer. What
a later look should probe, at the plan or in the audit: that the pairs check in
`replaced-parent` rejects both old answer forms, and that section 5's table of
decisions is still complete against the code as built.

## Planning (2026-12-26)

- Tests that pin a shipped default, measured by changing the literals to the
  perturbation values in a scratch copy, unit suite only: 72 for the params (17
  in built-in-rules, 13 in edge-moves, 10 in direction-answers, 7 in
  directional-move, the rest in 11 other suites) and 4 for the default rule (3 in
  contexts, 1 in embeds). Integration was not measured.
- Design section 5's table of decisions omits `master-stack-run-edge`, which reads
  `:left-max` for the edge of a selected run that spans columns. PHASE-01/EX-9
  adds it. `master-stack-run-rule` also reads it, but asks only for the master,
  which does not depend on it.

## Implementation run

Prepared 2026-12-26 for a `/super-orchestrator` seat. Read before starting a
phase; the seat adds what its preflight finds.

- **Plan accepted (user, 2026-12-26):** "check the repairs; when they're green I
  accept and you can handover for /super-orchestrator with anthropic subagents
  (not pi)". RV-314 and RV-315 are verified in full.
- **Workers (user ruling).** Anthropic subagents, not pi. No quotient run, so no
  form probe is needed.
- **Range: PHASE-01 to PHASE-05**, then stop for `/audit`. No phase edits
  `~/.config/orrery`, loads anything into the live session, or runs a nested
  session on the user's desktop.
- **Version control is jj**, never git for writes: `jj commit <paths> -m ...`.
  `.doctrine` commits apart from code commits. Do not promote, push, rebase, or
  move `stable`.
- **Shell.** Go through `nix develop -c just ...`. The inherited shell can be
  stale, and its `CL_SOURCE_REGISTRY` may name another checkout, so a bare `sbcl`
  can test the wrong source.
- **River lock.** Every run that starts a river (integration, perturb,
  check-config, one headless test) goes through it, never nested, with a
  10-minute timeout: `flock -w 540 /run/user/1000/orrery-river.lock nix develop
  -c just integration`. Exit 1 with no output means it was busy.
- **Perturb.** Use a short TMPDIR inside the shell: `nix develop -c env
  TMPDIR=/tmp/x just perturb NAME`.
- **Baseline:** at the source of 9aa8aebe, 2026-12-26, all green: gate 33868
  and 488 checks, lint 0 warnings; integration 234 tests, 2020 checks, 20.2 s of
  its 25 s budget; check-config; perturb (`all: pass`). The unit suite reports
  16.1 s over a 5 s budget: that predates the slice.
- **Where (user ruling, 2026-12-26):** "use a separate jj workspace". jj
  workspace `sl-039` at `/home/david/dev/orrery/.worktrees/sl-039`, based on
  dd003fcd. All edits, builds and doctrine commands for this slice run there. The
  default checkout belongs to other sessions: never write to it. Phase sheets,
  phase status and `boundaries.toml` live in this workspace's own
  `.doctrine/state/`. Only the seat merges main in, between charters, and never
  rebases; landing is the user's call.
- **New doctrine ids.** Mint none here: ids collide across workspaces. Leave the
  item's text in the Autonomy log.
- **Worker rules:** `.doctrine/state/slice/039/worker-rules.md`, for every worker's
  brief.
- **Background tasks and spawn depth.** Neither variable is set: a spawn runs in
  the background and its parent is woken by a notification.
- **Workspace baseline** at dd003fcd: `nix develop -c just gate` green, lint 0
  warnings.
- **PHASE-06 added (user ruling, 2026-12-26):** "yeah fix it in the slice", on the
  init-file gap PHASE-04 found. The seat amended design section 4 and appended the
  phase by hand, after the lock and without a review round; the audit should read
  both. The managed design run in the default checkout does not have the passage.
- **Traps other runs recorded** (SL-053, SL-056): the test files share one
  package, so a helper named like a fixture replaces it with no warning; search
  `t/` first. In a workspace, `doctrine slice phase --status completed` writes
  `boundaries.toml` in the default checkout unless the workspace has its own under
  `.doctrine/state/slice/039/`. Mint new doctrine ids only in the default checkout.

### PHASE-01 (completed 2026-12-26)

- **Gates:** gate 34000 and 488 checks, lint 0 warnings, also with an empty
  `XDG_CACHE_HOME`; integration 234 tests, 2020 checks, 20.3 s of 25 s. Perturb not
  run: PHASE-02's rows.
- **Workers:** three Sonnet (writers; table and documents; decision table), then a
  cold Opus review: no blocker or major, 4 minor, 3 nits. VA-1 read by the
  sub-orchestrator.
- **New names.** `orrery`: `rule-defaults` (settable), `(setf rule-default)`,
  `tree-clear-param`, `container-with-param`. Model only: `*rule-defaults*`,
  `stored-rule-params`. Internal: `params-in-effect`, `container-with-entry`,
  `container-without-param`, `exact-value`, `exact-params`.
- **Test support.** `with-rule-defaults TABLE` (`t/fixtures/rules.lisp`) binds the
  whole table. `t/rule-defaults.lisp`: `decision` rows in `*default-decisions*`, `$`
  standing for the params under test; `*hardcoded-values*` is what a row must be told
  apart from. `item-form` takes the params reader to print with.
- **For PHASE-02.** Tests that mean the stored entry already say `stored-rule-params`;
  those left on `rule-params` read values in effect. Bind defaults by
  `with-rule-defaults`. The table lacks `run-h`'s `:column-rule` until PHASE-03, so the
  perturbation row for it cannot name that key yet.
- **For PHASE-03.** `docs/layout.md` says a style setting beats a default; that is not
  yet so for a tab bar's reserve, until EX-4. No row guards `beside-rule` or the two
  `invalid-motion-params` reads. One test expects a type error from a stored nil
  `:bar-height`, the only sign through a plan that the nil won.
- **Traps.** The test package uses the source packages, so a test helper can replace a
  source function too (`edited-tree` did): search `src/` as well as `t/`. A table row
  holding `#'fn` does not see `fn` redefined in a running image, so mutate the source.

### PHASE-02 (completed 2026-12-26)

- **Gates:** gate 33950 and 488 checks, lint 0 warnings; integration 234 tests, 2020 checks, 20.7 s of 25 s. Each of the
  rows `rule-defaults-master-stack`, `rule-defaults-run-h`, `rule-defaults-accordion`,
  `rules`, `column-rule` and `style` passes alone, both suites. 50 checks fewer than after
  PHASE-01: the deleted tests below.
- **Measured before the fixes:** master-stack 53 unit tests, run-h 3, accordion none;
  integration none under any row.
- **Workers:** three Sonnet (rows and measurement; direction and rules; the rest), then a
  cold Opus review: no blocker or major, 2 minor, 5 nits. Its 17 source mutations were each
  caught by the same tests before and after the change. The unit suite also passes under four
  further unusual tables.
- **VA-1:** in a scratch copy, a row without `:margin` and a row that keeps `:ratio` 1/2 each
  stop the run; the log, not the console, names the key.
- **New names.** `t/fixtures/rules.lisp`: `with-defaults-of ((rule plist) body)` replaces one
  rule's entry and keeps the rest of the table; `with-master-left` states master-stack's
  `:ratio 1/2 :left-max 0`. Script: `rule-defaults-form`, both arguments as text.
- **Deleted tests**, each asserting only a shipped default:
  `master-stack-without-a-left-cap-answers-as-with-cap-0`,
  `a-strip-slides-for-180-milliseconds-by-default`, and the `'()` check in
  `run-duration-and-run-easing-read-the-params`.
- **For PHASE-03.** Tests that call a rule or reader directly with partial params read the
  literal fallbacks in `src/`, which no row can name: such as
  `a-column-without-a-width-or-a-root-width-is-half-the-rect` (EX-6). In the `run-h` row write
  `:column-rule orrery.model:tabbed`, with its package. To bind a default column rule use
  `with-defaults-of`, and state all of `run-h`'s entry: it replaces the entry whole. The two
  tests that bind `run-h` now (the slide in `t/motion.lisp`, `*followed-run-h*` in
  `t/properties.lisp`) leave `:column-rule` out.
- **Trap.** Helpers that bind `with-master-left` override a test's own master-stack table;
  their docstrings say so. None does that today.

### PHASE-03 (completed 2026-12-26)

- **Gates:** gate 33986 and 488 checks, lint 0 warnings, also with an empty
  `XDG_CACHE_HOME`; integration 234 tests, 2020 checks, 20.7 s of 25 s; check-config clean;
  `rule-defaults-master-stack`, `-run-h` and `-accordion` pass, each alone, both suites.
- **Workers:** two Sonnet (the column rule; the fallbacks, reserve and derived rules), then a
  cold Opus review with 21 source mutations: no blocker or major, 2 minor (wording in the
  documents), 5 nits. The sub-orchestrator repaired all but the one logged below.
- **VA-1:** no `getf` of a tabled key in `src/` has a fallback. `run-column-rule`'s `share-v` is
  EX-3's answer for nil. `*column-rule*` is gone from `src/`, `t/`, `docs/` and `scripts/`.
- **A nil that no source gives:** `:ratio`, `:width` and `:margin` signal inside a cell or a
  command, `:duration` and `:easing` warn and stop the motion, `:left-max` reads as 0,
  `:column-rule` as `share-v`. The review found none that escapes to a manage or render sequence.
- **New names,** test support only: `with-column-rule ((rule) body)` and `*master-params*` in
  `t/fixtures/rules.lisp`; `strip-over-pin-wm` takes an optional root; `with-derived-rule` in
  `t/rule-defaults.lisp`.
- **Deleted tests,** each asserting only a shipped default or a fallback that is gone:
  `master-stack-two-children-split-the-width-at-the-default-ratio`,
  `a-column-without-a-width-or-a-root-width-is-half-the-rect`,
  `tab-reserve-takes-the-bar-height-of-the-style-when-the-param-is-unset`,
  `an-accordion-folds-for-220-milliseconds-along-expo-in-out-by-default`.
- **For PHASE-04.** The `rules` row stays beside a new `default-rule` row. `docs/layout.md` line
  23 still says that a new context starts with the first of `*rules*`.
- **For PHASE-05.** `docs/layout.md` states the shipped defaults in one table only, "Params and
  their defaults". `docs/architecture.md` was not touched in this phase.
- **Traps.** A mutated source restored with its old timestamp leaves the mutated fasl in use:
  restore with a fresh one. A command over 180 s may be put in the background: a second batch of
  mutations then overlaps the first. When a perturbation row's key check stops the run, the
  console prints an empty `failed tests:`; the reason is in the log file.

### PHASE-04 (completed 2026-12-26)

- **Gates:** gate 34017 and 488 checks, lint 0 warnings; integration 234 tests, 2020 checks,
  19.2 s of 25 s; the rows `default-rule` and `rules` pass, each alone, both suites.
- **Workers:** one Sonnet (tests, code, documents, the row), then a cold Opus review with 18
  source mutations: no blocker or major, 4 minor, 2 nits. The sub-orchestrator repaired all but one
  nit (VT-2 nests one level deep; `item-from-saved` treats every depth alike). VT-3 did not notice
  three breaks of the WM's own path; with `run-h` as its default it catches each.
- **VA-1:** no `(first *rules*)` in `src/` or `t/`. Each `*rules*` binding left in `t/` sets the
  cycle, or shows that the variable is not read (`t/context.lisp` VT-1, `t/restore.lisp` VT-3,
  `t/commands.lisp` `toggle-share` and `strip`). Four in `t/restart-state.lisp` were never read and
  went.
- **New names.** `orrery`: `*default-rule*`. Internal: `nestable-rule`; `tree-from-saved` takes
  `:nested-p`. `resolved-default-rule` is gone. The note now ends "it takes the rule X".
- **Trap.** `nix develop` keeps an inherited `CL_SOURCE_REGISTRY`, so a bare `sbcl` there tests
  another checkout. Use `just`, or print `(asdf:system-source-directory "orrery")`.

### PHASE-05 (completed 2026-12-26)

- **Gates:** on the source of ad37cd80, unchanged throughout: gate with an empty `XDG_CACHE_HOME`,
  34019 and 488 checks, lint 0 warnings; integration 234 tests, 2020 checks, 19.6 s of 25 s;
  check-config clean; `just perturb`, every row at once, `all: pass`. The unit build prints warnings
  from vendored code and from `t/session.lisp`'s `test-exit-rule`, neither touched by the slice.
- **Workers:** none; the sub-orchestrator did the checks.
- **VA-1, every reader of the params in effect.** Each was changed in turn, in a scratch copy, to
  take the shipped values in place of the table, and `a-default-acts-as-the-same-value-stored` run.
  A row of `*default-decisions*` failed for each reader of a tabled key but one:

  | reader | row that fails |
  |---|---|
  | `beside-rule` (`tree.lisp`) | a window put below a column; a join in a strip |
  | `with-left-count`, `left-max-adjusted` | `left-max-adjusted` down; up |
  | `kept-left-count` | the refit when children are grouped; spread |
  | `entry-left-count`, `exit-left-count`, `master-stack-refit` | the refit when an item enters; leaves; enters past bars |
  | `master-stack-run-edge` | the edge of a run across columns |
  | `tree-cycle-column-width` | the column width cycle |
  | `move-divider`, `move-stack-edge`, `master-stack-move-edge` | the divider's move; the vertical edge move; an edge facing the master |
  | `run-move-edge`, `weight-sharers` | a column's edge move; `weight-sharers` |
  | `bar-pass-answer`, `master-stack-step` | a move past a bar; a hop into the other column |
  | `column-top`, `master-stack-beside`, `master-stack-mirror` | a move to a column's top; a join beside the master; the mirror |
  | `rule-placements` (the rule's call) | the `master-stack` and `run-h` rules |
  | `strip-camera` | the camera, its extent, and one that centres |
  | `strip-after`, `call-with-folds` | the slide of a strip; the fold of an accordion |

  No row, and none needed: `master-stack-run-rule` reads `:left-max` but asks only which child is
  the master, which does not depend on it; `container-reserve`, the bars of `rule-placements` and
  `owner-extent` (`drag.lisp`) read only the bar's height and room, which are not tabled. The one
  gap was `warn-of-motion-settings` (`wm.lisp`), which names a bad `:duration` or `:easing`:
  `an-invalid-default-stops-only-its-own-rules-motion` now checks the name and value, and fails when
  that reader is changed. `tree-items` reads the stored entry on purpose (DEC-505).
- **VA-2:** `docs/architecture.md` names `*default-rule*`, and listed `rule-defaults.lisp` already.
  `docs/layout.md` and the facade's documentation agree with each other and cover every item of the
  design's Documents list.

### PHASE-06 (completed 2026-12-26)

- **Gates:** gate 34043 and 488 checks, lint 0 warnings, also with an empty `XDG_CACHE_HOME`;
  integration 234 tests, 2020 checks, 20.4 s of 25 s; check-config clean; `just perturb`, every row at
  once, `all: pass`; all on the committed source.
- **Mechanism:** one flag on the cell, `follows-default-p`, set by `initialize-contexts` on a held
  WM's own contexts and cleared by both writers of the tree. `release-restore` gives the flagged roots
  `*default-rule*` through `edit-tree`, which clears it. The flag is an owned slot, so a unit that
  fails puts tree and flag back together. No WM slot, and `main` is unchanged.
- **Why not the tree's identity:** `container-with-rule` and its like answer the same object when
  nothing changes, so an init file that gives a root the rule it already has would look like no touch,
  and EX-2 would fail. Comparing rules has the same hole.
- **Workers:** one Sonnet (tests, code, documents), then a cold Opus review with 14 source mutations:
  no blocker or major, 2 minor, 4 nits. Both minors repaired by the sub-orchestrator: the step is
  contained, so a default that is no symbol does not hold up a restore
  (`a-default-that-is-no-rule-does-not-delay-the-restore`), and the documents say that a restored
  context keeps its rules.
- **VA-1:** the documents and docstrings of EX-4 read against the code; `main`'s needed no change.
- **New names,** all internal: `follow-default-rule`, `take-default-rule`. Test support in
  `t/restore.lisp`: `root-rules`, `context-and-root-ids`, `release-and-manage`, `set-root-param`,
  `saved-rules-state`.

### Deltas owed at reconcile (PHASE-05/EX-4; the last group from PHASE-06/EX-4)

One entry per row of the last table in the design's "Code impact, documents and governance".
Nothing below has been edited. A decision is amended by a dated note in its body; its facet stays.

- **SPEC-002** (arrangement engine), `spec-002.md`:
  - "Containers", the params paragraph (lines 17 to 21): a param's value comes from the stored
    entry, the style, then `*rule-defaults*`. `rule-params` includes the defaults,
    `stored-rule-params` is the entry, and `container-with-param` writes one key in place of
    `container-with-rule-params`. No default is ever stored.
  - The handler table, `step` (198): `(:replace CHILDREN KEY VALUE ...)`, the changes and not an
    entry; anything but pairs there is an error. `cross-rule` (225): it is given the params in
    effect.
  - The rule table, `master-stack`, `accordion` and `run-h` (232, 235, 236): the defaults are the
    shipped values of the table; the column rule "else `*column-rule*`" becomes the default of
    `:column-rule`, with a stored nil giving `share-v`.
  - "Reserve functions" (299 to 302): a reserve is handed the params its rule is called with, not
    the stored values. A `:bar-height` in the style still beats a default.
  - The edits table (315): `tree-clear-param` joins `tree-set-param`.
  - "Repeatability" (664 to 666): an evaluation also reads the table of defaults, so it assumes that
    fixed too.
- **SPEC-004** (restart state), `spec-004.md`, "Rules" (234 to 238): the default rule is
  `*default-rule*`, not the first of `*rules*`; below a root, floats included, a root-only default
  gives way to the share along its axis, and the note names the rule taken; a strip whose saved
  column rule is left out follows the default of `:column-rule`. "A missing extension falls back
  only for rules" (423 to 429): the same rule taken, params still kept.
- **SPEC-005** (extension API), `spec-005.md`: the facade table's "Rules" row (88) loses
  `container-with-rule-params` and `*column-rule*`, and gains `rule-defaults`, `rule-default`,
  `tree-clear-param` and `container-with-param`; "The cell" row (91) gains `*default-rule*`.
  "A cycle" (185 to 188): `*rules*` is the cycle alone, a new root's rule is `*default-rule*`.
  The policies paragraph (218 to 220) and the settings table (344, 345): the column rule's home is
  `run-h`'s defaults; a row for `*default-rule*` and one for the rule defaults. Line 367: the
  specials named in `cell.lisp`.
  - **REQ-062** (a rule is registered once; cycles are lists), the description: "read by cycle-rule
    and for a new root's rule" loses its second half.
- **DEC-194** (restart file codec), the choice's "falls back to the default rule": that is
  `*default-rule*`, below a root never a root-only one, and the note names the rule taken (DEC-507).
- **DEC-205** (the `:replace` step answer), the choice and the title's ENTRY: the answer carries
  the params it changes, as keys and values (DEC-504).
- **DEC-206** (rule-owned params), "One accessor, rule-params, gives the entry": `rule-params` now
  includes the defaults, and `stored-rule-params` is the entry (DEC-501).
- **DEC-221** (`:width` and `:margin` are root params), "default 1/2", "default 32", "no
  perturbation row", and the note of 2026-12-22 on `*column-rule*`: still root params; their
  defaults, and the column rule's, are in `*rule-defaults*`, config's to change, with a row.
- **DEC-330** (the scroll's duration and easing), "No style slot, shipped special or perturbation
  row": the same amendment.
- **DEC-294** (registry and cycles), "and the source of a new root's rule": that is
  `*default-rule*` (DEC-507).
- **DEC-410** (the column rule is a param of the strip), "one variable holds it until then": the
  table holds it, `*column-rule*` is gone, and a stored nil gives `share-v` (DEC-503).

Found beyond the design's table, for the audit to accept or drop:

- **REQ-035** (handlers), the criterion on `(:replace CHILDREN ENTRY)`: as for DEC-205.
- **REQ-055** (restore), the criterion "restores as the default rule": the substitution below a root.
- `interactions.toml` of SPEC-004, the note ending "falling back to the first of *rules*".
- Notes in **DEC-024** (`:replace CHILDREN ENTRY`) and **DEC-026** ("else `*column-rule*`").

Added by PHASE-06, a default set in the init file:

- **SPEC-004** (restart state), the start diagram (29 to 31) and the hold: when the hold is released, before the
  saved state is applied, the roots the WM started with that nothing has edited take `*default-rule*`.
- **SPEC-005** (extension API), the new entry for `*default-rule*`: set in the init file, it reaches
  the first context and the pinned one too; after the release nothing follows it.
- **DEC-507** (the default rule), "make-cell and resolve-rule with no names read it, and nothing else
  does": the release of the hold reads it too, for the first context and the pinned one.

## Autonomy log

- PHASE-01: split into three code commits and one of review repairs, each green. Why:
  the writers' conversion stands alone as a refactoring. Tier: decided.
- PHASE-01: `docs/control-socket.md`, which EX-7 does not list, now says the query's
  `params` are the stored ones. Why: this change made its wording ambiguous. Tier: decided.
- PHASE-01: `*default-decisions*` has rows beyond design section 5's table: the camera
  that centres (`:width`), an edge facing the master and a refit past a column of bars
  (`:left-max`). Why: readers no listed decision reaches. Tier: decided; design drift for
  audit.
- PHASE-01: the mirror always stores `:left-max`, even when that equals the default (a
  default of 1 with one window a side). Why: EX-4 asks only `with-left-count` and
  `move-divider` to compare, and it cannot happen as shipped; design section 5's "an edit
  that changes no param stores nothing" reads wider. Tier: deferred to audit.
- PHASE-01: `fold-frames`' set-up moved from `t/animation.lisp` to `t/fixtures/plans.lisp`,
  an edit outside EX-8's three kinds. Why: STD-003, two users; no expectation changed.
  Tier: decided.
- PHASE-01, defect for the backlog (predates the slice; added to ISS-075): test helpers defined
  twice, the later silently replacing the earlier, as the build log's "redefining" lines
  show: `rect-form` (`t/fixtures/oracle.lisp`, `t/tree-literal.lisp`), `focused-after`,
  `link-to`. Tier: deferred.
- PHASE-02: tests beyond those the three rows name also state their params or went: three that
  only a second unusual table showed (`t/tree.lisp`, `t/span-commands.lisp`), and two pins of
  the literal fallbacks (`t/rules.lisp`). Why: the phase's objective is no test on a shipped
  default. Tier: decided.
- PHASE-02: the key check also refuses a key the shipped entry lacks. Why: a misspelt key
  would perturb nothing. Tier: decided.
- PHASE-02: a rule that gains an entry in the table without a row is not noticed; design
  section 5's "a default added later without a perturbation fails there" holds only for a new
  key of a rule that has a row. Why: EX-2 asks no more. Tier: deferred to audit.
- PHASE-03: `placements-of` in `t/rules.lisp` puts `*master-params*` under a direct
  `master-stack` call's params, instead of each call stating them. Why: EX-6 with STD-003; its
  docstring says so. Tier: decided.
- PHASE-03: no test notices a fallback put back at a `:left-max` read, since `left-count` reads
  nil as 0; only VA-1's grep guards it. Why: a test would pin an accident of `left-count`. A rule
  derived from `master-stack` with no `:left-max` therefore does not fail, against the letter of
  EX-5; one with no `:ratio` does. Tier: decided; for audit.
- PHASE-03: `docs/layout.md` tells a rule that uses `orrery.model:tab-reserve` to supply
  `:bar-height`. Why: the reserve no longer reads the style. Neither name is exported by
  `orrery`. Tier: decided.
- PHASE-03, for the backlog (minted as ISS-085 in the default checkout): `scripts/perturb-defaults.lisp` prints an empty
  `failed tests:` when a row's own check stops the run; it should print the error. Tier: deferred.
- PHASE-04: the restore note says "it takes the rule X", not "the default rule X". Why: below a
  root the rule taken may not be the default. Tier: decided.
- PHASE-04, closed: a `*default-rule*` set in the init file did not reach the first context and the
  pinned one, which are made before it loads. Fixed in PHASE-06 by user ruling. Tier: closed.
- PHASE-04, for the audit: a nested container whose saved rule does resolve, and is root-only, is
  kept. It takes an edited file, or a rule made root-only between two runs. Older than the slice,
  and design section 4 speaks only of rules that do not resolve. Tier: deferred.
- PHASE-05: `an-invalid-default-stops-only-its-own-rules-motion` also checks what the warning names.
  Why: VA-1 found its reader without a test. Tier: decided.
- PHASE-05: the delta list has four entries beyond the design's table (REQ-035, REQ-055, SPEC-004's
  `interactions.toml`, notes in DEC-024 and DEC-026). Why: they state what the slice changed. Tier:
  decided; for audit.
- PHASE-06: a flag on the cell, not the identity of the tree, says that nothing touched a root. Why:
  a rule set to the value it has leaves the same tree. Any stored edit counts as a touch, so a command
  that changes nothing on an empty root (`mirror`, `cycle-share`) ends the following too. Tier: decided.
- PHASE-06: a context made during the hold, by the init file or as the trailing one the sequence rules
  add, keeps the default of its own moment. An init file that names the first context and only then
  sets the default has a trailing context with the old one. Why: design section 4 names only the first
  and the pinned. Tier: decided; for audit.
- PHASE-06: the step is contained and reported, which the design does not say. Why: a default of the
  wrong type would put the restore off to a later sequence, after adoption. Tier: decided.
- PHASE-06: a default that names no function now reaches the first context too, whose windows are then
  not laid out until its rule is set, as in any later context. Why: the consequence of the ruling.
  Tier: decided; for audit.
- PHASE-06: a restore interrupted during its install leaves the first contexts with the new default;
  it is still not retried. Tier: decided.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-26 · PHASE-06 completed, ready for audit · in jj workspace sl-039

### Produced

- Design, locked at run revision 48: `design.md`
- DEC-501 to DEC-507
- RV-313, the review pass
- `plan.toml`, `plan.md`, `commitment-ledger.toml`; RV-314 and RV-315, the
  plan's reviews
- The code: PHASE-01 to PHASE-06, commits as `boundaries.toml` of the workspace has them; one
  record per phase above

### Learned

- The design supersedes the triage notes and `research/research.md` above where
  they differ.
- The traps of each phase record. Candidates for a memory: an inherited `CL_SOURCE_REGISTRY` in
  `nix develop`; changing each reader in turn to test that a table of decisions is complete.

### Open

- RV-313 F-1 is carried by PHASE-01/EX-5 and PHASE-01/VT-4. The raiser has verified
  all five findings of RV-313, at design level.
- At reconcile: "Deltas owed at reconcile" above.
- For the audit first: PHASE-06 and its passage in design section 4, added after the lock without a
  review round; then the entries marked for audit.
- Backlog items to mint in the default checkout: the texts in the Autonomy log (test helpers defined
  twice; the perturbation script's empty `failed tests:`).
