# Notes SL-050: Picker rows kind: any command's rows, flag keys, an action list per row, and refresh

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open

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

## Autonomy log
<!-- phase · what · why · tier (decided / deferred / escalated) -->
- PHASE-01 · a start failure reaches `Rows.reply` as `{ started = false, argv = ARGV }`; items or `nil, problem` · clarifies sec-3's two-argument contract, keeps it · decided (flag for audit)
- PHASE-01 · rows kind Enter runs ACTION with the raw row id (kind `commands`), not `@id` via `act` · EX-4 allows Enter to do nothing, but the inherited default would have passed `@id`, contradicting sec-3 · decided
- PHASE-01 · scale instrumentation lived only in a gitignored copy of `contrib/noctalia` · keeps VA-2 true without removing code · decided
- PHASE-01 · VA-1 part 2 (user session) not run · user ruling: deferred to the morning · deferred
- PHASE-01 · scale check over budget on open, reload and broad query · EX-5 stop rule; no design adaptation · escalated
