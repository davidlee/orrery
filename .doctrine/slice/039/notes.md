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
- PHASE-01, defect for the backlog (predates the slice; not minted): test helpers defined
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
- PHASE-03, for the backlog (not minted): `scripts/perturb-defaults.lisp` prints an empty
  `failed tests:` when a row's own check stops the run; it should print the error. Tier: deferred.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-26 · PHASE-03 completed · in jj workspace sl-039

### Produced

- Design, locked at run revision 48: `design.md`
- DEC-501 to DEC-507
- RV-313, the review pass
- `plan.toml`, `plan.md`, `commitment-ledger.toml`; RV-314 and RV-315, the
  plan's reviews

### Learned

- The design supersedes the triage notes and `research/research.md` above where
  they differ.

### Open

- RV-313 F-1 is carried by PHASE-01/EX-5 and PHASE-01/VT-4. The raiser has verified
  all five findings of RV-313, at design level.
- At reconcile: the specs and decisions listed in the design's last section.
