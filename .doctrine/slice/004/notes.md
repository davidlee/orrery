# Notes SL-004: Nested containers: tree edits, collapse, insertion hint and directional move

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design triage (2026-12-04, run dr-01a23e82)

- Constraining governance (awaiting user confirmation): ADR-002, ADR-003,
  ADR-004 (§2 traits, §4 canonical form and hint, §5 derived focus, §6
  plan), ADR-005 (per-cell scoping only), POL-001; DEC-018 (directional
  focus and move), DEC-011 (default root keymap; this slice amends it),
  CON-001 / DEC-017 (every operation has a key); REQ-014 (criteria 2, 3),
  REQ-024, REQ-025; CPT-001..004. Inherited from SL-003's locked design:
  edge resize passes to the nearest ancestor that has the edge; arrows
  are reserved for directional operations.
- Open questions: the inquiry map (`doctrine design tree SL-004`).
- Risks:
  - `master-stack` declares axis `:horizontal`, but its stack is vertical
    (`src/model/builtin-rules.lisp:70-72`). A directional move or an
    ancestor climb that reads only the `axis` trait does nothing for
    "down" inside the stack. The axis trait alone may not carry enough.
  - Focus is always a window, so no command can address an ancestor
    container. Once the tree nests, the root's rule cannot be changed
    while a nested window is focused (`set-rule` acts on the focused
    window's container).
  - Arrows become directional, so hidden `overlay` tabs are unreachable
    by the arrow keys; tree-order focus needs other keys.
  - RSK-001 (zero-area window holds focus): nesting widens its reach;
    directional focus is the first focus operation that reads the plan.
- Assumptions:
  - One cell, one output: directional focus is intra-cell.
  - The stored plan survives between manage sequences (SL-003 design),
    so a command may read it.
- Shaping facts:
  - `normalise`, the evaluator and `active-child` are already recursive
    (verified by reading `tree.lisp`, `plan.lisp`).
  - `adopt-window` is the only production caller of `tree-insert`, and
    it places by the seat's focus, not by a stored target
    (`src/wm/wm.lisp:106-115`). The hint's target may differ from the
    focus at insert time.
  - A weight belongs to the place in the parent, not to the item
    (`child` docstring). A move between containers must choose a weight.
  - `tree-container-of` returns the root for an absent window;
    `cycle-rule` depends on it (IMP-021 removes this).
  - Model band: no hymns key matches this model; none loaded.

## Design inquiry notes (2026-12-04)

- Centred master (user, during inq-directional-move): wanted with uneven
  panes (1-2 windows left, 5+ right) and stable membership, so it is a
  built structure `share-h(share-v, master, share-v)`, not a positional
  rule. SL-004's operations can build it by hand. Follow-up candidates,
  not scope: a command that arranges a cell into a preset tree; an empty
  pane that persists (empty frames, ADR-004 neutral consequence);
  promote across panes.
- `master-stack` stays the only multi-axis positional rule; write its
  placement and its direction handler over one slot function (same
  hazard as DEC-021).
- Swap cursor: IDE-002. Swap across containers: IMP-028.
- Centred master, user's leaning (not a decision; non-goal here): the
  structural form, for consistency (compose existing behaviours, no
  parallel ones) and because a cross-container swap (IMP-028) can keep
  both panes' sizes. 'Split at a count' keeps one nice property the
  structure lacks: a remembered large pane with the other taking overflow.
- inq-directional-move, skeleton confirmed by the user (2026-12-04):
  (1) a neighbour in direction D: a window, move within the container; a
  container, enter it; (2) no neighbour: climb to the first ancestor with
  room beside the subtree and land beside it, one step per press, not
  entering what lies beyond; (3) no ancestor has room: nothing happens (no
  i3-style re-orienting of the root). User's reason for (2): pressing the
  same key twice to enter is easy; alternating move and ascend keys to
  become a peer is not.
- inq-directional-move, entry and extensibility, agreed by the user
  (2026-12-04):
  - Landing when W enters container S: axis parallel to the move, the
    near end (first moving right/down, last moving left/up); axis
    perpendicular, or no axis and no handler (`overlay`), by
    `*entry-position*`: `:after-recent` (default; after S's most recently
    focused child, else after the first) or `:last`; nested
    `master-stack`, its handler decides (proposed: from the left W
    becomes master, otherwise bottom of the stack).
  - Entry is one level: W lands in S itself; no i3-style descent.
  - Direction handlers are called with keyword arguments and must accept
    unknown keys, so inputs can be added without touching handlers.
  - No context placeholder in L1. Commands (L5) read the cell, history
    and options and pass plain values; IMP-003 changes only that layer.
    Policies enter L1 as arguments, never as specials read inside L1, and
    are not stored in the tree.
- inq-directional-move, handler vocabulary agreed by the user
  (2026-12-04): three questions (step, beside, entry), answered with a
  position (`:first`, `:last`, `(:before X)`, `(:after X)`, and for step
  `(:swap X)`) or nil. A step answer naming a container sibling means
  enter it; that rule is generic, not per handler. 'room' is renamed
  'beside': it asks about direction, not capacity.
- Capacity and panes (master as a composed tree): IDE-003, not scope.
- inq-directional-move, confirmed by the user (2026-12-04):
  - `master-stack` stays flat, one master, no new params (IDE-003 holds
    the composed form).
  - Handler answers record swap versus movement: master <-> stack is
    `(:swap ...)`; vertical moves in the stack, moves along a share axis
    and along an overlay's order are `(:before/:after neighbour)`.
  - `overlay`: a window at the end of the order leaves the container; an
    `overlay` ancestor is passed over in a climb (beside -> nil). To make
    the window a tab again, move back towards the overlay: it enters.
- User remark (2026-12-04): the next slice probably needs to deal with
  rendering. Waiting on drawn markers: the hint's lifetime (DEC-025), the
  swap cursor (IDE-002), container selection (IDE-004), tab bars and with
  them the auto-normalisation doubt (DEC-026), IDE-001.
- DEC-030: the user confirmed (2026-12-04) swap-next / swap-previous on
  Super+Shift+Next / Super+Shift+Prior, which was the agent's reading.

## Drafting notes (2026-12-04; agent proposals worked out before drafting, NOT yet reviewed by the user)

Shapes the drafting agent may start from. Each is a proposal; the DECs
bind, these do not. Verify against the code before writing them down.

- Sections, in SL-003's style (`.doctrine/slice/003/design.md`): overview;
  defined terms; tree (targets, lineage, positions); rules (axis source,
  direction traits, built-in answers, edge handlers); directional move;
  making containers (tree-group, hint); resize climb; directional focus and
  the on-demand plan; cell and adopt; commands and bindings; verification;
  code impact (with the reconciliation revision table and open items).
- Tree: `lineage (tree window)` -> `(window parent ... root)` or nil;
  `replant (lineage new)` replaces the lineage's first item in its parent
  and rebuilds upward, weights kept; any tail of a lineage is a lineage, so
  an edit of a container is `replant` on the tail. `tree-container-of
  (tree target)` is the DEC-020 resolver. `update-container-of` and
  `update-child` go.
- Positions, two levels. Tree level (tree-insert): `:first`, `:last`,
  `(:after w)`, `(:before w)`, `(:beside target side)`. Container level
  (handler answers, naming child structs as move-edge handlers do):
  `:first`, `:last`, `(:before c)`, `(:after c)`, `(:swap c)`.
- Traits: three handler slots, `step`, `beside`, `entry`, nil meaning the
  default (from the axis; from order when there is no axis). Signatures:
  step and beside `(container child direction &key history entry-position
  &allow-other-keys)`; entry `(container direction &key ...)`. One slot
  with a question argument is the alternative; pick one in the draft and
  say why.
- `edge-direction (axis edge)` in resize.lisp already maps a direction to
  `:previous` / `:next` / nil on an axis; the default direction handlers
  reuse it (move it to the new `direction.lisp`). `active-child` and
  `most-recent-child` (plan.lisp) give 'most recently focused child';
  check ASDF load order (model is serial: rule, tree, builtin-rules,
  resize, plan).
- `overlay` can drop `ignore-move-edge`: the default edge handler with no
  axis finds no giver, which under DEC-028 is nil, the climb.
  `master-stack` with a lone child returns nil too.
- `tree-group`: proposed signature `(tree-group tree anchor members rule)`,
  MEMBERS an ordered list of windows that includes ANCHOR; the group takes
  the anchor's place. This answers the Codex watchpoint on child order:
  `group-left` from b on `a b c` passes `(a b)`. Weight proposal (DEC-026,
  still unreviewed): the group's weight is the sum of the members that were
  the anchor's siblings (anchor included), and they keep their weights
  inside; a member from elsewhere enters at 1 and adds nothing. Claim exact
  geometry preservation only for adjacent siblings on the same share axis.
  The hint's container-making case shares the internal function.
- `side-rule (direction)`: share-h for :left/:right, share-v for
  :top/:bottom; used by the hint and as `group`'s default rule.
- `policy-position (policy focused &optional hint)` returns `(:beside
  target side)` when the hint's target is the focused window. Cell: a
  `hint` slot; writers set (split command), take (adopt; returns and
  clears, used or not), and `cell-remove-windows` (clears when the target
  is removed).
- On-demand plan: one function supplies area and history for both
  `arrange` (which stores) and plan-reading commands (which do not), so
  the two cannot disagree. Working name `fresh-plan`; `current-plan` is
  taken by a test helper in `t/headless.lisp`.
- Directional move takes the invoking seat's focus history for recency;
  the on-demand plan takes the primary seat's (DEC-032). State both.
- Commands: one macro defining the four commands of a family (-left,
  -right, -up, -down -> :left, :right, :top, :bottom); the existing
  `define-resize-command` (eight commands) can be re-expressed with it.
  `*entry-position*` lives in commands.lisp beside `*resize-step*`.
- Directional focus arithmetic: half-open rects, so the strict pass is
  'near edge >= my far edge' exactly; compare doubled centres to stay in
  integers; ties go to plan order.
- Design-target selectors to record (draft.selectors): src/model/{tree,
  rule,builtin-rules,resize,plan,lists,direction(new)}.lisp, src/wm/{cell,
  wm}.lisp, src/commands/commands.lisp, src/packages.lisp, orrery.asd,
  t/**, README.md.
- Unrelated tree state: a second jj workspace, `render-proto`
  (`.worktrees/render-proto`), holds an off-the-books prototype commit
  (WM-drawn borders, tab bar, selection frame) as a child of this
  workspace's commits; it touches `src/wm/wm.lisp` and
  `src/session/session.lisp`. Not this slice's; every snapshot here
  rebases it. Leave it alone.
- `AGENTS.md` is modified in the working copy from before this session;
  not this slice's. Commit `.doctrine` with `jj split .doctrine -m ...`.

## Draft status (2026-12-04, second session)

- All twelve sections declared and materialised (run rev 50, stage
  drafting; `drafting→reviewing` is ready but not taken: the user has not
  read the draft). Section ids are in lexical order, not numeric: reading
  order is sec-1, sec-10, sec-11, sec-12, sec-2 … sec-9 (the engine sorts
  ids as text; ids cannot be removed once declared).
- Where the draft departs from the drafting notes above:
  - `edge-direction` becomes `axis-step` in `rule.lisp`, not
    `direction.lisp`: `resize.lisp` loads before `plan.lisp`, and
    `direction.lisp` must load after it (`most-recent-child`).
  - Handlers take `&rest inputs`; `entry-anchor` is the only reader of
    `:history` and `:entry-position`.
  - `rule-handler (rule question)` is one lookup for four slots and
    replaces `move-edge-handler`.
  - Group weights: the notes' rule contradicts DEC-025 when the anchor's
    weight is not 1 (the hint's container holds target and newcomer at 1
    each). Drafted rule: an anchor with no sibling in the group gets
    weight 1 inside. The user agreed (2026-12-04, 'agreed').
  - `fresh-plan` rests on `plan-inputs` (wm.lisp) and `evaluate-cell`
    (cell.lisp).
- Found: DEC-030 says 35 bindings; its own table gives 34. Listed in the
  design's revision table.

## Review notes (2026-12-04, RV-014)

- Codex pass, seven findings, all disposed; chronology on the ledger.
- User ruling on RV-014's F-1 (reply 'A'): the master's swap partner under
  `:after-recent` with no stack window in the history is the first stack
  window; DEC-024's "or the last" means the `:last` entry position.
- Three reviewers' passes, 15 findings, all verified by the raiser: Codex
  at rev 54 (F-1..F-7) and again on the repairs (F-8..F-10); a pi second
  reader at rev 63 (F-11..F-15), each point checked before it was
  recorded. Final text: rev 71.
- **A further pass: none needed before planning** (written after the last
  pass, 2026-12-04). The last two rounds found only wording that
  overclaimed and tests that could not tell two implementations apart;
  no finding changed a decision or an algorithm. What a later pass would
  probe is left to implementation, where it is cheaper to settle: the
  worked-case tables against the real `tree-move` and `tree-group`; the
  two-seat cases against the WM fixture; `plan-neighbour` on real
  geometry (RSK-001, zero-area focus).
- The Codex companion (`codex:ask --resume`) stalls when the user has
  the same Codex thread open in a terminal; ask before resuming.

## Implementation run (2026-12-04, /super-orchestrator seat)

Working plan: `orchestration.md` (charters A–E, worker table, per-phase
pattern, risks, tripwires, standing facts). Charters point here and there
instead of restating.

Preflight:
- Plan: design locked (run rev 74); plan reviews RV-015, RV-016 concluded;
  phase sheets 01–08 materialised (stubs; each charter phase-plans them).
- quotient probe: skipped. Workers are Anthropic only (user direction):
  `capsule-worker` with a `model` override, Sonnet or Opus per
  orchestration.md; a struggling Sonnet worker is replaced by Opus.
- Background tasks: `CLAUDE_CODE_DISABLE_BACKGROUND_TASKS` unset, so spawns
  run in the background and notify. Spawn depth: unset (OK).
- Permission mode: no `defaultMode` in settings; launch mode not visible.
  In `default` mode child prompts stall the run.
- Baseline (host): `direnv exec . just gate` green, 1016 checks, lint 0
  warnings (~2 s); `direnv exec . just integration` 151 checks green
  (~11 s).
- Base revision for PHASE-08/VA-3: fd768057 (orchestration sketch; parent
  14e63f85, last pre-implementation commit).
- Other writers: uncommitted SL-005 design work in the working copy
  (`.doctrine/slice/005/`, `.doctrine/knowledge/decision/035..038*`,
  `.doctrine/backlog/idea/005*`, `.doctrine/backlog/improvement/029..031*`)
  and the user's `AGENTS.md`. Never touch or commit them; commit only
  named paths; `jj st` before each commit.

## Autonomy log
<!-- one line per envelope decision: phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · named trees as a keyword-keyed plist (`named-form`/`named-tree`), not variables · avoids shadowing the `master-stack` rule and FiveAM exports · decided
- PHASE-01 · `:root` reserved by a window type: nil and `:root` are type errors for window-level edits and `tree-insert`'s window; `lineage` of `:root` is nil · design says `:root` is never a window but gives no row for it; a type error keeps it out of every tree · decided
- PHASE-01 · container positions name child structs, tree positions name windows · design § The four questions (handler answers name child structs) · decided
- PHASE-01 · `windows-conserved` replaces `edits-leave-each-window-in-the-tree-once` · strictly stronger (literal-seeded expectation, independent walk, plan ids); keeping both duplicates · decided
- PHASE-01 · plan ids read through one test helper `plan-windows` · DEC-035 makes the plan a struct in SL-005; one place to change · decided
- PHASE-01 · property generator `random-position` also draws `(:before w)` (orchestrator edit after red) · exercises the new tree position in every edit property · decided

- PHASE-01 · t/rules.lisp `edge-move-of-an-unknown-window-changes-nothing`: its nil row became `edge-move-of-nil-is-a-type-error` (orchestrator edit) · the red sweep missed it; DEC-020 makes nil a type error · decided
- PHASE-01 · fresh Opus review: F-1..F-8, F-10 accepted and fixed; F-9 (opaque error for a non-member anchor) tolerated, outside documented preconditions; F-11 (canonical property bites only from nested roots until PHASE-04 adds tree-group) noted; `literal-windows` sharing `weighted-form-p` with `tree-of` tolerated (literal syntax, not traversal) · /feedback on evidence · decided
- PHASE-01 · `edit-container` no longer normalises when the target is an absent window (returns input eq; pinned by a test) · DEC-020 table "its input, eq"; review F-1 · decided

- PHASE-02 · all six `rule-traits-*` readers become real orrery.model exports and join the facade · design § Code impact "the trait readers" read as all of them · decided
- PHASE-02 · test helper `with-rule-traits` (t/tree-literal.lisp) binds a global rule's traits and restores them · trait tests on share-h must not leak; PHASE-03 reuses it · decided
- PHASE-02 · `edge-move-climbs` replaces `edge-moves-keep-the-sum-and-the-floor` (flat + nested roots; one changed container wherever it sits; bystanders eq) plus guard `edge-move-generator-reaches-an-ancestor` · strictly stronger; the guard stops the property passing for want of climbs · decided
- PHASE-02 · test renamed `rule-handler-of-master-stack-is-master-stack-move-edge` (orchestrator) · old name contained the substring `move-edge-handler`, which VA-1's grep must not find · decided
- PHASE-02 · no geometry needed for "delta as a fraction of that container's extent": trade-weight and the divider already work in the container's own shares · design § Resize: the climb · decided
- PHASE-02 · review skipped (discretionary): small tabulated phase, every contract has a biting negative control · decided

- PHASE-03 · entering an EMPTY container (only in non-canonical generated trees) makes the window its only child: `default-entry` answers `:last` when `entry-anchor` finds no child · red worker found the case; the design is silent; "entry is never nil" kept · decided
- PHASE-03 · `handlers-agree-with-geometry` calls the rule function directly in a nominal rect (exact rationals) · design § Geometry is the test oracle names "the rule's own placement"; the evaluator's rounding is not involved, so no design gap (charter tripwire not triggered) · decided
- PHASE-03 · guard test renamed `move-generator-includes-steps-enters-and-climbs` (orchestrator) · red worker named it `edge-move-…` · decided
- PHASE-03 · `climb-answer` (one lineage climb, shared by resize and tree-move) and `with-item` live in tree.lisp · review F-4/F-5 · decided
- PHASE-03 · generated moves name their window by index into the tree's windows at apply time (`(:move :nth K side . inputs)`); share of moves that change the tree 16%→31% flat, 35%→51% nested · review F-2, EX-5 "biased toward valid moves" · decided
- PHASE-03 · fresh Opus review F-1..F-12: F-1 (no along-axis enter), F-2, F-3 (multi-level climb), F-4, F-5, F-7 (token-only test removed; `(tree-move ` now in `apply-move`), F-8 (empty-container tests), F-9..F-12 accepted and fixed; F-6 (entry-anchor repeats active-child; plan.lisp frozen) deferred to CHR-006 · /feedback on evidence · decided / deferred
- PHASE-04 · exports: `tree-group`, `side-rule` real (PHASE-07 commands); `group-children`, `side-ordered` test hooks; facade unchanged · design § Code impact names no facade change · decided
- PHASE-04 · absent members are dropped before tree-group's eq checks (an extra absent member does not defeat an eq row) · design "absent members are ignored" · decided
- PHASE-04 · property runner: immutable `run-state` (tree, focused, hint) and one fold `run-steps`; steps `:focus`, `:hint`, `:adopt`, `:group` drawn at apply time; adopt focuses the inserted window, the hint lapses on every adopt and when its target is removed · EX-5 "as adopt-window will"; review F-1 · decided
- PHASE-04 · fresh Opus review F-1..F-8: F-1..F-6 accepted and fixed (runner models adopt focus and hint clearing; hint-lifetime test, made to bite on clearing by the orchestrator; lineage computed once; one edit-holder branch in tree-insert; docstrings; `simple-error` replaces the `caller-error` type); F-7 (remove-without-normalise not observable) noted; F-8 (opaque rules always nest, e.g. grouping an overlay's tabs under overlay) design-conformant, flagged for PHASE-07 · /feedback on evidence · decided
- PHASE-05 · exports: `plan-neighbour` real (PHASE-07 commands), `side-span` test hook · design § Code impact · decided
- PHASE-05 · plan entries walked in one loop in `plan-neighbour` (L1); the new property walks entries directly in the test too, alongside `plan-windows` · DEC-035: SL-005 changes these two spots · decided
- PHASE-05 · review skipped (discretionary): small, fully specified phase; every contract has a biting negative control · decided
- PHASE-06 · exports: `cell-hint`, `set-hint`, `fresh-plan` real (PHASE-07 commands, REPL); `take-hint`, `evaluate-cell`, `plan-inputs` test hooks; facade unchanged · design § Code impact · decided
- PHASE-06 · `make-cell` takes no `:hint`; tests set one with `set-hint` · keeps the three writers the only writers (VA-1) · decided
- PHASE-06 · `evaluate-or-warn` folded into `evaluate-cell` · its only caller was `replan` · decided
- PHASE-06 · EX-4 vs the `step-run` model: they agree (insert at policy-position with the hint; hint lapses on every adopt; adopted window focused; removing the target clears it). Two model-only differences left as they are: the model focuses only when the tree changed (unreachable: adopted windows are new), and sets focus nil on removing the focused window where the seat falls back to its history (seat behaviour, frozen) · charter C carry-over, review F-6 · decided
- PHASE-06 · fresh Opus review F-1..F-7: F-1 (guard order) fixed by a docstring stating it; F-2 (no-area test could not see a missing short-circuit) fixed, asserts no warning, control bites; F-4 (`replan-stores-what-evaluate-cell-returns`, not independent) removed; F-5 message added; F-3 (failing-rule setup repeats `replanned-with`) tolerated, the helper replans twice and returns warnings, a different shape; F-6, F-7 no change · /feedback on evidence · decided

- PHASE-07 · `side-ordered` (L1) and `seat-focus-history` (L2) moved from test hooks to real exports; facade gains the four directional functions, `*entry-position*`, `cycle-root-rule` and the 16 family commands; `define-side-commands` stays internal · design § Code impact; EX-6 · decided
- PHASE-07 · keymap implements the 34-row table; DEC-030's prose count (35) left for reconciliation · design § Default root keymap · decided
- PHASE-07 · `default-keymap-binds-commands-including-every-resize` replaced by `default-keymap-is-the-designs-table` (exact 34 rows both ways) · EX-4 "asserts the exact table"; strictly stronger · decided
- PHASE-07 · test helpers: `make-focused-seat`, `run-command-as`, `focus-in-order`, `cell-form` (t/fixtures.lisp); `command-wm`, `is-focus-after`, `run-on-stored-plan` (t/commands.lisp); `split-wm`, `split-by-second-seat` (t/cell.lisp); the focus-after-a-move case is a `defparameter` (`*two-overlays*`) in t/commands.lisp, not a named tree · catalogue unchanged; one-off case · decided
- PHASE-07 · hint-taken-once test uses `split-up`: with `split-down` a second use of the hint gives the same tree as the policy · red worker 2 found it; the test must be able to fail · decided
- PHASE-07 · docs: also refreshed the README file-map rows for rule.lisp and resize.lisp and the `*new-window-position*` bullet (hint overrides it) · stale after this slice; EX-6 file map · decided
- PHASE-07 · fresh Opus review F-1..F-6 all accepted and fixed: F-1 `define-side-commands` names independent of `*print-case*` (test added); F-2 one focus loop in the fixtures; F-3 "primary seat's focus" in split docstring and README; F-4 direction.lisp file-map row; F-5 two-seat move test now separates primary/invoking/first/last; F-6 Next/Prior = Page Down/Up · /feedback on evidence · decided
- PHASE-07 · stale README items left alone: § Status (pre-SL-004), `master-and-stack` missing from the built-in rule lists · out of phase scope; for /close's doc sweep · deferred
- PHASE-08 · one Opus worker wrote the three tests and the control script; no src change was needed · charter F worker plan · decided
- PHASE-08 · `spawn-recording-window` waits for the window in the tree (not only `wm-windows`) and returns `(values file window)` · `install-tree` replaces the tree, and a window adopted after it would be inserted twice; existing callers use the first value · decided
- PHASE-08 · test 2 presses `Super+Shift+Right` instead of calling `move-right`, so it also covers the binding; its control set has both `tree-move` no-op and the key unbound · VA-1 names either · decided
- PHASE-08 · fresh review skipped (discretionary): orchestrator read every test for passive observation and discrimination; each test also fails under the pre-slice binding (test 2: old `Super+Shift+Right` = swap-next gives a non-flat layout; test 3: old focus-next reaches c), and all four controls bite · decided

## PHASE-01 verification (2026-12-04)

- Commit bc9e5958 `feat(SL-004): PHASE-01 targets, lineage and positions (IMP-021)`; record-delta done.
- Gates (host, after review fixes): `just test` 1132 checks, 0 fail (baseline 1016); `just lint` 0 warnings; `just integration` 151 checks, 0 fail.
- New tests: all 36 new test names from the diff found by `fiveam:get-test` and passed by `fiveam:run!` by name (plus 2 added by review fixes, in the 1132).
- Negative controls (loaded-image fdefinition swaps, restored in unwind-protect; all pass after): `normalise`→identity fails `edits-keep-canonical-form`; `tree-insert`→no-op fails `windows-conserved`; `evaluate` dropping its last entry fails `windows-conserved` (plan ids are checked); `target-lineage` with the old root fallback fails `tree-container-of-resolves-a-target` and `set-rule-and-cycle-rule-ignore-a-focus-outside-the-tree`; `replant` copying everything fails `replant-shares-every-subtree-off-the-lineage` and `replant-with-the-item-it-replaces-returns-the-input`. Reviewer separately: `tree-windows`→nil leaves `windows-conserved` passing (independent walk).
- VA-1: grep of src/ and t/ finds no `update-container-of`, `update-child`, no nil-root call of `tree-set-rule`/`tree-set-param`/`tree-container-of`, no `(cons nil *window-pool*)`.
- `verify-vt 4`: PHASE-01 VT-1..4 PASS (later phases FAIL/UNATTRIBUTABLE as expected).
- Workers: Sonnet red tests (1 miss: t/rules.lisp nil row); Opus green (clean, flagged the miss); Opus fresh review (0 blocker/major, 5 minor, 6 nit); Sonnet review fixes (clean).

## PHASE-02 verification (2026-12-04)

- Commit 2bd722b4 `feat(SL-004): PHASE-02 rule handlers, single-sourced axis, resize climb`; record-delta done.
- Gates (host): `just test` 1224 checks, 0 fail; `just lint` 0 warnings; `just integration` 151 checks, 0 fail.
- New tests ran by name (fiveam:run in a loaded image): the rule-lookups, direction-handlers and resize-climb suites in t/rules.lisp, `edge-move-climbs`, `edge-move-generator-reaches-an-ancestor`, `replan-of-a-share-rule-with-no-axis-warns-and-empties-the-plan`.
- Negative controls (fdefinition swaps, restored; all pass after): climb limited to the parent fails climb rows 1 and 4 and the generator guard; eq-answer passed up instead of stopping fails row 2; clamp without floor and a sum-breaking child-plus-weight each fail `edge-move-climbs`; replant copying everything fails `edge-move-climbs` (bystanders); share-h hard-coded horizontal fails the axis-trait test; old default-move-edge (container instead of nil) fails the nil rows.
- VA-1: README reload section, project-orientation reload passage and facade docstring name `rule-traits` and `cell` and the one fresh image; grep of src/ and t/ finds no move-edge-handler, ignore-move-edge, edge-direction.
- `verify-vt 4`: PHASE-01 VT-1..4 and PHASE-02 VT-1..2 PASS.
- Workers: Sonnet red tests (clean; added the generator guard unprompted); Sonnet green (clean, one pass).

## PHASE-03 verification (2026-12-04)

- Commit 1bd68eee `feat(SL-004): PHASE-03 direction handlers and directional move`; record-delta done.
- Gates (host, after review fixes): `just test` 1470 checks, 0 fail; `just lint` 0 warnings; `just integration` 151 checks, 0 fail.
- New tests ran by name (fiveam:run in a loaded image): `default-answers-follow-axis-trait`, `tree-move-worked-cases` (16 design rows), `handlers-agree-with-geometry`, `focused-window-stays-visible`, `move-generator-includes-steps-enters-and-climbs`, plus the edit-sequence properties now carrying moves.
- Negative controls (fdefinition swaps, restored; all pass after): side-order ignoring the axis trait fails `default-answers-follow-axis-trait`; a step to the wrong neighbour fails `handlers-agree-with-geometry`; never entering fails the worked cases and the generator guard; tree-move without normalise fails `edits-keep-canonical-form`; a copy when unchanged fails `an-edit-that-changes-nothing-returns-its-input`; a climb that drops the window fails `windows-conserved`; active-child ignoring history fails `focused-window-stays-visible`. Reviewer: a flipped entry side passed everything before F-1's tests were added.
- VA-1 (read): no handler calls `container-p` (only `take-step`, tree-move's own helper, does); no special variable; inputs passed unread to `entry-anchor`; the only descent is `entry-anchor` → `most-recent-child`, which the design prescribes.
- `verify-vt 4`: PHASE-01 VT-1..4, PHASE-02 VT-1..2, PHASE-03 VT-1..2 PASS.
- Workers: Sonnet red tests (clean; surfaced the empty-container case via a throwaway prototype); Opus green (clean, first run green); Opus fresh review (0 blocker, 2 major, 6 minor, 4 nit); Sonnet review fixes (clean).

## PHASE-04 verification (2026-12-04)

- Commit c90fac28 `feat(SL-004): PHASE-04 group-children, tree-group and the insertion hint`; record-delta done.
- Gates (host, after review fixes): `just test` 1585 checks, 0 fail; `just lint` 0 warnings; `just integration` 151 checks, 0 fail.
- New tests ran (fiveam:run by name in a loaded image): the group-children weights rows, tile stability, side-rule/side-ordered, tree-insert-beside-*, `tree-group-follows-the-design-table` (10 rows) and the tree-group extras, policy-position with a hint, `unfocused-hint-is-ignored`, `group-and-hint-generators-reach-their-paths`, `run-steps-keeps-a-hint-for-one-adopt-and-until-its-target-leaves`.
- Negative controls (fdefinition swaps, restored; all pass after): tree-group without normalise fails `edits-keep-canonical-form` from flat roots only (PHASE-01 review F-11 closed); cross-container members not removed fails `windows-conserved` and the table; group weight = anchor's fails the sibling-sum rows; inside keeps every weight fails weights rows 3 and 5 and the hint row; no eq check fails the table, absent-member rows and `an-edit-that-changes-nothing-returns-its-input`; eq check without the root exception fails the table; hint honoured when unfocused fails `unfocused-hint-is-ignored`; hint ignored fails the generator guard; beside handler ignored fails the beside tests; hint kept across a remove fails the hint-lifetime test.
- `verify-vt 4`: PHASE-01..04 VTs all PASS.
- Workers: Sonnet red tests (clean); Sonnet green (clean, one pass); Opus fresh review (0 blocker/major, 2 minor, 4 nit, 2 observations); Sonnet review fixes (clean; F-2's remove case did not bite, orchestrator fixed).

## PHASE-05 verification (2026-12-04)

- Commit c2d1dd6e `feat(SL-004): PHASE-05 directional focus over a plan`; record-delta done.
- Gates (host): `just test` 1613 checks, 0 fail; `just lint` 0 warnings; `just integration` 151 checks, 0 fail.
- New tests ran by name: `side-span-is-the-extent-along-the-side-signed-towards-it`, the ten `plan-neighbour-*` tests (design figure laid out as a(0 0 100 50) b(120 0 100 50) c(0 70 140 50) d(160 70 60 50)), `directional-focus-goes-beyond` (with guards: some answers, some diagonal fallbacks).
- Negative controls (fdefinition swaps, restored; all pass after): no strict preference fails the farther-strict test and the property; tie to the later entry fails the tie test; wrap fails the no-wrap test and the property; hidden entries treated as visible fail the hidden test and the property; a hidden current window without neighbours fails its test and the property; beyond as `>=` fails the property. (Swapping the `placement-visible-p` accessor had no effect: struct accessors are inlined; redone by wrapping `plan-neighbour`.)
- `verify-vt 4`: PHASE-01..05 VTs all PASS.
- Workers: Sonnet red tests (clean); Sonnet green (clean, one pass).

## PHASE-06 verification (2026-12-04)

- Commit 50f603dc `feat(SL-004): PHASE-06 cell hint, fresh plan and adopt`; record-delta `--start 50f603dc^ --end 50f603dc` (a foreign SL-005 commit 30ece4c8 lies just below it).
- Gates (host, after review fixes): `just test` 1659 checks, 0 fail; `just lint` 0 warnings; `just integration` 151 checks, 0 fail.
- New tests (17, suite `cell`) ran by name in a loaded image and pass: hint set/replace, take-hint, remove clears/keeps, evaluate-cell (plan, no area, failing rule), four adopt-with-hint tests, plan-inputs (primary seat, removed first seat), fresh-plan (stores nothing, sees an edit, defaults to `*wm*`), fresh-plan guard off/on thread.
- Negative controls (fdefinition swaps, restored; suite passes after): take-hint returning nil fails the two hint-use adopt tests; take-hint not clearing fails take-hint and three adopt tests; remove keeping the hint, and remove clearing every hint, each fail their test; evaluate-cell storing fails three evaluate-cell tests and the fresh-plan test; plan-inputs on the first seat regardless of removal fails the plan-inputs test; fresh-plan without the guard fails the off-thread test; fresh-plan storing fails its test; policy-position honouring an unfocused hint fails the ignore test; evaluate-cell without the area short-circuit fails the no-area test (after F-2).
- VA-1 (read; grep `cell-%hint`, `wm-area`, `seat-focus-history` in src/): the hint is written only in `set-hint`, `take-hint`, `cell-remove-windows`; `plan-inputs` is the only chooser of area and history (`arrange`, `fresh-plan` call it); `adopt-window` hands the hint to `policy-position` (L1) with no branch of its own.
- `verify-vt 4`: PHASE-01..06 VTs all PASS.
- Workers: Sonnet red tests (clean; prototyped green in a throwaway image); Sonnet green (clean, one pass); Opus fresh review (0 blocker/major, 3 minor, 4 nit).

## PHASE-07 verification (2026-12-04)

- Commit 18c37657 `feat(SL-004): PHASE-07 directional commands and the default keymap`; record-delta `--start 18c37657^ --end 18c37657` (foreign SL-005 commits 3b08e311, a918ef58 lie below it).
- Gates (host, after review fixes): `just test` 1966 checks, 0 fail; `just lint` 0 warnings; `just integration` 151 checks, 0 fail.
- New tests (VA-2) ran in the gate and by name in a loaded image: the family tests (focus/move/split/group per side, edges, entry position, invoking-seat history), no-focus and empty-plan tests, cycle-root-rule targets, `default-keymap-is-the-designs-table`, the two parse-key tests in t/keys.lisp, the five freshness / focus-after-a-move tests, the seven hint scenarios in t/cell.lisp, the print-case macro test.
- Negative controls (fdefinition swaps, restored; commands, cell, keys suites pass after): neighbour from the stored plan fails the three freshness tests; move with the primary seat's history fails the invoking-seat test; move ignoring `*entry-position*` fails the `:last` test; split always `:bottom` fails the split test, hint-taken-once and second-split; group order reversed fails group-left/up; group ignoring its rule fails the rule test; cycle-root-rule as cycle-rule fails its test; focus moving the primary seat fails the two-seat test; plan-inputs from the invoking seat fails it too; take-hint not clearing fails three hint scenarios; focus/group with an area-ful plan fails the no-area test; `Super+Right` → focus-next fails the keymap test.
- VA-1: keymap in src/commands/commands.lisp compared row by row with design § Default root keymap: 34 rows, all match. README (keys, REPL functions, file map incl. src/model/direction.lisp) and project-orientation (structure, pointer to the key list) read against EX-6.
- Frozen paths: no change under src/model, src/wm, src/session, src/river in this commit.
- `verify-vt 4`: PHASE-01..07 VTs all PASS (PHASE-08 FAIL/UNATTRIBUTABLE, not started).
- Workers: Sonnet red 1-10 (clean); Opus red 11-20 (clean; found the split-down/split-up trap); Opus green (clean, one pass); Sonnet docs (thin on project-orientation; orchestrator completed it); Opus fresh review (0 blocker/major, 3 minor, 3 nit); Sonnet review fixes (clean).

## PHASE-08 verification (2026-12-04)

- Commit 457718a3 `test(SL-004): PHASE-08 headless river tests: split, move out, Super+Right` (t/headless.lisp, t/arrangement.lisp, t/bindings.lisp only); record-delta `--start 457718a3^ --end 457718a3`. PHASE-08 stays `in_progress`: VH-1 (EX-6) is the human's.
- EX-4 / VA-2 (host, orchestrator re-run): `just gate` 1966 checks, 0 fail, lint 0 warnings; `just integration` 162 checks, 0 fail (was 151), ~14 s; output shows SPLIT-DOWN-PUTS-THE-NEXT-WINDOW-BELOW-THE-FOCUSED-ONE, MOVE-RIGHT-TAKES-THE-WINDOW-OUT-OF-ITS-COLUMN, SUPER-RIGHT-FOCUSES-THE-WINDOW-ON-THE-RIGHT-IN-COLUMN-IN-ROW. Worker ran integration three more times: no flakes.
- Tests (read): each sets up inside `in-wm-settled` (install a tree literal over the real windows, focus, and for test 1 `split-down`), then acts (spawn / press) and observes only the passive observer (sizes keyed to proxies, manage count, a new proxy) or client files. No `in-wm` after any action. Expected sizes come from a pure evaluation of an explicit literal in the WM's area, never the stored plan; tests 1 and 2 assert the expected sizes differ from the alternative (unhinted three columns; the column before the move).
- VA-1 controls (loaded-image swaps / keymap rebind, restored in unwind-protect; script `.doctrine/state/slice/004/phase-08-controls.lisp`, gitignored; run by worker twice and by orchestrator once, same result): adopt takes the hint but ignores it → test 1 FAILS ("the windows never reported (… 640 720) (… 640 360) (… 640 360)"); `tree-move` a no-op → test 2 FAILS ("after the move the windows never reported (… 427 720) (… 426 720) (… 427 720)"); `Super+Shift+Right` unbound → test 2 FAILS (same); `Super+Right` → `focus-next` → test 3 FAILS ("the text reached c, next in tree order"; marker never reached d). Restored: all three pass.
- VA-3: `jj diff --from fd768057 --to 457718a3 --stat` over src/model/geometry.lisp, src/model/lists.lisp, src/wm/seat.lisp, src/wm/bindings.lisp, src/river/, src/session/ and src/model/plan.lisp: 0 files changed. t/plan.lisp: one change across the slice (bc9e5958, PHASE-01), `tree-set-rule tree nil` → `:root` in one test's setup (EX-6's allowed nil → `:root`); no assertion changed; plan tests pass in the gate.
- `verify-vt 4`: all 19 VTs PASS (PHASE-01..08).
- Workers: Opus tests + controls (clean, first run green; no src change needed). No review (autonomy log).

## PHASE-08 human check (VH-1)

Outcome 2026-12-04: PASS, all 13 steps (user, in session: "Done, all passed" / "VH pass"). Nothing surprising reported.

Checklist as run: Keys are the default root keymap
(`src/commands/commands.lisp`, `defkeymap`).

Setup:
1. `just nested`; note the `WAYLAND_DISPLAY` it prints.
2. In a SLY REPL from the repo: `(asdf:load-system "orrery")`,
   `(orrery:start :display "wayland-N")`.
3. Four translucent terminals, a b c d in that order (each opens after the
   focused one): four times `(orrery:spawn "foot -o colors.alpha=0.7")`.
   The root starts as `master-stack`.
4. `Super+Shift+w` (cycle-root-rule) once: root becomes `share-h`. See four
   equal columns a b c d.

Build `tabs-in-row` by hand (group and cycle-rule):
5. Focus b with `Super+Left`/`Super+Right` (focus by geometry; d, the
   newest, starts focused).
6. `Super+Alt+Shift+Right` (group-right): b and c go into a new `share-h`
   group of weight 2. See a and d narrower; b and c split the middle half.
7. With b focused, `Super+w` (cycle-rule on b's container) twice:
   `share-h` → `share-v` (b above c) → `overlay`. See one tab (b, focused)
   filling the middle half; c hidden. Through the translucency nothing of c
   shows behind b (hidden, not stacked).
   Note: pressing group again inside the tabs nests a new container instead
   of adding to the tabs: an opaque rule always nests (PHASE-04 review F-8;
   conforms to the design).

Move a tab out and back:
8. Focus b, `Super+Shift+Right` (move-right): b leaves the tabs and becomes
   its own column right of them; the tabs show c alone.
9. `Super+Shift+Left` (move-left): b re-enters the tabs (lands after the
   most recently focused tab, `*entry-position*` `:after-recent`) and stays
   focused, so it is the tab shown.

Split in each direction (the hint holds for the next new window only, and
only while the window it names keeps the focus):
10. Focus a, `Super+Alt+Down` (split-down), then `Super+Return` (a plain
    foot): the new window opens below a, in a's column.
11. Repeat from the new window with `Super+Alt+Up`, `Super+Alt+Left`,
    `Super+Alt+Right`: each new window opens on that side of the focused
    one, sharing its tile.
12. `Super+Left/Right/Up/Down`: focus moves to the window on that side on
    screen, not in tree order; no wrap at the edges.

Resize a tab:
13. Focus the shown tab, `Super+Ctrl+Right` (grow-right) a few times: the
    tab group's right edge moves right and the column beyond it narrows (the
    overlay has no edge of its own, so the resize climbs to the row).
    `Super+Ctrl+Shift+Right` (shrink-right) moves it back.

Pass: every step shows what it says. A miss is a finding for /audit.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-04 · audit done (RV-021, 10 findings verified, concluded); slice status reconcile

### Produced

DEC-020, DEC-021, DEC-022, DEC-023, DEC-024, DEC-025, DEC-026, DEC-027,
DEC-028, DEC-029, DEC-030, DEC-031, DEC-032. IDE-002, IDE-003, IDE-004,
IMP-028. RSK-001 (updated). Slice scope amended.
Audit: RV-021; code fixes 591c9de0; CHR-010, IMP-035.

### Learned

See § Design triage, § Design inquiry notes, § Drafting notes above.
Headless tests: build a known layout by installing a tree literal over the
real windows (`install-tree`, t/headless.lisp) inside `in-wm-settled`, then
act and watch only the observer; predict sizes from the literal, not the
stored plan (§ PHASE-08 verification).
With another slice committing in the same repo, record each phase's delta as
`<sha>^..<sha>`; a wider range pulls foreign commits into conformance's
undeclared cell (RV-021 F-2).

### Open

PHASE-01 done (bc9e5958); PHASE-02 done (2bd722b4); PHASE-03 done (1bd68eee); PHASE-04 done (c90fac28); PHASE-05 done (c2d1dd6e); PHASE-06 done (50f603dc); PHASE-07 done (18c37657); PHASE-08 done (457718a3; VH-1 passed 2026-12-04). Audit RV-021 done. Pending (user, 2026-12-04): a code-quality review on a new code-review RV, with two blind Opus lanes (src, t) and one pi census, as in SL-003's RV-010 leg 1; close waits on its dispositions; fixes in files SL-005 targets are sequenced after SL-005. Next /reconcile from RV-021's Reconciliation Brief (F-1 selector, F-3 governance REVs + SL-003 design, F-8 design § Reap; backlog moves for /close). CHR-006 (entry-anchor/active-child duplication, after the plan.lisp freeze). Opaque-rule groups always nest (PHASE-04 review F-8): conformant; group commands leave it as designed. README § Status fixed in audit (RV-021 F-4); `master-and-stack` is a helper, not a rule (IMP-035).

DEC-030's count (34, not 35). The reconciliation
revision list (inq-revisions disposition; `doctrine design show SL-004`).
RSK-001 (deferred). Auto-normalisation doubt (DEC-026, by use).
