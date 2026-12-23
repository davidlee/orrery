# Notes SL-050: Picker rows kind: any command's rows, flag keys, an action list per row, and refresh

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-24 · close (RV-297 reconciled) · main c7bf236e

### Produced
- PHASE-01..05 done: row contract and rows kind; DEC-454 scale remedies (lean rows, `Rank.top`, two-callback reply); request fields and flag chords; `lib/flow.luau`; panel wiring; README. Code commits rrprmlvs, slrmptlr, yolxoylx, nstzmxxu, skulpxtw, mqxrntwp.
- Audit RV-297: 11 findings, all verified. Fix-now in the audit: mwqnrmqr (F-5 queued callbacks while busy, F-6 list growth, F-7 one toast for a failed Delete), uuvnmrvm (F-11 README: mark is a Tabler name). F-1 source deltas re-recorded. RV-288 concluded (F-9, F-11 verified).
- Config (home repo): 1d0cdca4 (migration, visit-project string fix), 6b30d9cb (zmx-rows marks as Tabler names).
- minted: DEC-454; IMP-229, IMP-230, IMP-231 (implementation run); IMP-233 (reload the project registry by command, from the audit).
- Gate green after the audit fixes (30,678 checks, Luau all pass, lint 0). User hand check of the fixes and the outstanding VH items passed on the promoted build.
- Reconcile (cae89feb): RV-297 `## Reconciliation Outcome`; design.md sec-1/2/3/5/7 to the code as built; rank selectors; commitment ledger C-96..C-117; DEC-435 amendment (mark rule). Design run left locked at rev 76 (adopt refuses at reconcile).
- Spec coverage census: IMP-234 (tech spec for the noctalia plugins).

### Learned
- mem.fact.noctalia.luau-host-cost: host cost follows Lua calls and loop iterations, not allocation.
- mem.fact.config.load-pathname-script-paths: build exec paths with truename and a native namestring.
- mem.fact.noctalia.glyph-names-are-tabler: ui.glyph names are Tabler icon names; anything else draws a skull (RV-297 F-11).
- mem.fact.doctrine.delta-registry-after-rebase (existing): confirmed again at this audit (RV-297 F-1).
- mem.pattern.noctalia.private-headless-session: used throughout.

### Open
- IMP-234: tech spec for the noctalia plugins (`/spec-tech`).
- F-8 tolerated: legacy `pendingId` consumed by whichever reply draws first; latent for a kind that orders by name.
- Unconfirmed: noctalia keeps a panel's `capture_keys` from enable, so a promote that changes the manifest may need a plugin disable/enable.

## Design triage (2026-12-23, exploring)

Evidence: `research/research.md` (gitignored; ✓ rows only are load-bearing).

### Open questions (become inquiry nodes)

1. Keys: which chord opens a row's action list, which returns to the list
   (Escape cannot: noctalia keeps Cancel, `plugin_panel.cpp:104-108`), and
   what Enter on the list does (first action, or the request's `action`).
2. Row contract: the fields a source row carries (`id` as the value; title,
   subtitle, mark, what the query matches) and their mapping to the render
   fields (`pick.luau:509-545`).
3. Actions: the request field's shape, what the actions argv receives, the
   shape of its rows, and the argv a chosen action runs.
4. Flag keys: the fixed chord set in `plugin.toml`, how a request maps a
   chord to a source argument, toggle semantics, and the hint line.
5. Refresh: the loop, its guard (`opens`), the selection and query across a
   refresh, and the action list while one arrives.
6. Governance: amend DEC-382 or record a new decision beside it.

### Risks

- Ranking cost over ~3,700 rows per keystroke (`pick.luau:399-421`): unmeasured.
- `capture_keys` is duplicated in both panels (`plugin.toml:17,28`); a new chord
  must go in both.

### Assumptions

- Sources print a JSON array (a config `defquery` via `orrery --json NAME`, or
  any command). The picker passes `id` raw, never `@id`.
- No views for the rows kind in this slice, so Tab is free in it.

### Shaping decisions (preflight, with the user)

- One generic kind built into the picker; config supplies content.
- The action list is a second source, fetched per selected row on Tab.
- Preview is a later slice (IMP-226); this slice must not foreclose it.

### Constraining governance

DEC-388 (pure logic in `lib/`, luau tests in the gate; panel VH), DEC-382
(request overrides kind defaults), DEC-386 (one plugin per feature), DEC-383
(location, README), DEC-119 (generic CLI), PRD-003 (mechanism shipped, policy in
config), POL-002, STD-002, STD-004.

## Peer review of inquiry (2026-12-23, rev 15)

From another session (orrery.78), at the user's request; evidence, verified
where marked ✓.

- ✓ DEC-438 corrected: a panel's `update()` needs `panel.setWantsSecondTicks(true)`;
  `setUpdateInterval` only throttles (`plugin_panel.cpp:347-356`,
  `script_runtime.cpp:495-507`). Refresh is whole seconds.
- ✓ Queries run on the WM thread (`src/session/control.lisp:55-71`) → inq-7.
- ✓ `runAsync` may return false without a callback (`luau_host.cpp:327-334`) → inq-8.
- Async races (Tab then move; repeated Enter; refresh vs flag toggle;
  Escape during Enter's lookup) → inq-8.

Drafting obligations (from the review):

- DEC-435: ids must be unique strings fit for argv; policy for malformed rows
  and duplicate ids.
- DEC-436: an inactive first action; empty actions vs a failed fetch.
- DEC-437: ignore autorepeat for flag toggles; flags and Delete in action mode.
- DEC-438: an initially empty list must be able to grow (list height).
- ✓ `ui.input` is uncontrolled (`declarative-ui.mdx:143`): restore the query
  on return by reseeding a fresh input `key`.
- Source options through `orrery` should be bare positional values (peer:
  `jq --args` in `bin/orrery:25` rejects `--hidden`; not rechecked).
- Performance: `runAsync` output cap 1 MiB, callback budget 25 ms, repeated
  overruns disable the plugin (`luau_host.cpp:71`, `script_runtime.cpp:54,
  1160-1185`; not rechecked). Peer sample: 3,823 files, 505-768 KB of JSON.
  Wants an early feasibility check at real scale, and defined behaviour for an
  oversized or truncated source.
- Recheck (rev 22, peer): inquiry sufficient. Drafting: DEC-440 tickets are
  unique per fetch (A→B→A flag toggles, Tab/back/Tab on one id), and a rows
  result is never applied over an active action list; DEC-439's captured root
  also serves the relative-path copy action.

## Further review passes (2026-12-23, after RV-288)

RV-288 (adversarial, Codex) raised 15 findings over three rounds; all are
verified after repair and every section is attested at rev 50. No further
design pass is needed before planning. The open risks are empirical, not
design-level: the 25 ms callback budget and the 1 MiB output cap at file scale
(phase 1 feasibility gate, sec-4), and the event-order residue on dismissal
(DEC-440, accepted). A later pass would probe the implemented effect runner in
`pick.luau` against `lib/flow`'s effects (the hand-checked seam), at code review.

## Implementation run (2026-12-23, super-orchestrator seat)

- **Where:** jj workspace `.worktrees/sl-050` (workspace name `sl-050`), based
  on `3aec87b`. All phase work and commits happen there. Commit by explicit
  path (`jj commit -m … <paths>`); never touch the default workspace.
- **Workers:** Claude subagents only (user ruling, this session): no quotient
  pi. Sonnet `capsule-worker` for implementation by default, Opus for
  judgement; every spawn states its reason.
- **Host gate:** `nix develop -c just gate` (test, luau-test, lint), run from
  the workspace root. Integration/perturb: `nix develop -c just integration`,
  `nix develop -c just perturb`, one at a time (both drive river).
- **PHASE-01/VA-1 ruling (user, 2026-12-23):** run the scale check in a private
  headless noctalia session (memory `mem.pattern.noctalia.private-headless-session`).
  The second part, in the user's own session, is deferred to the morning and
  does not block PHASE-02..04. If the headless check is over budget, stop and
  escalate (EX-5).
- **Halt:** after PHASE-04. PHASE-05 needs the user's promote (EN-2).
- **Landing ruling (user):** after PHASE-04 with the gate green, the seat
  rebases onto the current `main`, reruns the gate, and moves `main` only if
  it is an ancestor of the head. The user runs `just promote`.
- **Other writers:** the default workspace has another session's uncommitted
  IMP-228 backlog file and one memory edit; not ours.
- **Ids:** before minting any doctrine id here, check the kind's max id
  across `heads(all())` (memory: ids collide across jj workspaces).
- **SL-051 coordination (postal, its seat `orrery.84`):** river runs (integration,
  perturb) one at a time across workspaces: `pgrep -af 'perturb-defaults|orrery/integration'`
  first, and post on postal at start and finish. Post before moving `main`;
  fast-forward only. `just gate` may run in both workspaces at once.

## PHASE-01 scale check (EX-5, VA-1 part 1; 2026-12-23, headless)

Private headless noctalia session (memory `mem.pattern.noctalia.private-headless-session`),
code at change `rrprmlvs`; instrumentation only in a gitignored copy
(`.doctrine/state/slice/050/scale/`, log `noctalia.log`), so the repo's `pick.luau`
never carried it (VA-2). Timer `os.clock()` (thread CPU, as the host charges).
Source: this workspace's files with hidden, 3,909 rows, 578,232 bytes.

A callback over 25 ms is aborted before it can log, so totals over budget are
sums of the same work split into chained host callbacks (throwaway).

| measure | samples | ms (min / median / max) | verdict |
|---|---|---|---|
| reply on open (`Rows.reply`: decode 4.4 + items 39.0; rest 1.6) | 34 | about 38 / 45 / 47 | **over** |
| reply after reload (query `pickluau`, selection row 4: reply 43.6, compare 1.7, rank to find id 19.2, render 19.1) | 6 | about 83 summed (about 64 ranking once) | **over** |
| query, narrow `pickluau` (real `onChange`, direct) | 10 | 18.2 / 18.9 / 19.2 | within, tight |
| query, broad `e` (score 17.2 + sort 22.0 + build 1.8 + rows 1.4) | 6 | about 40 / 42 / 44 | **over** |

- The direct open callback on 3,909 rows aborted ("exceeded its CPU budget");
  the log holds 14 such errors and two "plugin panel disabled after repeated
  timeouts". Broad keystrokes aborted: `p` (997 matches) about half the time, `e` always.
- Item building is linear, about 10 ms per 1,000 rows: the open callback took
  7.5, 14.0 and 24.9 ms at 500, 1,000 and 2,000 rows.
- 1 MiB: a 1,039,781-byte source (400 rows) listed 400 rows (10.9 ms); a
  1,099,782-byte one showed `…/mib-over: output cut at 1048576 bytes` and no rows
  (log and `over.png`). Within limits as designed.

**Verdict: over budget (EX-5).** The phase stops; the design reopens with the
user (/consult) with sec-4's candidates. Measured costs to weigh them: item
building (~39 ms at 3,900 rows) is the largest single cost, then the sort on a
broad query (~22 ms), then the fuzzy-score loop (~17 ms). A source capping its
own rows bounds all three; leaner rows cut only part of item building; narrowing
the ranking does not touch open or reload. VA-1 part 2 (user session) deferred.

## Scale remedy spike (2026-12-23)

Bounded spike after the PHASE-01 EX-5 stop: measure remedies, adopt none.
Tracked tree unchanged; candidates, harnesses and logs in
`.doctrine/state/slice/050/spike/` (brief `brief.md`). Method as PHASE-01: a
private headless noctalia session (rebuilt, PHASE-01's /tmp HOME was gone),
`os.clock()` in the callback, n = 5 per measure unless stated, medians.

**Cause (measured).** noctalia's budget interrupt hook calls
`clock_gettime(CLOCK_THREAD_CPUTIME_ID)` on every Luau interrupt
(`luau_host.cpp:224`, `:2665`, `:3610`). In the host: loop iteration 0.29 µs,
Lua call 0.89 µs, C call (`string.find`, `fuzzyScore`) 0.6-0.9 µs, fast-call
builtin (`type`) 0.33 µs; in the `luau` CLI the same are 2-20 ns. So host cost
tracks Lua calls and loop iterations per row, not allocation. Same item
building: host 37.9 ms, CLI 1.4 ms.

**Candidates** (lean code in `spike/picker/lib/rows.luau`, `spike/rank.luau`;
lean rows passes `rows_test.luau` 55/55 and gives identical items and texts on
3,904 rows incl. bad, duplicate and NUL ids; `topk` gives the identical top 80):

| candidate | what | 3,900 rows, ms |
|---|---|---|
| item building, original | `sourceItem` per row, field loop, `str`/`usableId` calls | 37.9 (chunk-summed; aborts whole) |
| (a) lean items | one loop, checks inlined, same validation | 6.9 (1.8 µs/row) |
| (b) lean rows (`id` only) | decode 3.4 vs 4.0; lean items 5.1 | saves ~0.6 decode; files rows need `title` anyway |
| (c) lazy fields | not built: (a) shows fields are not the cost | - |
| score loop, original `sourceText` | 3-entry table per item | 13.6 |
| score loop, lean `sourceText` | one call, no loop for title-only rows | 5.0 |
| full sort, broad `e` (lean text) | score 6.8 + sort 16.4 + build 2.0 | 26.3 |
| top-k 80, broad `e` (lean text) | one pass, binary-search insert | 6.2 |
| narrowing (sec-4), `pickluau` typed | each key ranks the previous matches | 6.4, 2.2, 0.9, then ≤0.14 |

**End to end, lean items + lean text + top-k** (instrumented picker copy, status count from top-k):

| callback | PHASE-01 | now (min / median / max) | n |
|---|---|---|---|
| reply on open | 45 | 9.4 / 12.7 / 14.9 (reply ~10, render ~1.5) | 20 |
| query narrow `pickluau` | 18.9 | 4.8 / 6.1 / 6.7 | 15 |
| query broad `e` | ~42 | 7.1 / 8.8 / 9.1 | 5 |
| reload, as sec-4 (part 1 reply+compare+rank+find; part 2 render ranks again) | ~83 | 17.1 + 5.3 = 22.2 as two callbacks; ~27 as one (aborts) | 5 |
| reload, ranking once, one callback | - | 20.1 / 22.4 / 24.6; 3 of 5 aborted | 5 |

**Scaling** (ms = a + b·rows; rows 500-3,900, 8,000 checked; ids suffixed):

| callback | a ms | b µs/row | crosses 25 ms at |
|---|---|---|---|
| open | 2.3 | 2.46 | ~9,200 |
| narrow | 0.2 | 1.51 | ~16,500 |
| broad | 2.0 | 1.56 | ~14,700 |
| reload part 1 | -0.2 | 4.65 | ~5,400 |
| reload, one callback | 1.2 | 5.7 | ~4,200 |

The 1 MiB `runAsync` cap bounds a source near 7,100 rows of this size, so
open, narrow and broad cannot reach 25 ms through the cap; reload can.

**Splitting (Q4).** Each `runAsync` callback has its own budget; a
`runAsync({"true"}, f)` hop costs ~0.8 ms and lands 3-4 ms later
(`luau_host.cpp:299`, `:3541`). No timer or idle callback for panels;
coroutines are not resumed by the host. `noctalia.runStream`
(`luau_host.cpp:337`, `:3300-3338`) calls back per stdout line, each with its
own budget and no 1 MiB cap (64 KiB per line): a batched-lines source would
make cost per callback independent of total rows (a contract change).

**Reading (inference).** Lean items and lean text keep the row contract and
results identical; top-k changes `ranked` for every kind (shown is bounded at
MAX_ROWS, the count comes back separately). Reload is the only callback still
near budget: splitting it so the reply runs alone (~10.5 ms) and compare,
rank, find and render run after a hop (estimated ~10 ms, not measured) would
put every callback under ~13 ms at 3,900 rows, bounded by the byte cap.
Upstream, sampling the clock every N interrupts in noctalia's hook would cut
most of the overhead for every plugin (outward; not pursued).

## PHASE-01 scale check rerun on DEC-454 (EX-5, VA-1 part 1; 2026-12-24, headless)

Same method as PHASE-01 and the spike: private headless noctalia session
(HOME `/tmp/claude-1000/sl50r`, rebuilt), the working copy's `contrib/noctalia`
copied to gitignored `.doctrine/state/slice/050/rerun/noctalia/` with `os.clock()`
timing and the throwaway reload (query `pickluau`, selection on row 4) added
there only; its `lib/` is byte-identical to the tracked one. Source PHASE-01's
`rows-3900.json` snapshot (3,900 rows, 577,142 bytes). Log `rerun/noctalia.log`
(`SL050R` lines), summary `rerun/sum.py`. Budget: 25 ms per callback.

| callback | PHASE-01 (ms) | now: n, min / median / max (ms) | verdict |
|---|---|---|---|
| open, 1: `Rows.reply` | about 45 (one callback) | 31: 8.3 / 9.8 / 13.0 | within |
| open, 2: apply, render | (in the above) | 31: 1.2 / 1.6 / 2.8 | within |
| reload, 1: `Rows.reply` | about 83 summed (one callback) | 6: 8.5 / 10.0 / 11.9 | within |
| reload, 2: compare, keep by id, rank, find, render | (in the above) | 6: 11.6 / 12.3 / 14.5 | within |
| query narrow `pickluau` | 18.2 / 18.9 / 19.2 | 12: 5.0 / 5.4 / 7.7 | within |
| query broad `e` | about 40 / 42 / 44 | 6: 7.7 / 8.1 / 9.1 | within |

- No "exceeded its CPU budget" and no "disabled after" line in the log for the run.
- The reload kept row 4 by id every time. Its second callback ranks twice (the
  throwaway find, then `render`), so it overstates a once-ranking reload.
- Narrow query samples are pooled: the queries typed before each reload count too.
- 1 MiB: a 1,039,781-byte source (400 rows) listed all 400 (callbacks 6.7 and
  1.65 ms); a 1,099,782-byte one showed `…/rerun/mib-over: output cut at 1048576 bytes`
  and no rows (`rerun/over.png`). Within limits as designed.

**Verdict: within budget (EX-5)**, the largest callback 14.5 ms (about 10 ms
margin). Provisional on PHASE-04/EX-8 and EX-9's recheck of the final panel.
VA-1 part 2 (user's session) remains deferred (user ruling).

## PHASE-01 VA-1 part 2: user's session (2026-12-24)

The user opened the instrumented PHASE-01 picker (DEC-454 code; a copy of
`rerun/noctalia` at `live/noctalia`) in their own session. The orrery plugin
source pointed at the copy with their consent, and was restored to
`.worktrees/stable/contrib/noctalia` afterwards, with both plugins re-enabled.
The source was the 3,900-row snapshot (577,141 bytes). Log:
`~/.cache/noctalia/noctalia.log` after line 6455.

| callback | n | min / max (ms) | headless median (ms) |
|---|---|---|---|
| open, 1 (reply) | 16 | 8.9 / 12.0 | 9.8 |
| open, 2 (apply, render) | 16 | 1.3 / 2.1 | 1.6 |
| reload, 1 | 6 | 8.2 / 10.6 | 10.0 |
| reload, 2 (compare, rank, find, render) | 6 | 12.1 / 12.7 | 12.3 |
| query, broad (`e`, `p`, `c`) | many | 6.5 / 8.8 | 8.1 |
| query, narrow | many | 5.0 / 6.4 | 5.4 |

- The log has no "exceeded its CPU budget" or "disabled after" line.
- Every reload kept its selection by id.
- Verdict: within budget in the user's session. The largest callback is
  12.7 ms. This confirms the headless result. VA-1 part 2 is done.
- The user said it felt "pretty snappy" (2026-12-24).

## PHASE-04 real panel (EX-6, EX-7, VA-1, VA-2; 2026-12-24, headless)

Private headless noctalia session (HOME `/tmp/claude-1000/sl50r`), 01:04-01:13.
The real build was a byte-identical copy of the working copy's
`contrib/noctalia` (no instrumentation); two scratch builds for the negative
controls. All under gitignored `.doctrine/state/slice/050/p04/`: fixtures
`fx/` (a source with delay and hold knobs, sleeping actions, the harmless
`act` appending to `fx/marker`, a sleeping `del`), screenshots `shots/`,
`fx/calls.log` timestamps, `neg-a.diff`, `neg-b.diff`, `noctalia.log`.
Keys by `wtype`. Builds switched by repointing the private config and
`noctalia msg config-reload`.

| witness (VA-1 / EX-6 clause) | result |
|---|---|
| Tab and back from an empty action list restores query `e` and the selection | pass |
| typing and keys during a slow Enter change nothing; query restored; notice "no actions for …" | pass |
| slow Enter, Escape before the reply: no action runs | pass (`actions` called, `act` not) |
| a flag reply (held, released in the action list) never changes the action rows; shows on return | pass |
| Delete and flags do nothing in the action list | pass |
| a query filters the action rows; Enter runs the filtered, non-default action (`bravo zap` in the marker) | pass |
| a query matching only an inactive duplicate leaves Enter, Tab and Delete inert; the active duplicate acts | pass |
| a delayed successful Delete's reload waits for its completion (reload `src` 3 s after `del`) | pass |
| close and reopen during a slow Delete, two Deletes: the old completion is dropped; reload follows the second | pass |
| second ticks with `refresh: 1`: one fetch a second while open, none after close; a held reply released after close starts nothing | pass |
| a list opening empty grows (161 → 402 px) and a shorter refresh does not shrink it | pass |
| a refresh changes a row while open; selection kept by id; by position when removed; clamped | pass |
| a list Delete that cannot start | not reachable: the host's `runAsync` returned true for a nonexistent, directory and non-executable argv (each exited 127; Deleting ended, "exit 127" notified). The false branch is witnessed in the timing run's scratch build (below) |
| row clicks while busy | not witnessed (no pointer in the headless session); keys only. Left to PHASE-05/VH-2 |
| VA-2/EX-7: `mib-under` (1,039,782 bytes) lists 400 of 400; `mib-over` (1,099,782) shows "output cut at 1048576 bytes", no rows | pass |

Negative controls (EX-6), each seen to fail where the real build passes:

- (a) rows replies applied straight to the rows shown (`onReply` sets
  `items = value`): with `refresh: 1` and the tick's fetch held, Tab, then
  the reply released: the action rows were replaced by the list rows. The
  real build kept the 3 action rows. The held reply must differ from the
  rows shown: an identical one is not drawn (the compare-equal path), so the
  first attempt did not show the mutation and is not cited.
- (b) `onClose` not feeding close: slow Enter, Escape, reply after close:
  the marker gained `bravo open` after the reply. The real build: no marker.

No "exceeded", "disabled after" or Luau error lines in the log.

## PHASE-04 timing of the final panel (EX-8, EX-9, VA-4; 2026-12-24, headless)

Same method as PHASE-01's rerun: private headless session, `os.clock()` per
host callback in a gitignored copy (`.doctrine/state/slice/050/p04/timing/`,
diff `instrumentation.diff`, log `noctalia.log`, summary `sum.out`); the
tracked code carries none (VA-4). Source `rows-3900.json` (3,900 rows,
577,141 bytes); for a refresh with differing rows it alternates with a
variant with 5 titles changed. Budget 25 ms per callback.

| callback | n | min / median / max (ms) | PHASE-01 rerun (ms) |
|---|---|---|---|
| open, 1: `Rows.reply` | 12 | 7.9 / 10.3 / 12.7 | 8.3 / 9.8 / 13.0 |
| open, 2: Flow step, render | 12 | 1.2 / 1.6 / 2.2 | 1.2 / 1.6 / 2.8 |
| refresh, rows differ, 1 (query `pickluau`, selection row 4) | 33 | 8.5 / 10.1 / 13.9 | reload 1: 8.5 / 10.0 / 11.9 |
| refresh, rows differ, 2: step, compare, keep selection, rank once, render | 33 | 5.2 / 5.7 / 6.7 | reload 2 (ranked twice): 11.6 / 12.3 / 14.5 |
| refresh, rows equal, 1 | 12 | 8.3 / 10.0 / 13.0 | - |
| refresh, rows equal, 2 (compare, no render) | 12 | 1.7 / 1.9 / 2.3 | - |
| tick (`update()`) | 44 | 0.06 / 0.08 / 0.12 | - |
| query narrow `pickluau` | 20 (pooled) | 5.0 / 6.2 / 6.6 | 5.0 / 5.4 / 7.7 |
| query broad `e` | 6 | 7.1 / 8.7 / 9.0 | 7.7 / 8.1 / 9.1 |

Cap-bound extra: every file of the main checkout, 7,218 rows, 1,039,913
bytes (just under the 1 MiB cap): open 1 15.7 / 18.3 / 19.9, open 2
1.4 / 1.6 / 2.7, broad `e` 11.7 / 12.4 / 13.5 (n = 6). A larger repo cannot
reach the panel whole: its output is cut at 1 MiB and shown as a problem.

- No "exceeded its CPU budget" or "disabled after" line in either log.
- The selection stayed on its row across refreshes (this fixture did not move
  the row; keeping by id against a move is witnessed in the real-panel run).
- **Verdict: within budget (EX-8).** Largest callback 13.9 ms at 3,900 rows,
  19.9 ms at the cap.
- A Delete that cannot start, through a scratch build whose `runAsync`
  returns false for `/nonexistent/del` (`nostart/nostart.diff`): no
  "Deleting…" stays, the notification "could not start: /nonexistent/del
  alpha" (the argv with the row id appended) shows, and the list stays usable.
- Friction: noctalia truncates its log on start, so `echo >> noctalia.log`
  markers are lost (markers went to `marks.txt`); the `pgrep` check matches
  its own shell line.

## PHASE-05 docs, config migration, close-out (2026-12-24, sub-orchestrator)

- **README (EX-1, VA-1):** `## The rows kind` in `contrib/noctalia/README.md`
  (Sonnet worker); read against sec-1..4 and DEC-434..440, DEC-454: fields,
  row contract (trailing null dropped), keys and flag-chord caveats, sources as
  commands (DEC-439), close residue and its reopen form (DEC-440), limits.
  Host timeout checked read-only: `luau_host.cpp:68` 5 s default, `:208-215`
  clamp, `:327`; the picker passes no timeout (`pick.luau` runAsync calls).
  Two fixes in verification: "the actions are fetched again" (was "the list");
  the example rewritten off alexandria/placeholders onto the config's shape.
- **Config (EX-2, VA-2 read against sec-5):** `~/.config/orrery` is in the home
  git repo (`git -C ~`); `projects.lisp`, `bindings.lisp` already held the
  user's uncommitted edits (the prototypes themselves, emacs-mode, etc), so
  nothing there was committed. New `bin/project-files`, `bin/zmx-rows`; one
  opener `open-picker` (reuses `project-json-object`), `config-script` from
  `*load-pathname*`; `file-actions` (pure defquery; `*file-actions*` entries
  `(LABEL FN [EXTENSIONS])`, media/PDF lead with the default app);
  `act-on-file ROOT FILE ACTION` (relative copy from ROOT); `pick-zmx-session`
  (no argument; `--project` and a ctrl+o `all` flag only with a project;
  `refresh` 2 in both cases); `zmx-actions` (go, attach, kill);
  `go-to-zmx-session NAME ACTION`. Removed `*project-hidden-directories*`,
  `project-file-listing`, `project-file`, the Lisp zmx helpers, both prototypes'
  dmenu steps, `Super+a Shift+z`. Scripts run directly: project-files 293 rows
  (sl-050, 3,914 hidden), odd names (`it's a file "x".txt`, `b\c`) intact,
  empty dir `[]`; zmx-rows 24 rows state-ordered, `--project orrery` 11, with
  `all` 24. `scripts/check-config` clean against the workspace.
- **Gaps (reaches into internals):** none new. Existing: the `go` action's
  `orrery --json windows | jq` (ISS-074); `visit-emacs-window`'s
  `orrery.commands::app-windows`, `::focused-window` (not this slice).
- **Not this slice, seen:** `visit-project`'s dmenu line has a newline inside
  its format string (`projects.lisp:151-152`, "orrery cr / eate-project-context"),
  in the user's uncommitted edit; left for the user.
- **EX-3:** `just gate` green (30,354 checks; Luau suites all pass; lint 0
  warnings). `just perturb` red on main 86dbf870: 9 SCOPE tests from SL-051
  PHASE-03, "invalid number of arguments: 1" (log copy
  `.doctrine/state/slice/050/p05/orrery-perturb-all.log`); seat ruling: pending
  SL-051's fix, rerun after rebase.
- **EX-5:** no path under `src/` or `t/` in any SL-050 commit.

## Autonomy log
<!-- phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · a start failure reaches `Rows.reply` as `{ started = false, argv = ARGV }`; items or `nil, problem` · clarifies sec-3's two-argument contract, keeps it · decided (flag for audit)
- PHASE-01 · rows kind Enter runs ACTION with the raw row id (kind `commands`), not `@id` via `act` · EX-4 allows Enter to do nothing, but the inherited default would have passed `@id`, contradicting sec-3 · decided
- PHASE-01 · scale instrumentation lived only in a gitignored copy of `contrib/noctalia` · keeps VA-2 true without removing code · decided
- PHASE-01 · VA-1 part 2 (user session) not run · user ruling: deferred to the morning · deferred
- PHASE-01 · scale check over budget on open, reload and broad query · EX-5 stop rule; no design adaptation · escalated
- spike · measured remedies · EX-5 ruling pending · decided
- 2026-12-24 · PHASE-01 · EX-5 remedy: user accepted remedies 1+2+3 (lean row code, top-80 ranking, two-callback reload), no narrowing; recorded as DEC-454; design sec-3/sec-4 to be amended and flagged for audit · escalated → user ruled
- 2026-12-24 · seat · rebased the sl-050 chain onto the default chain (9a6c2f21, doctrine-only commits) so DEC-454 mints without colliding with SL-052's DEC-451..453 · decided
- 2026-12-24 · PHASE-01 · design.md sec-3, sec-4, sec-6 amended directly for DEC-454 (lean rows, `lib/rank.luau` top-80, two-callback rows reply, a `rank_test` VT row); the run was not reopened (user ruling via the seat: reconcile practice, past design) · decided (flag for audit/reconcile: design run snapshot rev 76 no longer matches design.md; commitment ledger not refreshed)
- 2026-12-24 · PHASE-01 · plan appended PHASE-01/EX-7, VT-3 and PHASE-04/EX-9 (selection by id only within the top 80; both reply callbacks timed) · DEC-454 consequences; no id renumbered · decided
- 2026-12-24 · PHASE-01 · every rows-kind reply (open, Delete or rename refetch) takes the two-callback path, not only a reload · one fetch path; the hop costs ~1 ms and 3-4 ms latency · decided (flag for audit)
- 2026-12-24 · PHASE-01 · status line shows the match count from `Rank.top` (plus `more` matches and creation rows), equal to the old `#shown` · keeps every kind's status text unchanged under top-80 · decided
- 2026-12-24 · PHASE-02 · refusal texts: an argv field "<field> is not a command"; flags, refresh name their field; an empty `actions` `{}` refused like any argv · EX-1/EX-2 say only "naming the field" · decided
- 2026-12-24 · PHASE-02 · actions, flags, refresh taken from the request only (no kind default), absent → nil; flags merged as fresh tables with `on` boolean; a nil flagChords admits no flag · keeps legacy merges unchanged (EX-2) · decided
- 2026-12-24 · PHASE-02 · VT keyword fixes: a request_test name carries `flagChords`; rank_test's header comment carries `Rank.top` (PHASE-01/VT-3 failed verify-vt: the test's local is `rank`) · VT test_file/keyword fix · decided
- 2026-12-24 · PHASE-03 · Flow contract clarifications (phase sheet D1-D5): a row click is `key enter` with the clicked item; entering the action list seeds ""; Delete drops an outstanding rows ticket; `Flow.view` also returns `items` and `query`; Flow applies rows replies without comparing (the panel compares in its second callback) · keep sec-2/sec-3 contracts; no new event or effect kind · decided (flag for audit)
- 2026-12-24 · PHASE-03 · fixed in verification: the worker's test builder defaulted `flags = {}`, masking a nil-iteration crash for requests without flags (Request.merge leaves `flags` nil); builder now matches merge (35 red), `flagsOf` guard added (green) · test helper shape matched to the real producer · decided
- 2026-12-24 · PHASE-03 · Flow.step clones state on every applied event (shallow, expect cloned); Flow.view in PHASE-04 should be called once per render · cost is per event, not per row; no budget impact expected · decided
- 2026-12-24 · PHASE-01 · VA-1 part 2 run in the user's session with consent (plugin source swapped to a snapshot, restored); within budget, max 12.7 ms · user act · decided
- 2026-12-24 · PHASE-04 · rows reply keeps the selection by id in every mode but the action list (also while busy), not only the list · busy shows the rows, so a reply there should not move the selection by position · decided
- 2026-12-24 · PHASE-04 · `render` consumes `pendingId` (search within the drawn rows), replacing `refetch`'s own search; `finishRename` renders before setting it · ranks once per callback; the legacy rename still lands on the renamed row · decided (flag for audit: EX-4 legacy path touched)
- 2026-12-24 · PHASE-04 · `runAll`'s `after(ok, problem)` also runs on a start failure, for legacy callers too (a refetch that used to be skipped) · the brief's status-bearing completion; harmless re-list · decided
- 2026-12-24 · PHASE-04 · a failed rows-kind Delete notifies twice (runAll's stderr toast and Flow's notify) · Flow's contract unchanged; cosmetic · deferred to PHASE-05 hand check
- 2026-12-24 · PHASE-04 · VA-1 negative control (a) needs a held reply that differs from the rows shown · an identical reply is not drawn, so the mutation is invisible · decided (VA text clarification)
- 2026-12-24 · PHASE-04 · "a Delete that cannot start" is unreachable through the host (runAsync starts any argv; exit 127); witnessed through a scratch build whose runAsync returns false · the branch exists for host refusals · decided
- 2026-12-24 · PHASE-04 · row clicks while busy not witnessed headless (no pointer) · keys cover the same dispatcher; VH-2 covers clicks · deferred to PHASE-05
- 2026-12-24 · PHASE-04 · no Opus review of the effect-runner seam: the orchestrator read the diff against Flow's effects, and the real-panel witnesses and negative controls exercise it · cost; evidence stronger than a read · decided
- 2026-12-24 · PHASE-05 · config not committed: the home repo's projects.lisp/bindings.lisp carry the user's uncommitted prototype edits, and a path commit would bundle them · not ours to commit · decided
- 2026-12-24 · PHASE-05 · `pick-zmx-session` opens with `refresh` 2 without a project too · VH-1 expects a refreshing list; design names it only for the project case · decided (flag for audit)
- 2026-12-24 · PHASE-05 · `file-actions` leads by extension via an optional EXTENSIONS list on `*file-actions*` entries · design says "chosen by extension", unspecified · decided
- 2026-12-24 · PHASE-05 · `just perturb` red from SL-051 PHASE-03 SCOPE tests, not SL-050 · seat ruling: SL-051 PHASE-05 fixes; rerun after rebase · deferred
- 2026-12-24 · PHASE-05 · close-out after rebasing onto ddd6a430 (SL-051 TRIP-FAULT fix): gate green, perturb all pass (EX-3) · decided
- 2026-12-24 · PHASE-05 · VH-1 blocker fixed in config: config-script built "~/…/project-files.lisp" (merge-pathnames borrowed .lisp; namestring kept ~), exit 127; now truename-based native path · missed because neither direct script runs nor check-config open a picker · decided (flag for audit)
- 2026-12-24 · PHASE-05 · VH-1 observation: about 3 frames of resize stutter as the list grows on first load (designed growth) → IMP-230 opening-height field · deferred
- 2026-12-24 · PHASE-05 · VH-1 observation: left/right never reach the query in any non-tree kind (pre-existing panel capture) → IMP-231 · deferred
- 2026-12-24 · PHASE-05 · config at user request during VH-1: Emacs open prefers the context's frame (context-emacs-windows); hidden flag remembered (project-files state file, flags take ON); "leaf in a terminal at the root" action (ghostty --input) · decided
- 2026-12-24 · PHASE-05 · EX-4 hand checks: the user reported "leaf runner is good. zmx good. VH seems good." Taken as VH-1 and VH-2 passed. Mark style (lead glyph vs badge) was not stated, so the shipped default stands · user act · decided
