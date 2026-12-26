# SL-056 notes

## Harvest

fresh-as-of: closed 2026-12-26; live at 64bc3d8e, audit RV-311, reconciled by REV-065. The rest of this section is from the design stage

**Produced** (design inquiry, each decided by the user, 2026-12-26):

- DEC-492: rising to containers; opt-in on the style entry; against an
  embed's frame.
- DEC-493: a failed classifier is disabled until redefined.
- DEC-494: the budget, 1 ms per classifier's pass, three overruns running.
- DEC-495: a value is one string.
- DEC-498: the WM keeps the latest derivation; the plan slot; a subject's
  style resolved when the plan is made.
- DEC-499: classified changes are laid last.
- DEC-500: `defclassifier`, the WM layer's registry, the `classifiers` query.
- Run dispositions without a record (design.md must carry them): the setting
  is `:classified`; the facade gains `window-attribute` and the rest of
  ISS-082 stays there; verification layers, no river test.
- `slice-056.md` updated to the rulings.

**Learned:**

- `frame-colours` answers only for an embedded container, never a window
  (`src/model/chrome.lisp:931-940`). The handover's "embed frame against
  classification" ruling became DEC-492.
- Chrome's four colour readers each take a whole style and read many
  settings; `render` runs between manage sequences. Hence DEC-498 departs
  from research finding 4.
- `plan-current-p` has one caller outside tests, the drag guard
  (`src/wm/drag.lisp:84`).
- `design apply` processes a batch's declarations in lexical id order: a
  child declared with its parent in one batch can be refused
  ("unknown node"). Declare parents first, in their own submission.

**Open:**

- The seven drafter's choices in design.md sec-8 "Decisions and open
  questions": the user said "sounds good", then accepted the design whole;
  no DEC record of their own.
- Assumptions not measured: a classifier costs microseconds per window;
  garbage-collection pauses are of the order of milliseconds; `assoc` over
  the classified windows is cheap at tens of windows.
- The user may return to border colours for a risen classification
  (DEC-492, last section). No backlog item raised.
- The user's ruling on the event feed (parity with SPEC-001, a
  classification change is `window_changed`) lives in design.md sec-6 only;
  no DEC record.

## Drafting (2026-12-26)

- `design.md` has eight sections (sec-1 to sec-8), all declared through the
  run and materialised. `drafting-ready` attested; the `draft.selectors`
  step discharged.
- The four items under **Open** above are decided in the draft, as the
  drafter's, and listed in sec-8 "Decisions and open questions" with four
  more, for the user to confirm or overrule.
- Adversarial reviewer `orrery.106` reviewed all eight sections by Postal;
  every finding was accepted and is in the text. Its one hold (SPEC-001:
  an event's window carries the `windows` query's fields) went to the user,
  who ruled: parity kept, a classification change is a `window_changed`.
  The reviewer then lifted the hold: no blocker to human review (design
  review only; it claims no runtime proof).
- User, 2026-12-26: review policy `adversarial-then-human`; "sounds good"
  to the drafter's choices listed in sec-8 (not recorded as rulings).
- Stage moved to `reviewing`. Owed there: the reviewer's findings on
  RV-310 and its section attestations; the user's section reviews,
  `review-disposed` and `design-accepted`; runbook steps `review.scope`
  (scope document edited, not yet discharged), `review.selectors`,
  `review.passes`.
- Reviewer findings worth keeping: `arrange-operations` proposes a size in
  every sequence, so the claim is equal proposals, not none (the scope
  document's "no geometry operation" is wrong); a classification record is
  exempt from the 32-key bound; `:on-failure` of `call-contained` runs
  outside the guard; changes merge per colour leaf, not per key.
- Self-found: `:number` is a query field type; the state snapshot does
  carry window attributes (`src/wm/restore.lisp:350`).
- `src/session/**` dropped from the selectors: the registry is in
  `src/wm/classifiers.lisp`.

## Further review passes (2026-12-26)

- `orrery.106` answered by Postal (message `f94c55cb`) against revision 67:
  sec-1 to sec-8 each "reviewed, clear", no open blocker, all its findings
  resolved in the text. It allows citing this as review feedback only: it
  has given no formal attestation, and no consent to RV-310 writes, a
  conclusion or recording by proxy. RV-310 is therefore still empty.
- No further design pass is needed: the reviewer rechecked the last edit
  (the event feed), and the section text has not changed since.
- What remains is for execution, not prose: the three unmeasured cost
  assumptions (sec-8), failure part-way through a classifier's pass, and
  one `window_changed` per completed sequence.
- The `review.scope` and `review.selectors` steps are discharged.

## Lock and plan (2026-12-26)

- The reviewer then got its user's authority: nine findings on RV-310, the
  pass concluded, all eight sections attested (run revision 71). This
  supersedes the "still empty" statement above.
- All nine findings are answered, `fix-now`, route `review`; each repair was
  read in design.md. The reviewer has verified all nine; RV-310 is done.
- Locked at revision 73 on the user's words "accept the design, lock it and
  /plan".
- Every function the design names was found in the tree. Baseline at
  bb4fb819e: `nix develop -c just gate` green (33395 and 488 checks, lint 0
  warnings). Outside `nix develop` the gate fails at `just test`.
- The live config wraps `frame-colours` with three arguments, and promotion
  runs that config: the name and arguments must stay until PHASE-08.

## Implementation run

Prepared 2026-12-26 for a `/super-orchestrator` seat. Read before starting a
phase; the seat adds what its preflight finds.

- **Plan approved (user, 2026-12-26):** "yes, handover for
  /super-orchestrator with anthropic subagents to drive execution".
- **Where (user ruling, 2026-12-26).** jj workspace `sl-056` at
  `/home/david/dev/orrery/.worktrees/sl-056`, based on de739277. All edits,
  builds and doctrine commands for this slice run there. The default workspace
  (`/home/david/dev/orrery`) belongs to other sessions: never write to it. Phase
  sheets, phase status and `boundaries.toml` live in this workspace's own
  `.doctrine/state/`; the last is seeded, so that phase commands do not write to
  the default checkout.
- **main is merged in before PHASE-01** (8850bdb0: ISS-013, ISS-049), so that
  their changes to `orrery.asd` and the test fixtures do not conflict at landing.
  The line merges main and never rebases, so that the commit ids in
  `boundaries.toml` stay valid. Only the seat merges, between charters.
- **New doctrine ids.** Do not mint any here (backlog items, memories, other
  records): ids collide across workspaces. Leave the item's text in the Autonomy
  log; the seat mints it in the default checkout, its one permitted write there
  (user, 2026-12-26).
- **Shell.** The inherited shell's `CL_SOURCE_REGISTRY` may name the default
  checkout, so a bare `sbcl` can test the wrong source; go through `just`, which
  sets it.
- **Live session.** Never reload or restart it, and run no nested session on the
  user's desktop.
- **Background tasks and spawn depth.** Neither variable is set: a spawn runs in
  the background and its parent is woken by a notification.
- **Workers (user ruling).** Anthropic subagents, not pi, as in SL-053. No
  quotient run, so no form probe is needed.
- **Range: PHASE-01 to PHASE-07.** PHASE-08 needs the user's promotion and
  their agreement to change `~/.config/orrery`. No earlier phase edits that
  directory or loads anything into the live session.
- **Version control is jj**, never git for writes: `jj commit <paths> -m ...`.
  `.doctrine` commits apart from code commits. Do not promote, push, rebase or
  move `main` or `stable`.
- **Host gate:** `nix develop -c just gate`. Bare `just gate` fails in an
  inherited shell. Baseline at de739277, 2026-12-26, all green:
  gate 33396 and 488 checks, lint 0 warnings; integration 233 tests, 2014
  checks, 19.1 s of its 25 s budget; check-config; perturb (`all: pass`). The
  unit suite reports 14.8 s over a 5 s budget: that predates the slice.
- **River lock.** Every run that starts a river (integration, perturb,
  check-config, one headless test) goes through it, never nested, with a
  10-minute timeout: `flock -w 540 /run/user/1000/orrery-river.lock nix
  develop -c just integration`. Exit 1 with no output means it was busy.
- **Perturb.** To keep its log use a short TMPDIR inside the shell:
  `nix develop -c env TMPDIR=/tmp/x just perturb`. A long one is reported to
  hang the socket tests.
- **Phase deltas.** On a line other sessions commit to, a late `completed`
  flip can record their commits: compare `boundaries.toml` with the phase's
  code commit, and repair with `slice record-delta --commit ... --force`.

### PHASE-01: the style's `:classified` (0d074291)

- Gate 33499 and 488 checks, lint 0 warnings on a cold cache too; `just perturb
  style` passes. Five mutations of the merge, the sizes and the check each fail
  a test.
- Names in `src/model/style.lisp`: `checked-classified` (a stored entry is
  `((name value) . changes)`, the grammar's own shape, colours integers),
  `merged-classified-changes` (entries' plists in list order to one plist),
  `classified-settings` (that plist and a style to what `style-with` takes).
- An empty side plist or ring list (`:inner-border ()`, `:rings ()`) is accepted
  and changes no colour: the grammar lets both sides be left out.

### PHASE-02: classifications and subject styles on the plan (77818455)

- Gate 33594 and 488 checks, lint 0 warnings on a cold cache too; integration 233
  tests, 2014 checks. Mutations of order, rising, holding tree, container
  filter and the `-with` functions each fail a test. Two cannot be seen: an
  entry applied twice in its own place, and classifying before the zoom, which
  changes no entry or lineage.
- Names: `classified-plan`, `subject-styles`, `subject-style` in
  `src/model/plan.lisp`; `+pair-keys+` and `pair-changes` in `style.lisp`.
  `orrery.model` exports `subject-style`, `plan-classifications`,
  `plan-subject-styles`, `plan-inputs-classifications`.
- For PHASE-03: `subject-style` answers (values style changes). The changes'
  key order is unspecified; read them with `getf`. A subject with only an empty
  side plist has an entry whose style equals the plan's.
- For PHASE-05: `plan-inputs-with ... :classifications` takes
  `((window . ((name . value) ...)) ...)`, names lowercased strings.
- Test helpers beside the plan tests: `classified-style`, `classified-inputs`,
  `classified-shown-plan`, `records`, `changes-of`. Move to `t/fixtures/` when
  `t/chrome.lisp` uses them (STD-003).
- Trap: the test files share one package, so a helper named like a fixture
  replaces it with no warning and fails unrelated tests. Search `t/` first.
- The unit suite's check count varies by one between runs of the same tree
  (33593 or 33594), all passing. Not traced.

### PHASE-03: chrome draws a subject's own colours (9d07fd64)

- Gate 33629 and 488 checks, lint 0 warnings on a cold cache too; integration 233
  tests, 2014 checks. Mutations of each reader (bar, tab, ring, shadow), the
  order against the frame (bar, tab), the minimised fallback (bar, tab) and the
  mixed inactive tab each fail a test; so do an entry that widens a ring and a
  proposal that depends on a classification.
- VA-1: `jj diff --git t/chrome.lisp` for 9d07fd64 has no removed line: 210 lines
  added at the end, six tests and their helpers. No existing chrome test changed.
- `frame-colours` is unchanged and still called from `child-bar-steps` and
  `tab-colours`, but not where an entry set the state's pair, so a classified
  pair wins over the live config's wrap too, as plan.md expects. That config
  classifies nothing until PHASE-08.
- `tab-colours` takes the subject's changes as an optional fifth argument.
- Helpers moved to `t/fixtures/`: `classified-style` and `embed-frame` with its two
  colours (`styles.lisp`); `classified-inputs`, `classified-shown-plan`, `item-at`,
  `records` (`plans.lisp`), and a new `shown-host`, which `embedded-plan` now uses.

### PHASE-04: the classifier kind (3504e98d)

- Gate 33743 and 488 checks, lint 0 warnings on a cold cache too; integration 233
  tests, 2014 checks; `just perturb classifier-budget` passes (both suites). Each
  rule of the guard, the budget and the registry was broken in turn and a test
  failed: 16 mutations.
- `src/wm/classifiers.lisp`: `(classify-windows windows &key classifiers budget
  clock)` answers a `derivation`; `derivation-values` and `derivation-sources` are
  `((window . ((name . string) ...)) ...)`, sorted by name, in the order of
  WINDOWS, with no entry for an unclassified window. The values are the shape
  `plan-inputs-with ... :classifications` takes.
- Health for PHASE-06's query, all exported readers: `classifier-failure` (NIL or
  one bounded line; NIL means enabled, see `classifier-enabled-p`),
  `classifier-worst-time` (milliseconds, an exact rational: make it a float before
  JSON), `classifier-overruns`.
- An Opus review found two escapes, both fixed. A budget that is not a real number
  signalled outside the guard; it now means no limit. `(break)`, or `error` of a
  condition that is not serious, reached the session's debugger hook, which skips
  the whole sequence and leaves the classifier enabled; `run-classifier` now binds
  that hook, so both disable the classifier.
- Left as they are: a classifier that invokes a restart or throws to an outer tag
  escapes; one that never returns hangs the WM thread (the design has no timeout).
- `call-unhandled` moved from `t/skipping.lisp` to `t/fixtures/faults.lisp`.
- For PHASE-05: tests that register a classifier can reuse `with-no-classifiers`
  of `t/classifiers.lisp`; move it to `t/fixtures/` then.

### PHASE-05: the derive step (8825828a)

- Gate 33781 and 488 checks, lint 0 warnings on a cold cache too; integration 233
  tests, 2014 checks, 19.1 s. Twelve mutations each fail a test: the step's place
  (late, early, in a stop phase, missing), the window set, containment, the slot's
  class, its hand-off and its reader.
- In `src/wm/wm.lisp`: the slot `derived-classifications` (`:e3`), its one writer
  `derive-classifications`, called in `manage` right before `arrange`, and the reader
  `(window-classifications wm window)`, two values, exported from `orrery.wm` only.
- The slot starts as `(classify-windows '() :classifiers '())`, so that making a WM
  times no registered classifier.
- Test helpers in `t/classifiers.lisp`: `with-classifying-manage`, `classifying-wm`,
  `define-toy-state`, `write-k`. They bind an empty root keymap: with the shipped one
  `manage` on a hand-built WM ends early, and `manage-sent` only records the error in
  its value, so an assertion of absence can pass for the wrong reason.

### PHASE-06: queries and the event feed (3218dfbd)

- Gate 33840 and 488 checks, lint 0 warnings on a cold cache too; integration 233
  tests, 2014 checks, 19.0 s; `just check-config` passes: the unmigrated live config
  loads and runs clean. 16 mutations each fail a test.
- **Wire names are snake case**: `classifications`, `classification_sources`,
  `worst_ms`. Design sec-6's JSON example writes `classification-sources` and
  `app-id`; PHASE-07's docs must use the wire's.
- A window, in `windows`, `orphans` and every event, after `attributes`:
  `"classifications":{"toy-state":"blocked"},"classification_sources":{"toy-state":"k"}`,
  each `{}` for none.
- `classifiers`: `{"name":"toy-bad","summary":"Answers a number.","doc":"Answers a
  number.\nSecond line.","enabled":false,"failure":"the value 7 is not NIL or an
  attribute string","worst_ms":0.0,"overruns":0}`; `failure` is null while enabled. A
  line is name, enabled (`true` or `false`), summary, tab-separated.
- `sb-ext:string-to-octets` signals on a surrogate, so one in a refused value made the
  `classifiers` reply fail. `bounded-line` (`src/model/contain.lisp`) now replaces it
  with U+FFFD, in every report line.
- `the-window-fields-are-the-windows-querys` asserts what it did; its per-window
  comparison is now the helper `is-the-querys-window`, shared with the
  `window_opened` test.
- Helpers moved from `t/classifiers.lisp` to `t/fixtures/classifiers.lisp`.
  `more-classifications-than-a-record-may-hold-are-served`, a PHASE-04 test in
  `t/classifiers.lisp`, moved to `t/commands.lisp` and reads the query, as VT-1 asks.
- `just perturb` was not run for PHASE-05 or PHASE-06; PHASE-07 runs it whole.

### PHASE-07: documentation, evidence and the rehearsed config (68285329)

All on 68285329, 2026-12-26, in `.worktrees/sl-056`; `LOCK` is `flock -w 540
/run/user/1000/orrery-river.lock`, `RC` the rehearsed copy's path below.

| evidence | command | result |
|---|---|---|
| gate | `nix develop -c just gate` | 33839 and 488 checks, lint 0 warnings |
| gate, cold cache | `nix develop -c env XDG_CACHE_HOME=<empty dir> just gate` | 33840 and 488 checks, lint 0 warnings |
| integration | `LOCK nix develop -c just integration` | 233 tests, 2014 checks, 19.0 s of 25 s |
| perturb, whole | `LOCK nix develop -c env TMPDIR=/tmp/o56t just perturb` | `all: pass` |
| the live config, unmigrated | `LOCK nix develop -c just check-config` | loads and runs clean |
| the rehearsed config | `LOCK nix develop -c just check-config RC` | loads and runs clean |

- **Rehearsed copy:** `/home/david/dev/orrery/.worktrees/sl-056/.doctrine/state/slice/056/config-rehearsal/`,
  gitignored: it goes if the workspace is deleted. `config-rehearsal.diff` beside it
  applies with `patch -p1 -d ~/.config/orrery`; tried on a copy of the live config,
  it gives the rehearsed one.
- It changes three files, not the two of design sec-7. The helper `attribute`, which
  `classify.lisp` loses, has a caller in `integrations.lisp` (the query
  `zmx-open-windows`), which now calls `window-attribute`. check-config does not run
  that query, so it would have passed with the call broken.
- Beyond check-config, a scratch variant of it, with the rehearsed copy on headless
  river: `state` and `project` enabled, `worst_ms` under 0.01 with two windows; written
  attributes classify, with sources; a list under `zmux/state` leaves the window
  unclassified and the classifier enabled; both `jq` filters pick the right window;
  `zmx-open-windows` and `restore-blocked` run; no skipped error. Loading it over the
  live config in one session removes the wrap of `frame-colours`.
- In such a session the old query `classified-windows` stays until orrery restarts:
  loading a file does not undefine a query.
- `~/.config/orrery` is unchanged: `bin/firefox-tabs` is its one modified file, as before.
- VA-2: the Lisp examples were taken out of `docs/configuration.md` and evaluated, and
  each refusal and failure it names was seen, in a process that printed this workspace
  as its source. Rest on named tests, not a separate run: the embed's order
  (`an-embeds-bar-takes-a-risen-pair-then-its-frame-then-the-style`), the minimised
  bar (`a-minimised-bar-falls-back-to-the-classified-inactive-pair`), the overrun
  report, the query's two orderings and `window_changed`. Rests on reading the code: a
  minimised tab's fall-back to `:tab-inactive`, and the ended-early exception.
- Not seen by anyone: the colours on a screen. PHASE-08's VH criteria are the first look.

### PHASE-08: the config moves (complete)

- On the user's words "land on main, promote, resume final phase" (2026-12-26) the
  agent ran `just promote`: `main`, `stable` and the stable checkout are at 64bc3d8e,
  the merge of this line and the default line. Integration 233 tests, 2014 checks.
- The rehearsed diff applied cleanly to `~/.config/orrery` (three files); the result
  equals the rehearsed copy (EX-1). `just check-config` passes in this workspace, whose
  tree was the deployed commit's (EX-2). The files as they were:
  `.doctrine/state/slice/056/config-before-phase-08/` (gitignored).
- EX-3 read in `classify.lisp`: its one `orrery.model` name is the line that removes
  the old wrap.
- EN-2: the user restarted orrery at 12:42 on 2026-12-26; it runs 64bc3d8e.
- VA-1, live, about 4.5 minutes after the restart, 17 windows: `project` enabled,
  worst 0.273 ms; `state` enabled, worst 0.168 ms; both under the 1 ms budget, no
  overruns, no failure. `orrery --json windows` filtered by `jq` on
  `.classifications.state == "blocked"` lists 3 windows, sources `zmux/state`.
  The old query `classified-windows` is gone.
- VH-1 to VH-3: asked to look for the three behaviours after the restart, the user
  answered "looks good" (2026-12-26). One answer for all three, not itemised.

## Autonomy log

- PHASE-01, PHASE-02: workers were two Sonnet `capsule-worker`s; no pi, no Opus.
  Tier: decided.
- PHASE-01: an entry's empty side plist or ring list is accepted and changes
  nothing; the design's grammar allows it and names no refusal. Tier: decided.
- PHASE-02: entries are gathered per window, then each subject's are read out of
  the style's list, as in the design's pseudocode; the sheet had suggested a walk
  by entry. Tier: decided.
- PHASE-02: `+pair-keys+` made the one list of pair keys, used by the check and by
  the container filter. Tier: decided.
- PHASE-01: reasoned, not tested: a circular list inside `:classified` is
  refused, but printing the error might not terminate. For audit to weigh.
  Tier: deferred (seat).
- PHASE-01, PHASE-02: the unit check count varies by one between runs of one tree
  (33593 or 33594), always all passing; not traced. Tier: deferred (seat).
- PHASE-03: worker was one Sonnet `capsule-worker`; no pi, no Opus. Tier: decided.
- PHASE-03: `tab-colours` gained an optional argument, because existing tests call
  it with four. Tier: decided.
- PHASE-03: `embed-frame` and its colours moved out of `t/embeds.lisp`, which loads
  after `t/chrome.lisp`; no embed test changed. Tier: decided.
- PHASE-03: item for the seat to mint: the test helper `rect-form` is defined twice,
  in `t/tree-literal.lisp` and `t/fixtures/oracle.lisp`; with equal
  bodies, so harmless today (STD-003). It predates the slice. Tier: deferred.
- PHASE-04: workers were one Sonnet `capsule-worker` (twice: the phase, then the
  review's fixes) and one read-only Opus `capsule-worker` (the guard's review);
  no pi. Tier: decided.
- PHASE-04: a `*classifier-budget*` that is not a real number means no limit, NIL
  above all; the design does not say. Otherwise one setting breaks every manage
  sequence. Tier: decided.
- PHASE-04: entering the debugger inside a classifier disables it, although the
  condition is not serious. This goes beyond design sec-3, "The guard" (a serious
  condition), and keeps its purpose. A `(break)` in a classifier opens no debugger.
  Audit should bring the design's text into line. Tier: decided.
- PHASE-04: item for the seat to mint: `call-contained` handles only a
  SERIOUS-CONDITION, so in every other contained step a `(break)`, or `error` of a
  condition with no serious parent, still reaches the session's hook and skips the
  whole event. If it is fixed there, `fail-at-debugger` in
  `src/wm/classifiers.lisp` goes. Tier: deferred.
- PHASE-04: for PHASE-07's docs: the design's own example, `state`, returns
  `window-attribute`'s answer as it is, so one client that writes a list under
  `zmux/state` disables the classifier for every window until config is reloaded.
  That follows DEC-493 and DEC-495; the documented example should choose one
  string. Tier: deferred.
- PHASE-04: for PHASE-06: a refused value with a surrogate character is quoted in
  `classifier-failure`; check that the query can encode it. Not tested. Tier:
  deferred.
- PHASE-04: from the Opus review, read and not run: a classifier registered on
  another thread is lost if a unit that also registers one fails at that moment.
  Left as too unlikely to matter. Tier: deferred (seat).
- PHASE-05: worker was one Sonnet `capsule-worker`; no pi, no Opus. Tier: decided.
- PHASE-05: the slot's first value names no classifiers, so only the derive step
  writes health. Tier: decided.
- PHASE-06: worker was one Sonnet `capsule-worker`; no pi, no Opus. Tier: decided.
- PHASE-06: a surrogate in a refused value is replaced in `bounded-line`, a file
  outside design sec-8's table, because every report line had the fault. Tier: decided.
- PHASE-06: design sec-6's JSON and `jq` examples spell field names with hyphens; the
  wire uses underscores. Audit should bring the design's text into line. Tier:
  deferred.
- PHASE-06: a surrogate in a classifier's own docstring would still make the
  `classifiers` reply fail to encode, as one in a command's docstring does for
  `commands`. Reasoned, not run; left as too unlikely to matter. Tier: deferred (seat).
- PHASE-07: worker was one Sonnet `capsule-worker` (the docs); the orchestrator made
  the rehearsed config itself, small and personal; no pi, no Opus. Tier: decided.
- PHASE-07: plan adaptation: VT-2's keyword `classification-sources` is now
  `classification_sources`, the wire's name. Tier: decided.
- PHASE-07: the rehearsed config changes one call in `integrations.lisp`, which design
  sec-7 calls untouched; that file calls the helper sec-7 removes. PHASE-08/EX-1 names
  only `classify.lisp` and `init.lisp`: its config change is three files. Tier: decided.
- PHASE-07: defining a classifier starts no manage sequence, so one defined at the REPL
  first runs at the next; the design does not say. Read, not run; documented. Audit may
  prefer that the form ask for one. Tier: deferred.
- PHASE-07: `orrery classifiers` cuts off the summary of `state`, because design
  sec-7's docstring wraps on its first line. Cosmetic. Tier: deferred.
- Seat, after PHASE-07: the `call-contained` item is ISS-084, minted in the default
  checkout and so not on this line until it is merged. `rect-form` got no item:
  CHR-031 (open) proposes the check that would report it.

### Handed back, 2026-12-26

PHASE-01 to PHASE-07 are complete; the last commit of code or documents is
68285329. PHASE-08 and `/audit` wait on the user. The rehearsed config and its diff are gitignored, in
`.doctrine/state/slice/056/` of the `sl-056` workspace: keep that workspace until
PHASE-08 has applied them.

## Audit (RV-311, 2026-12-26)

- Eleven findings, no blocker, no code change asked for. `doctrine show RV-311` has the
  evidence, the synthesis and the brief for `/reconcile`.
- Measured: laying classifications adds 0.007 ms to a pure plan of 20 windows with 3
  blocked, 0.029 ms with 20. The risk plan.md names (one `make-style` per subject per
  plan) needs no cache.
- For `/close`: IMP-033's style half is delivered here; its other actions (IMP-114, no
  capture) stay open. ISS-082 loses one reader, `window-attribute`; the rest stand.
- Open, cosmetic: `orrery classifiers` cuts the live `state` summary, since its
  docstring's first line wraps. The config's one-time `unencapsulate` line can go: no
  session has the old wrap.

## Close (2026-12-26)

- REV-065 brought SPEC-001 to SPEC-005, PRD-002, PRD-003, ADR-004 and REQ-061 into line.
- IMP-033 stays open for its other actions; ISS-082 for its other readers. Both carry a
  dated note.
- Config, `classify.lisp`: the one-time `unencapsulate` line is gone, and `state`'s
  docstring fits its first line. `just check-config` is clean; the running session has
  the old text until it next loads the file.
- The gate failed once from an agent's bare shell: that shell's `rm` is a wrapper that
  the `project-files` tests' own PATH turns into a loop. In `nix develop` it passed twice.
