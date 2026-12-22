# Notes on driving quotient pi delegates

Kept per `quotient help leash`. Tune later briefs from these.

## Patterns that worked

- **Terminology sweep (CHR-003, 2026-12-04).** `research` profile,
  `requests: 40`, `wall_clock_s: 900`. Finished in 23 requests, 112 s,
  about $0.05. The brief named the term list, the exact source dirs (numeric
  slice dirs, not the symlinked slug dirs, which double every hit), the
  output sections and a word cap, and required a file:line per claim. Seven
  spot-checked citations were all accurate.
- **Arrangement-spec research (IMP-034 item 2, 2026-12-04).** Three parallel
  `research` runs (decision digest, two slice designs, code map), 4 to 22
  requests each, about $0.06 in all. Ten spot-checked citations were all
  accurate.

- **Review census lane (RV-022, 2026-12-04).** `judgement` profile,
  `requests: 50`, `wall_clock_s: 900`, cwd a plain snapshot under
  `.worktrees/`. 22 requests, 130 s, about $0.05. Four asked-for lists
  (duplicated shapes, dead code, export census, vocabulary drift), each with
  file:line. Citations were accurate. About half the duplicate and vocabulary
  leads were not real on reading (e.g. `direction` vs `side` are distinct
  concepts); the export census was exact. Treat its judgement as leads, and
  its counts as facts.

- **Timing tool + timing attribution (IMP-087, 2026-12-07).** `implement`,
  `requests: 30`: wrote `scripts/time-tests.lisp` (FiveAM internals) and
  ran it on the unit suite; went 1 over the ceiling but had answered
  (31 requests, $0.03). Give 40 for write-and-verify briefs. Then
  `research`, `requests: 40`: per-test cost attribution with file:line,
  13 requests, 52 s, $0.03; the central claim checked out on reading.
  Its "biggest aggregate cost is startup" was wrong (measured 0.06 s per
  river): it guesses where it has not measured. Ask for read/inferred
  marks, as here, and check the inferred ones.

- **Adversarial design review, two lenses (SL-020 RV-087, 2026-12-08).**
  Two parallel `judgement` runs, `requests: 50`: code fidelity (verify
  every code claim; check 'unchanged' consumers) and soundness (edge
  cases, governance, vacuous tests). 19 and 38 requests, 160 s and 265 s,
  about $0.15 in all. 20 findings; 13 survived verification. Rejected ones
  were arithmetic slips (missed that bounds rounded inward already
  satisfy the property) and a claim inferred from one call path (switcher
  preview). Neither lens found the main design flaw (margin rule scrolls
  a strip that fits); the soundness run saw half of it. Do the domain
  arithmetic yourself.

- **Proposal vs canon and code, two lanes (RFC-003, 2026-12-08).** Parallel
  `research` (governance conflicts, vocabulary, overlapping backlog,
  omissions) and `judgement` (verify each code claim; list unallocated
  state), `requests: 45/50`. 39 and 40 requests, about 140 s each, $0.12 in
  all. Asking "which state does the proposal NOT allocate an owner for" and
  "which named helpers are the wrong ones" gave the best leads. Eight
  spot-checked citations were accurate. Neither lane drew the modelling
  conclusions (focus-history key, where the overlay list lives); those came
  from reading `cell.lisp`, `context.lisp` and `plan.lisp` directly.

- **Slice audit, design-vs-code lanes (SL-029 RV-147, 2026-12-13).** Three
  parallel `judgement` runs, `requests: 50`: two split the design by section
  ("report ONLY divergences, then list what you checked"), one assessed
  deferred findings and proposed replacement wording. 23-46 requests, 80-190 s,
  $0.20 in all. 8 of 9 divergences survived reading. The rejected one said
  "no test" where a test existed under a different name (search by behaviour,
  not by the design's words). The "checked, no divergence" list made the
  negative space auditable. A `read` harvest check of 14 phase sheets against
  notes.md: 6 requests, $0.015.

- **Spec coverage census, two lanes (pads, 2026-12-15).** Parallel `research`
  runs, `requests: 45`: a governance digest (batch `doctrine show` in one
  bash loop) and a code map (definitions, pad share per file, test counts,
  seams). 10 requests each, about 40 s, $0.02 each. Seven spot-checked
  citations were accurate. Asking for "pad share of each file" and "what no
  record governs" surfaced the wider dark region. Anchor liveness and the
  boundary call stayed with me.

- **Pre-drafting surveys (SL-037, 2026-12-16).** Two parallel `judgement` runs,
  `requests: 30`: existing tests at risk from a planned change, and readers and
  cost of a planned data shift. 15 and 10 requests, under 60 s each, $0.06 in all.
  Describing the change that is not written yet, then asking which readers use
  positions and which only sizes, settled a design choice outright.

- **Design review, two lenses plus a prototype (SL-037 RV-213, 2026-12-16).** Two
  `judgement` runs, `requests: 55`: $0.10 and $0.16. Fidelity hit the ceiling on
  nine numbered points with no answer, and answered in one request when continued:
  give seven points at most. Its "checked, holds" list was the most useful part.
  Soundness called river's press timing a major defect; river's input queue (`Seat.queueEvent`,
  in a file it had) refuted it. Neither
  lens found the worst case (a swap drop jumps back and slides). That came from
  running the arithmetic, then a 100-line patch of the design in a scratch copy of
  the repo, which also settled "no existing test breaks" in minutes.

- **Pre-design research round, two lanes (SL-042, 2026-12-18).** Parallel
  `research` runs, `requests: 45/50`: governance applicability (batched
  `doctrine show` loops; binding / not-applicable / revision / conflicts) and a
  code map (hotspots, numbered facts marked read/inferred, naming, gaps). 10 and
  16 requests, under 55 s each, $0.06 in all. Copying the config prototype into
  the gitignored `research/raw/proto/` let pi read what lives outside the repo.
  Eleven spot-checked citations were accurate. Pi cannot reach
  `~/.local/src`, so upstream (noctalia) facts stayed with me.

## Traps

- **`research` and `judgement` mount the repo read-only (2026-12-15).** A
  brief that says "write to .doctrine/state/..." fails with EROFS. pi then
  writes to `/tmp` (invisible to me) or to its session dir,
  `~/.local/state/quotient/sessions/<session>/`, which I can read. For read
  profiles, ask for the reply in chat and extract it with
  `jq -r .result <run-dir>/result.json`. Policy caps `wall_clock_s` at 900.

- **pi's sandbox has the project's dev tools on PATH** (sbcl from the
  orrery-dev-tools store path) but no `jj`. Integration needs a Wayland
  compositor; run that yourself.

- `wall_clock_s` above 900 is refused (`ceiling-above-maximum`) under the
  current policy.

- `.doctrine/slice/NNN-slug` are symlinks to `.doctrine/slice/NNN`. Name the
  numeric dirs in briefs, or a recursive grep reports everything twice.
- **One wait for several long results overflows the tool output.** Waiting
  on two runs with `until: "all"` returned about 68k characters, which was
  saved to a file instead of shown. Use `until: "any"` and take results one
  at a time, or cap each brief's words lower.

- 2026-12-09, ISS-029 via `implement` (41 requests, $0.06): gate green, but
  `tree-move` called `normalise` on a nil from `wrap-root` when the moved item
  was a container holding every window. Its tests covered only the cases the
  brief listed. Brief the unhappy paths by name, and probe them when reviewing.
  A `judgement` citation check of one RFC section: 13 requests, $0.02, no
  false positives.
- 2026-12-09, two read-only checks in one `judgement` run (an audit section
  against a claim; id survival across a container carry): stopped at the
  request ceiling, 15 of 14, with the whole answer already written ($0.016,
  48 s). `final` was false, so the answer was verified by hand: every citation
  held. Two tasks in one brief want about 20 requests, or one run each.
- 2026-12-09, a timing script via `implement` (33 requests of 32, $0.035,
  6 min): stopped at the ceiling with the file written and no answer. The
  script's method was sound, but its table ran two columns together
  (`~A~8D~14A`), so N=100 beside 21.06 read as 10021.06. Read a delegate's
  output format before its numbers, and re-run a measurement yourself. A
  write-and-run-and-debug task wants about 45 requests.
- 2026-12-11, layout bug trace via `judgement` (38 requests, $0.086, 4 min):
  five symptoms from screenshots, restated as pixel offsets, box sizes and the
  tree with weights (pi cannot see images). One run answered all five, with
  numbers from the pure functions; spot-checked citations held.
- 2026-12-11, geometry change via `implement`: the policy caps a run at 60
  requests. A change that moves many pinned test values took three runs and
  hit the cap each time; the third ended at 264k of 280k context. Run the
  source change and the test fallout as separate sessions, and verify the tree
  after a ceiling, since the work usually landed.
- 2026-12-12, IMP-141 via three `implement` runs (model, wm, command tests; 60
  requests and about $0.15 each): every run hit the ceiling with no report, but
  the work had landed. It spent requests on one-off debug loads. Defects found by
  reading: `every` over lists of unequal length took a prefix run for the whole,
  and a test `defparameter` shadowed another suite's. Ask for unequal-length and
  prefix cases by name, and to grep before defining a shared test name.
- 2026-12-12, IMP-141 review via two `judgement` lenses (27 and 33 requests,
  $0.22 in all): asking for the answer by request 45 worked. Probed claims were
  accurate; several "untested" and "latent" ones had no reachable path. Both missed
  the worst bug (floating a hidden tab), which came from reading; one called
  master-stack runs sound that a probe broke.
- 2026-12-13, noctalia/river source research via `research` (4 runs, about
  $0.20 in all): two of four briefs with 6-10 questions hit a 40-request
  ceiling without an answer. A continuation of the same session ("stop, answer
  now, at most N more calls") answered in one or two requests, with good
  citations. Spot checks held (keyboard focus, fuzzyScore, runAsync capture,
  Escape not capturable). Brief "answer by request 30" for broad questions.
  A delegate sees only its cwd: clone a third-party source into a sibling
  directory and make it the cwd. Its claim about the installed version was
  wrong because the checkout was stale, so check `--version` first.
- 2026-12-14, "anchor" sense census via `read` (19 requests, $0.02, 30 s):
  one batched-grep brief with a fixed sense legend and a 60-line cap answered
  in one run. Sense calls near a boundary were wrong: it filed the placement
  docstrings in `tree.lisp:455-469` under the group sense. Spot-check every
  classification that the decision depends on.
- 2026-12-15, two-commit review via two `judgement` lenses, behaviour and
  design/tests (22 and 16 requests, $0.14 in all): numbered probes and "name the
  mutation the suite would miss" gave two surviving mutants, both confirmed by
  running them. Its one behaviour defect was unreachable, which only river's source
  showed: pi cannot see sibling repos, so check such a claim yourself.
- 2026-12-15, SL-033 design review via five `judgement` runs in new sessions (9 to
  30 requests, $0.39 in all): two to attack, two on the repaired text, one on the last
  fixes. Copying river's sources into `.doctrine/state/` let pi check them, and two
  real limits came of it. One run called river's kind-only event rule harmless and was
  wrong; one claim was true only for exclusive surfaces. "A clean result is a valid
  result" worked: the last run found nothing and said so. `pi_agent_wait` without
  `runs` answers other sessions' old runs: always name the ids.
- 2026-12-15, the `implement` sandbox has no time zone data: `date` and SBCL answer
  UTC for every named zone, so a test that compares the two passes without testing
  anything. A POSIX rule such as `TZ='CET-1CEST,M3.5.0,M10.5.0/3'` needs no zone files.
- 2026-12-15, SL-034 `judgement` review. The first run reached 37k context
  against a 35k ceiling after mistaking “request 16” for an artifact to locate.
  The same session finished with a bounded batch of source reads and a 56k
  ceiling ($0.014 initial, $0.023 continuation). Give exact file ranges up
  front and distinguish model requests from numbered project requirements.
- 2026-12-15, a follow-up SL-034 `judgement` pass used six model requests as
  its ceiling and completed for $0.003. Exact source ranges produced a
  useful constructor and fixture map. The report inferred backward codec
  compatibility from a source excerpt. Put settled format policy in the
  brief before asking a worker to infer implications from excerpts.
- 2026-12-16, CHR-028 census of 183 integration tests via `research`
  (179 s): five fixed classes, "by what the assertions depend on, not the
  setup", one row per test. Every name joined to the measured timings with none
  missing or extra. Asking for the tests it was unsure of marked the soft
  edges. The classes themselves were not spot-checked.
- 2026-12-21, retrospective review of about 25 cards (CHR-047, RV-267) via three
  `judgement` lanes over the same 23 files: duplication, structure, correctness ($0.47 in
  all). Two of three crossed the 280k context ceiling with no report; one more request,
  "make NO tool call, your next message is the report", returned it whole, marked
  `final: false`. Give each lane fewer files, or "answer by 200k". Structure and correctness
  each led to a real defect, confirmed by probe. Duplication was accurate but small.
  Rejected: a claim that a helper had one caller (it had two), and generated key tables.

- **Backlog status sweep (scope:v1, 103 items, 2026-12-23).** Ten parallel
  `judgement` runs, `requests: 50`, about 10 items each, one shared brief
  with a fixed per-item block (STATUS / EVIDENCE / REMAINING / TEXT). 8-16
  requests each, all final. Wait on the result.json files with a background
  shell loop, not repeated `pi_agent_wait` calls; merge with python and
  triage by STATUS with awk, so only the claims that matter enter context.
  Four of five "done" claims checked out on reading. The superseded claim
  (ISS-046) gave a reason that was half wrong (":swap no longer exists"; it
  does) but reached the right conclusion (a release below the threshold is
  only a click).
