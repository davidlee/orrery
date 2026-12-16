# Notes SL-033: Event stream: external programs subscribe to WM events over the control socket

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Design review: where it stands

Two passes, both concluded: RV-176, and RV-177, which the user asked for because
nobody independent had read RV-176's repairs. RV-177's last reader found nothing in
the final text. The user accepted the design on 2026-12-15, and it is locked.

Reading cannot settle two things, which stay with the delivery phase:

- the thread timing: its server tests;
- the keyboard after an unlock in a live session (ISS-039): the check by hand.

## Plan: where it stands

Nine phases, with a commitment ledger. Two plan reviews, both concluded with every
finding fixed in the plan: RV-178 (commitments) and RV-179 (sequencing). The design
did not change. What an executor should know first is in `plan.md` § Notes: the WM
without river, which file holds the `subscriber` struct, and the race that hides itself.

## Implementation run

Seat: `/super-orchestrator` (Opus), 2026-12-15, unattended. Working plan:
`orchestration.md` (not binding; the design and `plan.toml` outrank it). Charters
A to H as there; Codex `gpt-6.2-sol` checkpoints after D and F. Halt before `/audit`.

- **Main copy** (user ruling): `/home/david/dev/orrery`, no workspace. Other
  sessions may write here. `jj st` before every commit; commit by explicit path
  (`jj commit -m … <paths>`), source first, then `.doctrine`. Never `git stash` or
  `git checkout`, never bare `jj commit`, no rebase.
- **Dirty at preflight**: only `src/commands/commands.lisp`, the user's edits. Never
  commit, revert or reformat it.
- **Host gate** (authoritative), repo root, always `nix develop -c …`, output to a
  file: `just gate`, baseline 15854/15854, lint 0 warnings. `just integration`,
  baseline 1162/1162, 90 s. "Over its budget" lines are advisory. `just integration`
  and `just perturb` run on the host only.
- **pi forms** (probed 2026-12-15, `cwd` = repo root): `read` is read-only;
  `implement` writes the tree, and `just test` (15854/15854) and `just lint`
  (0 warnings) pass there, about 21 s together. Each run has its own, initially
  empty, Lisp cache, not the host's. **Two compiles at once inside one run break
  each other** (missing `core.fasl`, false style warnings): pi sends tool calls in
  parallel, so every brief says to chain `just test` and `just lint` in one bash
  call. Never run a host gate while a pi run is compiling or editing.
- **Reviews** (user ruling, 2026-12-16; this run only, not a standing rule): after the Codex verification of RV-186 in
  progress on that date, pi `judgement` (DeepSeek) does every review Codex was planned for.
- **No form gaps.** No `nix`, no `XDG_RUNTIME_DIR`, no time zone data in pi.
- **Environment**: auto permission mode; background tasks enabled (a spawn wakes its
  parent when it ends); spawn depth unset.
- **The user's, not the run's**: PHASE-09 EX-4/VH-1, and landing (`just promote`,
  `main`, `stable`).

## Autonomy log

One line per envelope decision: phase, what, why, tier (decided / deferred / escalated).

- PHASE-01: `snapshot-keyboard` is a plist `(:window :context :layer :locked)` and `snapshot-run`
  a plist `(:started :restored :config-loaded)`, compared with EQUAL as `pad` is. The design
  names the facts, not their form. (decided)
- PHASE-01: VT-1 and VT-2 keywords moved in `plan.toml`: the new facts' changes are stated once, in the
  fixture's `unsaved-changes` and `saved-changes`, which three test files read (STD-003). (decided)
- PHASE-01: six old comparison tests merged into one over `saved-changes` (list below). (decided)
- PHASE-01: `record-delta --force`, because another session's commit (`990e045f`) sat under the
  phase's only commit. (decided)
- PHASE-02: an instant (`started`, `config-loaded`) is an integer, milliseconds since the Unix epoch, read by
  `clock-instant` in `src/wm/wm.lisp`. The design gives only the printed form, which has milliseconds. (decided)
- PHASE-02: `tree-windows` (`src/model/tree.lisp`) no longer recurses, though the design's code table does not name the
  file. The design has the publish point call `keyboard-focus`, which reaches it, and SL-017's design forbids recursion
  over data there. Same answers, same order. (decided)
- PHASE-02: `post-to-manage` taken out of `release-restore-hold`; the init-file load uses it too. (decided)
- PHASE-02: no test pins `main`'s order, load then release (RV-181 F-1, by reading). Left to PHASE-09's headless
  river test. (deferred)
- PHASE-03: `change-queue` holds its changes newest first and a take reverses them, as the mailbox does. The design's
  "oldest first" is kept in what a take answers; a put stays cheap on the WM thread. (decided)
- PHASE-03: `waking`, a macro (lock, change, broadcast), came out of `handoff-put` and `handoff-close` in the split
  commit, so the queue does not repeat it. (decided)
- PHASE-03: `await-waitable` is exported as a test hook: a test that wraps it knows when a thread waits. (decided)
- PHASE-03: one line of `docs/architecture.md`, which said the file holds only the snapshot's handoff. (decided)
- PHASE-04: the `config_loaded` event's field is `config_loaded`, the only name the design gives the load time. (decided)
- PHASE-04: field types beyond `encode-field`'s: `:time`, `:symbol` (a role, a rule), `(:item . fields)` and
  `(:items . fields)`. The table is data that holds each nested shape; PHASE-05 teaches the encoder the four. (decided)
- PHASE-04: where the design fixes only the order of the kinds: contexts go in sequence order, then overlays, as in the
  `windows` query; windows in the snapshot's order; containers depth first. The `snapshot` event uses the same. (decided)
- PHASE-04: `tree-containers` in `src/model/tree.lisp`, which the design's code table does not name, beside `tree-windows`. It
  does not recurse, though it could: `change-events` runs on a subscriber's thread, never in `manage`'s cleanup. (decided)
- PHASE-04: a window detached because its context closed sends `window_detached` with the context as the old snapshot
  had it, then `context_closed`. The design's conditions give this; it names no exception. (decided)
- PHASE-05: an offset is whole minutes east of UTC. `event-line` takes a function from an instant to its offset, not one offset: `started`
  and `ts` can lie on two sides of a clock change, and PHASE-06/EX-2 asks for each instant's own. (decided)
- PHASE-05: the encoder knows nothing of offsets: `encode-item` takes a function from an instant to its text. (decided)
- PHASE-05: `subscription-events` is NIL for every event. An empty string in `events` parses, and is then an unknown name. (decided)
- PHASE-05: `:objects` stays beside `(:items . fields)`: VA-1 pins tests that use it. IMP-164 retires it. (deferred)
- PHASE-05: the unknown name moved from VT-2 to VT-1 in `plan.toml`: the check reads the event table, so it is in `events.lisp`. (decided)
- PHASE-05: one line for `model/events.lisp` in `docs/architecture.md`, which PHASE-04 left out. (decided)
- Checkpoint 1 (F-1): after a sequence that ended before `send-focus`, the keyboard's window is the last published one, not the one
  orrery wants. Precision on design sec-2 "The keyboard", which takes `keyboard-focus` as the source: the two agree after every
  complete sequence. What river is sent is unchanged. **For audit.** (decided)
- Checkpoint 1 (F-1): the context stays the one whose cell `keyboard-focus` answers, as the design says. So after such a sequence `focus`
  can pair a window with a context that does not hold it, until the next complete one. **For audit.** (decided)
- Checkpoint 1, second pass (F-1, F-7, F-8): the two F-1 lines above no longer hold. The window is the one river last gave the primary seat's
  keyboard, a seat slot that mirrors river's `manageFinish`. It is orrery's focused window after every complete sequence but the next line's.
  Precision on design "The keyboard", which takes the window from `keyboard-focus`. **For audit.** (decided)
- Checkpoint 1, second pass: when the sent focus was forgotten and the focus is then empty, orrery sends nothing (ISS-041) and river, by its source, keeps
  the old window. The fact says that window, not "none" as the design's table has it for an empty focus, until a focus is sent: DEC-300 asks who
  has the keyboard. **For audit.** (decided)
- Checkpoint 1, second pass: the context is `keyboard-focus`'s, as designed, unless the fact's window is not the one orrery wants. Then it is the first
  context that holds the window, or NIL if none does. So `context` can be null beside a window, where the design has null only without a
  seat. **For audit**, and for PHASE-09's text. (decided)
- Checkpoint 1, second pass: ISS-041, the missing `clear_focus`, is filed, not fixed: it would change what river is sent. (deferred)
- Checkpoint 1, second pass: DeepSeek refused pi for lack of balance for part of the run, so a Sonnet worker wrote the tests and the sub-orchestrator the
  code. (decided)
- Checkpoint 1, third pass (F-7, F-9): a request is held in its own slot under a lock, rather than written to `keyboard-window` at once as the charter
  sketched: a layer surface that comes and goes under the lock would otherwise lose it. (decided)
- Checkpoint 1, third pass: a second lock slot, `river-locked-p`, written by the events at once and read by the settling only. Making `wm-locked-p` immediate would
  change what the drag session sees. (decided)
- Checkpoint 1, third pass: F-9 verified although the verifier's last word on it was no: its one remaining trace is the lateness the design states. (decided)
- Checkpoint 1, third pass: `state-keyboard`'s docstring (`restore.lisp`) says "may not be" for "is not"; no code there. (decided)
- Checkpoint 1 (F-2): a limit the design does not list: `focus` is late at a lock. PHASE-09/EX-5 added, to document it. **For audit.** (decided)
- Checkpoint 1 (F-6): a container promoted to root sends no `layout_changed`. No shipped edit does it; telling it would change the event's
  condition. IMP-165. **For audit.** (deferred)
- PHASE-06: a change in the queue is the list `(instant old new)`. The design names its parts, not its form. PHASE-07 queues the same. (decided)
- PHASE-06: `wanted-event-p`, which says whether a subscription is sent an event, is in `events.lisp`, beside `unknown-event`: it decides from
  data alone (ADR-003). The design's code table gives that file the vocabulary. (decided)
- PHASE-06: a fault is reported by `call-guarded`, as the other guarded steps are: it names the condition's type, not its text. A fault in
  a cleanup step is reported too, which the design leaves open. (decided)
- PHASE-06: after 2038 an offset near a clock change can be wrong (SBCL's limit, RV-192 F-1). Tolerated, not documented. (decided)
- PHASE-06: the integration suite was run though no VA asks for it, as a fixture it uses changed. (decided)
- PHASE-07: the WM without river stayed small (one function, about 45 lines), so `with-session` is not needed. (decided)
- PHASE-07: the stop's steps 2 to 4 are one function in `subscribers.lisp`, `finish-subscribers`, which `stop-control-socket` calls between steps 1 and 5: the
  steps read a subscriber's slots, which `control.lisp` cannot. The state subscriber is there too. (decided)
- PHASE-07: the texts of the two refusals and of the stop's new report, which the design leaves open. A refused hand-over says "the control socket is
  stopping". (decided)
- PHASE-07: `deadline-after` and `seconds-until` in `src/model/handoff.lisp`, which the phase's files do not name: three waits worked out the same time left. (decided)
- PHASE-07: `a-thread-that-cannot-start-leaves-nothing-behind`, a PHASE-08 name (VT-1), is written now, as the charter asked; PHASE-08 keeps it. (decided)
- PHASE-07: the hand-over's refusal while stopping is written and has no test: the control leaves every test green. It is PHASE-08's VA-1. (deferred)
- Checkpoint 2: an interrupted stop is made repeatable, rather than given an `unwind-protect` around its wait: that would close the listener and leave the
  subscribers streaming. Two stops at once now both run to the end, where the second used to answer at once; both are by hand (RV-193 F-6). (decided)
- Checkpoint 2: PHASE-08 gains EX-8 to EX-12, VT-4, VT-5 and VA-3. (decided)
- Checkpoint 2: RV-195 F-1 verified although the verifier's last word on it was no: what it still names is a window only an interrupt by hand reaches. (decided)
- PHASE-08: VA-3's control, the hand-over without the lock, was expected not to fail in every run. EX-9 (a) now asks whether the accepting thread holds the lock, so it fails each time. (decided)
- PHASE-08: `with-steps-before` (`t/fixtures/waiting.lisp`): a form run before each call of a named function. The race tests are written with it. (decided)
- PHASE-08: `t/fixtures/subscribers.lisp` is loaded last of the fixtures (`orrery.asd`), as it uses the running WM. (decided)
- PHASE-08: two bounds of 0.2 s, where EX-6 says tens of milliseconds: within them a subscriber's thread has to write and end, on a busy machine too (RV-196 F-2). (decided)
- PHASE-08: the lock around the stop's last shutdown is held by reading, with no test (RV-196 F-7). (decided)
- PHASE-09: the sub-orchestrator wrote the headless test: only the host runs it, and a brief would have been as long. pi drafted the documentation; the
  sub-orchestrator rewrote it. (decided)
- PHASE-09: `main`'s order at startup (RV-181 F-1) is tested here, in about 0.6 s: `the-first-snapshot-has-the-init-files-load`. No backlog item. (decided)
- PHASE-09: ISS-041's effect, a `context` that is null or another beside a window, half-closed clients, input after a subscribe and a dropped reader are in
  the documentation too, as the charter asks; EX-2 and EX-5 do not name them. (decided)
- PHASE-09: ISS-043, filed and not fixed: a repair would change `main`'s shutdown. The new test's check of `stopping` at river's end, written in this phase, was taken out again. (deferred)
- PHASE-09: `launch-session` moved to `t/headless.lisp` (STD-003, RV-197 F-1). (decided)
- PHASE-09: `session-script-starts-orrery-then-loads-the-init-file` now waits for orrery to end before its directories go. It failed the first full perturb run, and the
  race is older than the slice (PHASE-09 record). Nothing it checks changed. (decided)

### PHASE-01

- **Commit**: `cb7c02a1`. Gate 16155/16155, lint 0, unit suite 6.2 s. Integration 1162/1162, 91.0 s.
- **Controls** (host, each restored byte-identical by `cmp`): `snapshot-with` dropping `run`, 14 failures;
  `facts-with` dropping the title, 8; the saver without `same-saved-state-p`, 14 (one for each unsaved change).
  Also, from the review: `state-snapshot`'s title falling back to the app id, 1; `pairwise-equal-p`
  without its length check, 12.
- **Tests rewritten**, all in `t/restart-state.lisp`: the six `snapshots-differing-in-…` tests (context scalar, tree
  or floating list, window fact, windows held, contexts or focus, pad) became
  `snapshots-differing-in-a-saved-fact-are-unequal-under-both-equalities`,
  `snapshots-differing-in-the-case-of-an-id-are-unequal` and `copies-of-a-tree-and-a-floating-list-are-equal-in-value`.
  `comparison-snapshot` moved to the fixtures, and its first context lost its focus, so one change alters one fact.
- **Review**: RV-180, 8 findings: 6 fixed, 2 nits tolerated. No correctness defect; all were test gaps or prose.
- **pi**: 5 runs, about $0.30. Missed by the writer, caught by the reviewer: a test that read back only the field
  it had set; list changes that all dropped the first element. First draft repeated cases across tests.

### PHASE-02

- **Commits**: `5bd72527` (shared helpers, `tree-windows`, `post-to-manage`; no behaviour change), `52ee93c3` (the
  facts). `8ed1c65b` between them is another session's, doctrine only. Gate 16295/16295, lint 0, unit suite 6.3 s.
  Integration 1162/1162, 90.9 s, on the final source.
- **Controls** (host, each restored byte-identical by `cmp`): `keyboard-fact` with layer before locked, 5 failures;
  `send-focus` clearing the slot, 6. Also: context from the current context, 3; the clock read when the item runs, 6;
  the first seat in place of the primary, 1; restored set before the install returns, 2. The old `tree-windows`
  exhausts the stack in its new test.
- **Existing tests rewritten**: none. `a-restore-that-does-not-return-is-not-retried-or-published` gained one
  assertion; `run-literal` holds milliseconds; `deliver-window-event` calls the new `send-river-event`.
- **VA-2, read by hand**: the diff of `t/layer-shell.lisp` removes only `fresh-layer-seat`, moved to
  `t/fixtures/wm.lisp`, and adds tests. `focused-window` and the body of `send-focus` are not in the diff.
- **Moved to `t/fixtures/publish.lisp`**: `escaped`, `manage-recorded`, `post-all`, `snapshot-window`, `saved-wm`,
  `with-saved-wm`, `call-count`, `last-published`.
- **Review**: RV-181, 8 findings: 5 fixed, 2 tolerated, 1 left to PHASE-09. No correctness defect. The oracle found no gap.
- **pi**: 7 runs, $0.71. One writer reached the 280k context ceiling by reading large files whole, with half the
  tests written; a fresh run with line ranges finished. No Claude spawn.

### PHASE-03

- **Commits**: `27f374f0` (the `waitable` split: `src/model/handoff.lisp` only, no test), then `6bf52c00`
  (`change-queue`). Gate after the split 16295/16295; final 16321/16321, lint 0, unit suite 6.1 s. Integration on the
  final source 1162/1162, 90.1 s.
- **Controls** (host, restored byte-identical by `cmp`): a second close that replaces the first reason, 4 failures.
  Also: a close or a put with no broadcast, 2 each; a take that never waits, 4; the reason read after the lock is given
  up, 1; the changes emptied after it, 2; limit off by one, 4; overflow keeps its changes, 4; a put after a close adds, 6.
- **No sleeping in the new tests**: `waiting-thread` (`t/handoff.lisp`) answers a thread that has looked, found nothing
  and still holds the lock that only its wait gives up. Wrapping `sb-thread:condition-wait` does not work: SBCL
  open-codes the call. The queue's tests that close, put or wait ran 300 times in one image: no failure, no thread left.
- **Existing tests rewritten**: none. The helper `result-of` now also ends a thread that hangs.
- **Review**: RV-182, 6 findings: 4 fixed, 2 tolerated. No defect in the code; the two majors were tests that could
  pass for the wrong reason. The oracle's only gap was this record.
- **pi**: 8 runs, about $0.17. The first oracle passed "empties in one step", which no test then showed; the
  reviewer, asked for surviving mutations, found it. No Claude spawn.

### PHASE-04

- **Commit**: `4a7482ff`. Gate 16462/16462, lint 0, unit suite 6.2 s. Integration not run: nothing calls the code yet.
- **Controls** (restored byte-identical by `cmp`). Host: containers compared by whole-subtree equality (VA-1), 4 failures, two
  of them in `a-change-deep-in-a-tree-lists-one-container`; a position read from the ordinal, 41; attachments for opened windows,
  7; a closed context described by the new snapshot, 5; a detachment's context always from the old one, 2; marks compared, 1.
  Run by pi: the `stopping` row gone; EQ for EQUAL in four places; containers breadth first, reversed or sorted; each fails a test.
- **Existing tests rewritten**: none. The fixture `fresh-copy` now also copies a context's name.
- **Fixtures** (`t/fixtures/events.lisp`): `event-snapshot`, `event-changes` (one pair for each condition, with the whole expected
  event), `silent-changes`, `context-said` and `window-said` (the facts a test expects), `event-of-the-table-p`.
- **Review**: RV-184, 8 findings: 6 fixed, 2 tolerated. No defect in the code. Four majors were mutations that no test caught:
  equal ids and names were always the same object, and every fixture was in alphabetical order. The oracle found 2 gaps, both fixed.
- **pi**: 8 runs, about $0.67. One wrong expectation in the first red run, found by the green run, which stopped and said so.
  No Claude spawn.

### PHASE-05

- **Commits**: `17b1e1d1` (the query fixtures move to `t/fixtures/queries.lisp`; no behaviour change), `b7ee1562` (the wire). Gate
  16669/16669, lint 0, unit suite 6.2 s. Integration on the final source 1162/1162, 90.4 s.
- **Controls** (host, each restored byte-identical by `cmp`): `focus` read from the saved history, 6 failures in three tests. Also: the
  offset's hours and minutes by a signed FLOOR, 1 (-03:30); a null item encoded as an object, 4; the milliseconds by ROUND, 1, or
  TRUNCATE, 1; a subscription to one name refused, 1; a false inside `events` accepted, 1; `Subscribe` taken for `subscribe`, 1; the
  time function not passed to nested items, 1.
- **Existing tests rewritten**: none. `t/control.lisp` lost only the helpers that moved; `b7ee1562` removes no line from it.
- **On a live socket**, until PHASE-07: `subscribe` makes `answer` signal a type error, outside its handlers, so the serving loop answers
  `internal`. Seen by calling `answer`; no test pins it. Only the message of a `malformed` with both no `cmd` and a wrong key changed.
- **Review**: RV-185, 10 findings: 6 fixed, 3 tolerated, 1 to IMP-164. No defect in the code. The oracle's only gap, VT-2's unknown
  name, was the plan's; judged again after the repairs, no gap.
- **pi**: 5 runs, about $0.47. The first draft of the tests repeated long literals and guards: sent back once. No Claude spawn.

### Checkpoint 1 repairs

- **Commits**: `c7eadbb1` (F-5: attachments compared by context), `a064f346` (F-1: an unsent focus is not published). Gate 16696/16696, lint 0,
  unit suite 6.2 s. Integration on the final source 1162/1162, 90.5 s.
- **RV-186**: F-1 and F-5 fixed; F-2 confirmed in river's source, a limit to document; F-3, F-4 and F-6 tolerated, with reasons on the ledger.
  F-4 and F-6 were reproduced, but no shipped code makes either state.
- **F-5 measured** with the reviewer's probe, one title change: 30 windows and 12 contexts, 0.184 to 0.032 ms and 795 to 37 kB; 60 and 24,
  0.718 to 0.087 ms and 3.1 MB to 74 kB. No test guards the cost. `t/events.lisp` is unedited.
- **Controls** (host, each restored byte-identical by `cmp`). New: `state-keyboard` reading orrery's wish, 6 failures; the sent focus alone, 3;
  the published window alone, 18; any non-NIL sent focus trusted, 2. PHASE-02's again: layer before locked, 5; `send-focus` clearing the slot, 6; no
  check that the window is in the snapshot, 3. PHASE-04's again: whole-subtree equality, 5; attachments for opened windows, 4; a closed context
  described by the new snapshot, 1; a detachment's context from the old one, 2; three wrong orders or matches in `context-gains`, 1, 3 and 39.
- **Existing tests rewritten**, all in `t/restore.lisp`: `a-lock-behind-an-unwound-item-is-in-the-next-snapshot` now expects no window from a first
  sequence that sent no focus; `a-closed-focused-window-leaves-the-keyboard-without-a-window` runs a complete sequence first, or it would pass for the
  wrong reason; `a-deep-tree-does-not-exhaust-the-snapshot` sets the sent focus, as it calls `state-snapshot` with no sequence.
- **pi**: 2 runs, $0.12. The reviewer's "high" finding, that no window after `focus_none` is false, does not hold: river clears the keyboard when the surface
  unmaps (`LayerSurface.zig:130`). Its two surviving mutations were right, and are now caught. No Claude spawn.

### Checkpoint 1 repairs, second pass (F-1, F-7, F-8)

**The rule.** `sent-focus` did two jobs. It keeps one: what `send-focus` compares with, which alone decides what river is sent. A new
seat slot, `keyboard-window`, is the window river last gave that seat's keyboard, as far as orrery knows, or NIL. The fact reads the primary seat's.

- **Superseded in part by the third pass below**: where and in which order the slot is settled.
- `send-focus` settles the slot for each seat as river's `manageFinish` does (`Seat.zig:1116-1152`). An exclusive surface has the keyboard:
  NIL, as river drops a request. Else a request was sent: what it named. Else a non-exclusive surface has it and the session is not locked: NIL. Else
  unchanged.
- `focus_exclusive` and `focus_non_exclusive` set it to NIL at once, for a sequence that ends early. `focus_none` leaves it: a window that was sent
  while the surface was up has the keyboard (F-7); if none was, the surface closed and nothing has it.
- `forget-sent-focus`, a lock and an unlock do not touch it (DEC-305 and the design's known limits stand).
- Context: `keyboard-focus`'s, as the design says, except when the fact's window is not the one orrery wants. Then it is the first
  context that holds the window, which is the current one if it does, else NIL.

**The state table.** Start: B has the keyboard and is published, in context 1. "Early end": an item unwinds, a step fails before `send-focus`, the
request itself fails, or the sequence only stops. To the fact they are the same: the slot did not change.

| what happens | complete | early end |
|---|---|---|
| focus moves to A, same context | A, 1 | B, 1: river was not asked |
| `take-focus` B again | B, 1 (sent again) | B, 1 |
| switch to 2, which holds B too and focuses it | B, 2 (nothing sent) | B, 2: the design's context, and true |
| switch to 2, which holds B too but focuses A | A, 2 | B, 2 |
| switch to 2, which holds only A (F-1) | A, 2 | B, 1: 2 does not hold B |
| switch to empty 2 | none, 2 (`clear_focus`) | B, 1 |
| sent focus forgotten, then switch to empty 2 (F-1, second trace) | B, 1, until a focus is sent: river keeps B (ISS-041) | B, 1 |
| as above, but B's only context closed | B, no context | B, no context |
| B moves to 2, focus falls to A | A, 1 | B, 2 |
| context 1 closes, 2 holds B too and focuses A | A, 2 | B, 2 |
| B closes, focus falls to A | A, 1 | none, 1: B is not in the snapshot |
| `take-focus` B, B closes, nothing left | none, the current one | none, the current one |
| non-exclusive surface up, then `focus_none`: it closed | B, 1 (sent again) | none, 1: river cleared the keyboard |
| non-exclusive surface up, A sent, then `focus_none` (F-7) | A, 1 (sent again) | A, 1: river gave it to A |
| as above, but a complete sequence that sends nothing came between, with the surface still up | A, 1 (sent again) | none, 1: river gave the keyboard back to a surface |
| exclusive surface up, A sent, then `focus_none` | A, 1 (sent again) | none, 1: river dropped the request |
| as the F-7 row, under a lock that then ends, with or without such a sequence between | A, 1 (sent again) | A, 1: river held the request for the unlock |
| non-exclusive surface up, A sent, an early end with the surface still up, then `focus_none` (F-7, contested) | A, 1 (sent again) | none, 1: river gave the keyboard back to a surface |
| as above, then switch to empty 2 | none, 2 (nothing sent) | none, 2 |
| locked, exclusive surface up, A sent, then unlock and `focus_none` together (F-9) | A, 1 (sent again) | A, 1: river held the request |
| as above, then switch to empty 2 | A, 1: nothing sent, so river applies what it held (ISS-041) | A, 1 |
| as F-9, but an early end between the unlock and `focus_none` | A, 1 (sent again) | none, 1: river dropped the request at the unlock |
| as above, then switch to empty 2 | none, 2 (nothing sent) | none, 2 |
| locked, exclusive surface up, A sent, an item that unwinds strands the unlock, then `focus_none` | A, 1 (sent again) | none, 1: river dropped the request at the unlock |
| as above, then switch to empty 2 | none, 2 (nothing sent) | none, 2 |
| locked, A sent, an exclusive surface comes and goes, then unlock, early ends between | A, 1 (sent again) | A, 1: river held the request |
| locked, switch to empty 2 (`clear_focus`), then unlock | none, 2 (nothing sent) | none, 2 |
| a lock and an unlock, no focus sent | B, 1: the design's known limit (ISS-039) | B, 1 |
| a layer surface has the keyboard | none, `layer` | none, `layer` |
| locked | none, `locked` | none, `locked`, once the lock item has run |
| primary seat removed, the next was sent A (F-8) | A, 1 | A, 1 |
| primary seat removed, the next was sent nothing | its focus, 1 (sent) | none, 1 |
| first sequence of all | B, 1 (sent) | none, 1 |

- **Commit**: `3944a471`. Gate 16922/16922, lint 0, unit suite 6.2 s. Integration on the final source 1162/1162, 90.6 s.
- **What river is sent** did not change: the compare, the two requests and the write of `sent-focus` are as before, and every existing send test passes
  unedited. New, green before the change too: `a-seat-without-focus-sends-nothing-after-its-sent-focus-was-forgotten`.
- **Controls** (host, each restored byte-identical by `cmp`). PHASE-02's: layer before locked, 5 failures; `send-focus` clearing the slot, 8. The
  rule: the fact reads orrery's wish, 26; `focus_none` empties the window, 1; a surface that takes the keyboard leaves it, 1 (for the exclusive kind only,
  1); a request counts under an exclusive surface, 3; nothing taken back silently, 3; the lock ignored, 2 (by `send-focus` only, 1); forgetting empties it,
  16; set before the request, 1; an unlock empties it, 6; the first seat even if removed, 3; context always `keyboard-focus`'s, 11; the last context that
  holds it, 1. Sending `clear_focus` after a forget, 12.
- **The three tests `a064f346` edited**: `a-closed-focused-window-…` is as it was before. `a-deep-tree-…` expects what it did, but must now send the focus first,
  as it calls `state-snapshot` with no sequence. `a-lock-behind-an-unwound-item-…` still expects no window: its first sequence unwinds before any
  focus is sent, so river gave nobody the keyboard. Also edited: in `the-keyboard-is-the-primary-seats` the second seat's surface is non-exclusive, since river
  drops a focus sent under an exclusive one; its expectations are unchanged.
- **Limits left**: a surface that takes the keyboard back with no event in a sequence that also ends early; a window river took the keyboard from at a
  lock (ISS-039), now also while the focus is empty after ISS-041's trace.
- **Opus** attacked the table before any code: it found the silent take-back and a closed context's cell that still holds its windows, and offered the
  window-only slot, which was taken. **Sonnet** wrote the tests, as pi was down.
- **pi**: 3 runs, $0.16. Two died on DeepSeek's empty balance (HTTP 402), before any edit. The third, `judgement`, reviewed the diff: no defect, and
  three untested mutations, now caught.

### Checkpoint 1 repairs, third pass (F-7 contested, F-9)

**The rule as it stands.** `send-focus` only records what it requested, in a new seat slot `requested-focus`: a window, NIL for `clear_focus`, or
`:none`. It is river's `wm_requested.focus`. `manage`'s cleanup calls `settle-keyboards`, then `publish-state`: river's `manageFinish` also runs
however the sequence ends. Per seat, the first that holds (`keyboard-window-after`, pure):

1. Locked: nothing changes, and the request is held.
2. An exclusive surface: no window, and the request is dropped.
3. A request: what it named.
4. A non-exclusive surface: no window.
5. Else unchanged.

"Locked" is `river-locked-p`, a WM slot the lock events write as they arrive; only the settling reads it. `wm-locked-p` still comes through the
mailbox, for the drag session and the fact's `locked` flag. In every case but the first no request is left. The layer events do what they did. The state table above has the new rows.

- **Commits**: `e772328f` (the rule), `7122833b` (`river-locked-p`). Gate 17062/17062, lint 0. Integration on the final source 1162/1162.
- **What river is sent** did not change: the compare, the two requests and the write of `sent-focus` are the same lines, and no send test was edited.
- **Red first** (13 failures): both contested F-7 rows, both F-9 rows, a surface that comes and goes under a lock, the stop-only sequence, and the two-seat
  test's second part. Green before too: the surface up across the unlock (both rows) and the held `clear_focus`.
- **Controls** (host, each restored byte-identical by `cmp`). On the final source, PHASE-02's: layer before locked in `keyboard-fact`, 5 failures;
  `send-focus` clearing the layer slot, 25. Exclusive before locked in `keyboard-window-after`, 11; settling back in `send-focus`, 19; settling by the mailbox's
  lock flag, 5. On `e772328f`: settling after publishing, 116; a request never consumed, 14; a request recorded before it is sent, 1.
- **Existing tests edited**: `a-deep-tree-…` also settles, as it takes a snapshot with no sequence. The pure table has the new function's arguments.
- **Limits left**: ISS-039 and ISS-041 as before. The fact's `locked` flag is a sequence late when an earlier item unwinds, as the design says ("The lock"). If a second
  non-exclusive surface opens and closes between two sequences while a first has the keyboard, river sends `focus_none` though the first keeps it:
  the fact says no window and no layer. The protocol does not name the surface, so orrery cannot know. The second pass's limit, a silent take-back in a sequence that
  ends early, is gone.
- **Verification**: DeepSeek, not Codex (user ruling). It broke `e772328f`: a stranded unlock was settled under the old lock flag, which a red test confirmed.
  `7122833b` repairs that. On the pair it found F-7 to hold. It still refused F-9, over the late `locked` flag alone. The design states that lateness and
  `a-lock-behind-an-unwound-item-is-in-the-next-snapshot` pins it, so it is not F-9's defect. The sub-orchestrator verified both on that reading.
- **pi**: 4 runs, $0.32: `implement` $0.11, `judgement` review $0.11 (no defect; it missed the stranded unlock), verifier $0.09 and $0.02. No Claude spawn.

### PHASE-06

- **Commits**: `cd14b714` (`waiting-thread`, `call-with-waits-on` and `result-of` move to `t/fixtures/waiting.lisp`; a connected pair of sockets), `34f3a36b` (the
  thread). Gate 17198/17198, lint 0, unit suite 7.3 s (6.2 s before). Integration 1162/1162, 90.9 s.
- **Who owns what.** `start-subscriber` is called with the server's lock held. Until it returns, the caller owns the stream and the socket; a thread that
  cannot start leaves the list as it was, so the caller still owns them. After it, only the thread closes them. It leaves the list first, under the lock.
- **VA-2**: the suite 50 times in one image on the final source: no failure, 56.1 s, 1.1 s a run. Earlier, 50 more with two
  busy loops for each core: no failure, slowest 1.37 s. Threads and open descriptors the same before and after, each time.
- **VA-1**: the grep finds nothing in `subscribers.lisp`; in `events.lisp` only snapshot facts and names that are no accessor. Read by hand: the one lock
  taken is in `remove-subscriber`, around the list. `write-event`, `write-change` and `write-changes` take none.
- **Controls** (host, each restored byte-identical by `cmp`). Leaving the list last, 5 failures; the offset without daylight saving, 2. Also: the offset's sign, 2; one
  offset for a line, 2; no `:abort`, 7; going on after a missed deadline, 1; a deadline reported, 1; a broken pipe reported, 1; `stopping` on any close, 2; the reason acted
  on before the batch, 13; the reason read again, 2; `stopping` after a fault, 2; one deadline for a batch, 2; the clock read for each line, 8; `stopping`'s time read at the
  start, 1; unwanted events sent, 1; the queue left open, 5; closed for another reason, 5; the whole list emptied, 1; the newest taken off, 1; the list changed without the
  lock, 1; the server's lock held for a batch, 1; the socket's step unguarded, which ends the suite in the debugger.
- **How a test knows the thread is inside a write**: the accepted end has a send buffer of 4096 octets and the line has 40 000, so once the client has one octet to
  read, the thread stays in the write until the client reads.
- **Existing tests rewritten**: none. `t/handoff.lisp` and `t/events.lisp` lost only the helpers that moved.
- **Review**: RV-192, 7 findings, none in what the code does today: 4 fixed, 3 tolerated. The oracle found no criterion unmet and four clauses that no test held; asked
  again after the repairs, all four are held.
- **pi**: 6 runs, about $0.62. The first run reached the context ceiling with a draft twice as long as needed, three of whose checks showed less than they said (sent back
  once). The code's writer found that the fixture's default title was the base snapshot's own, so a "change" sent no event. The sub-orchestrator simplified the
  code and the repaired tests by hand. No Claude spawn.

### PHASE-07

- **Commits**: `a3d7bd2d` (`answer` takes a parsed request), `340b64ab` (the fixtures), `cf617b1e` (subscribing and the stop). Gate 17307/17307, lint 0, unit suite 8.1 s. Integration 1162/1162, 90.8 s. `just perturb subscriber-limit` and `queue-limit` pass.
- **Who owns what.** The accepting thread owns the stream and the socket until `hand-over` answers true, the subscriber's thread from then on. `hand-over` is one hold of the
  server's lock: stopping, `start-subscriber`, the slot cleared. `finish-serving` takes the slot's value as it clears it, and `serve-connection` closes only when there was one.
  Whatever goes wrong before that, closing the queue is all there is to undo.
- **What the lock is held for**: reading or writing `stopping`, `connection` and `subscribers`; starting the thread; the two shutdowns of a socket. Never for a join, a write to a client,
  or a queue's lock.
- **A defect that a green gate hid**: the stop past its bound passed 0 to `join-thread`, which SBCL refuses. The gate was green once by luck; the 50 runs failed 46 times. Loop a threaded
  suite before believing it.
- **50 runs** in one image on the final code: no failure, slowest 1.7 s; threads (1) and open descriptors (6) the same before and after. 20 more with 32 busy loops: no failure, slowest 2.0 s.
- **Controls**, each the mutated function compiled into a running image, the files untouched (checksums the same), with the number of failed checks. The state subscriber left in place when its
  queue is closed, 2. The stop: the accepting thread not joined, 0 here and 11 in `control-headless`; not woken, 6; queues closed as `:ended`, 4; not closed, 14; threads not joined, 10; a bound for
  each, 1; not shut down, 8; answering true all the same, 1; the listener left open, 3 (a check added for it); subscribers finished before the accepting thread, 3; the lock held while joining, 4.
  Subscribing: the slot not cleared, 42; the queue left open after a failure, 1; another clock, 5; one more than the limit, 1; `events` ignored, 1; unknown names let through, 1; the name
  left out, 1; the shipped queue limit instead of the server's, 1. The hand-over without its stopping check: 0, for PHASE-08.
- **Existing tests rewritten**: `a-command-run-while-held-succeeds-and-is-replaced-by-the-restore` runs its command under `with-running-wm`, as `called-in-wm-during-manage` is gone; in
  `t/init-file.lisp` one helper reads `recorded-send`'s keywords. In `t/control-headless.lisp` five calls of `answer` take a parsed request. No expectation changed.
- **Interleavings** (for checkpoint 2 and PHASE-08). Tested: the thread cannot start; the thread ends before the accepting thread's cleanup (a queue limit of 1); a stop with subscribers writing
  past the bound; a stop with changes queued, under a live and an ended WM; a stop before a first publish. Not tested, PHASE-08 has a criterion: no WM, or no answer, for a
  subscribe; a stop before or during the subscribe's call, within and past its bound; a publish after the queues closed. Not tested and in no criterion: the WM ends while a subscribe waits for its call; a
  subscriber ends by itself between the stop's copy of the list and its close (the first close stands, so no `stopping`); one leaves the list after the bound and before the last hold (the stop
  answers true). Impossible: a shutdown of a reused descriptor, since the thread leaves the list, and the accepting thread clears the slot, under the lock before either closes.
- **Review**: RV-193, 9 findings (1 from the loop): 4 fixed, 5 tolerated. The oracle found no criterion unmet. Clauses that no test holds: the call timeout of a subscribe and the refusal while
  stopping (both PHASE-08's), and `main`'s order, which the diff does not touch.
- **pi**: 5 runs, $0.49. Its tests were twice as long as needed, and one relied on the order of state subscribers; the sub-orchestrator shortened both tests and code by hand, and that is where the
  zero timeout came in: pi's version had it right. No Claude spawn.

### Checkpoint 2

Three DeepSeek reviews of PHASE-06 and PHASE-07, judged one claim at a time. The real ones are on RV-195.

- **Commits**: `88bd6a0e`, and `6f2ef836` for a contested repair. On the last: gate 17322/17322, lint 0, unit suite 8 to 10 s. Integration 1162/1162, 90.6 s. The suite 50 times in one image: no failure, slowest
  1.78 s, threads (1) and descriptors (6) the same before and after.
- **Who can interrupt orrery's threads**: nothing in `src` calls `interrupt-thread`, `terminate-thread` or `with-timeout`. The two `with-deadline` scopes end inside
  `read-request-line` and `write-reply-line`. A SIGTERM unwinds the main thread, then the exit ends the others (tried), and the process goes with them. What is left is a C-c in
  a REPL, which reaches only the thread that calls a stop, and a spent heap.
- **Repaired**: a stop that unwinds could not be finished (cp2-2 F1; RV-195 F-1); the served-connection slot set outside its `unwind-protect` (cp2-1 D6, cp2-2 F2; RV-195 F-2); no
  test saw the report of a cleanup fault (cp2-3 claim 4; RV-195 F-3).
- **To PHASE-08**: the lock held over a slow read or write (cp2-3 claim 6; RV-195 F-4); the uncovered interleavings, and the hand-over's stopping check (cp2-3 claim 2; RV-195 F-5).
- **Tolerated**:
  - D2, a subscriber still listed after a failed removal: RV-193 F-5, no new evidence. I8 gets no test for it.
  - D3 and cp2-2 F3, an interrupt inside the hand-over's hold: RV-193 F-4. cp2-2 F4, the accepting thread writing `internal` on a stream it has given away: the same window and the
    same reason, as no form between the hand-over and the cleanup can signal. I9 gets no test.
  - D4, two stops at once: RV-193 F-6. I25 gets no test.
  - cp2-3 claim 1, a report from the WM thread: `call-guarded` did so before the slice, and the state subscriber adds no ordinary fault to it: it conses, reads a clock and takes a lock.
  - cp2-3 claim 5, the cost of a put: a walk over 1024 conses at most. The design has each subscriber work out its own events.
- **False**:
  - D1, a slow subscriber uses up the others' time: every queue is closed before the first join, so all write through the whole bound, and only those still listed are cut off.
  - D5, deadlines on the wall clock: SBCL 2.6.9's `get-internal-real-time` calls `clock_gettime` with clock 6, CLOCK_MONOTONIC_COARSE (read from its machine code).
  - cp2-2 F5, a state subscriber left until the next publish: the design says so. After a planned stop there is no WM to leave it in.
  - cp2-3 claim 3, the write deadline read from the global: `the-server-keeps-the-bounds-it-started-with` fails (integration suite).
  - cp2-3 claim 7, fixtures that hide an accepting thread that ended, or an open socket: the mutations fail 7, 5 and 5 checks of `subscribers`.
  - cp2-3 claim 8, equal states published: six tests of `t/restore.lisp` fail.
  - cp2-3 claim 9, `:ended` treated as `:finishing`: no test fails, and none can, as only the thread itself closes a queue as `:ended` once it runs.
- **Mutations with no failure**: the two of claim 6; `ignore-errors` for `call-guarded` in the cleanup (now fails); events also worked out and encoded on the WM thread (claim 5), which PHASE-08/EX-4
  must show. A queue's lock held while its changes are written fails 8 checks. A control that changes nothing was green.
- **Verification**: a fresh pi `judgement` run contested F-1: the mark was first cleared after the listener's close, where the file's inode is no longer pinned. Now it is cleared just before. It then
  contested the converse, an interrupt between the two that leaves the listener open: tolerated, as only an interrupt by hand reaches it, and it costs one descriptor.
- **pi**: 3 runs (one continued), about $0.06. No Claude spawn.
- **Not worth a test**: I8, I9, I25, above; I11, a change put between the stop's closes of two queues: each queue is alone, and its own tests hold what a put before and after a close does.

### PHASE-08

Tests only: no defect was found in the source, and no file of `src/` changed.

- **Commits**: `31608419` (failing subscribes, places: EX-1, EX-5, EX-7, EX-8, EX-11), `4bf06968` (the stop's races: EX-2, EX-3, EX-9, EX-10), `d607f6aa` (the stalled reader, the lock: EX-4, EX-12), `ee39a245` (two bounds).
  On the last: gate 17480/17480, lint 0. Integration 1162/1162, 90.8 s.
- **Suite time** (EX-6): the unit suite 6.2 s before the slice (`78469e22`), 8.1 s after PHASE-07, 8.8 s now (over its 5 s budget, advisory). The new tests take about 1 s. The slowest test of the suite `subscribers` is still PHASE-06's
  `a-slow-steady-client-gets-the-whole-batch`, 0.7 s.
- **VA-2**, on the final code, one image: 100 runs, no failure, mean 2.52 s, slowest 2.59 s; 20 runs with 32 busy loops, no failure, slowest 3.31 s. Threads (1) and open descriptors (6) the same before and after, both times. The loops were killed by
  pid and none was left. 100 runs before the last edit were clean too.
- **How an order is shown**. `with-steps-before` runs a form before a call of a named function, on the calling thread: it tells the test that the point was reached, and can hold the thread there. `call-with-subscribe-in-flight` holds the WM until the accepting
  thread waits for its call. `leaving-nothing` compares threads, descriptors, the list and the served slot before and after.
- **Controls**, each the mutated function compiled into a running image, no source file touched (checksums the same), with the number of failed checks in the new tests, on their final form. A run with nothing changed is green.
  - VA-1. The hand-over without its stopping check (0 before this phase): `a-stop-passes-...` 6, `a-stop-waits-...` 2. The queue not closed on failure: 1 each in both, in `a-thread-that-cannot-start-...` and in `a-failing-add-...`.
  - VA-3. The last hold reads the stop's copy of the list: `a-stop-meets-...` 4, and five in four others. Each queue closed only as its thread is joined: `a-slow-client-...` 4, `a-change-after-the-stop-...` 3. The lock held for the read: `a-slow-request-...` 2; for the reply's
    write: 2. The hand-over without the lock: `a-stop-meets-...` 1, each time.
  - EX-4. Events worked out on the WM thread: 1. A line made there: 1 (checkpoint 2 found both uncaught). The put waits until the subscriber has taken it: 1, and others. No overflow: 2.
  - Others: the server's call timeout ignored, 1; the failed subscribe's socket left open, 7 tests; the subscriber's socket left open, 8 tests; not taken off the list, 8 tests; the state subscriber left in place, 8 tests; published while a restore is interrupted, 1; a put after the close
    kept, 8 tests; listed connections not shut down, 2 tests; the served one not shut down, 2. A control that leaks a thread gives `a-stop-passes-...` one more failure in the controls after it, in the same image.
- **Loops**: in the first one, 1 run of 15 failed: a test's fault. The next subscriber's snapshot held the long title of the case before, within a deadline of 50 ms (RV-196 F-1). A green gate had hidden it.
- **Existing tests rewritten**: `a-thread-that-cannot-start-leaves-nothing-behind`, on the shared helper, which also counts threads and descriptors. `subscribers-past-the-bound-are-shut-down` and `lines-of-a-stop` use the new helpers. `with-held-wm` and `big-reply-table` moved to
  `t/fixtures/` unchanged. No expectation changed.
- **Review**: RV-196, 8 findings: 3 fixed, 5 tolerated. The oracle found nothing unmet and three clauses partly: the next request after a stop (there is no server then), the put that does not wait (the control above shows it), the order of the stop's joins (RV-196 F-8).
- **pi**: 5 runs, $0.48. All three writers were right about the behaviour and twice too long; the sub-orchestrator wrote the tests again by hand on shared helpers, and all the faults above came in there or in the spec. No Claude spawn.

### PHASE-09

- **Commits**: `0be7e367` and `25e19d30` (the headless tests, and the repair of an old one), `cb143f94` and `b8293233` (`docs/control-socket.md`, README). No file of `src/` changed.
- **Results on `b8293233`**, each in a fresh `nix develop`: `just gate` 17480/17480, lint 0 warnings, unit suite 8.8 s. `just integration` 1199/1199, 92.1 s; its output shows `Running test THE-STREAM-MATCHES-THE-COMMANDS`.
  `just perturb`, all defaults at once: `all: pass`, 17480 and 1199 checks, 107 s.
- **The test**, `t/events-headless.lisp`: thirteen steps over the socket, each with the events it must cause, in order and no other. It ends with what the lines alone give: the current context's name at each
  point, and the events and time per context. `beta` is visited once, and its time is bounded by the test's own clock. A step that gets no event fails within 10 s and names itself.
- **At startup**: `the-first-snapshot-has-the-init-files-load` holds the init file while a client subscribes. The first line has the load's time, no `config_loaded` follows.
- **Loops**: 12 and 8 runs clean, 1.1 s each; on the final code 3, and 15 with two busy loops for each core, clean (one took 14 s: ISS-043 left the socket file).
- **What the loop under load found**: the startup test first asked for `stopping` when river ends, and 4 of 10 runs got none, though both gates and a full perturb run were green. A SIGTERM during `main`'s cleanup cuts the
  stop short, and river sends one as it ends. Filed as ISS-043, with what was seen and what is inferred. The test no longer asks for it; the documentation says it can be missing.
- **Controls**, compiled into a running image, with the number of failed checks: no `layout_changed`, 1; no `contexts_reordered`, 1; `window_closed` twice, 3; a change's events reversed, 10; one `ts` for every line, 1; a wrong
  position, 10. Nothing changed, 0, before and after. In the file, restored byte-identical by `cmp`: `main` releasing the hold before it loads the init file, 1.
- **The first full perturb run failed**, in `session-script-starts-orrery-then-loads-the-init-file`, which the slice had not touched: its fixture deleted the test's directories while the session's orrery, which outlives river for a moment, was
  removing its own files. At the baseline `78469e22` the same test failed once in 148 runs, with another file, and the socket was still there at 5 of 12 deletions. It now waits until the socket file is gone, which
  `main` removes last: 0 of 12, and 145 runs clean.
- **Existing tests rewritten**: that one, as above, through `end-launched-session` (`t/headless.lisp`). No expectation changed.
- **Documentation**, checked: each event and field against `*event-table*`, with none missing on either side; each sentence against the code, twice; a newcomer's reading, which wrote a logger and a bar segment from the document alone. Its two
  commands were run on a headless river.
- **EX-3**: no `::` into orrery's packages from `src`, `bin` or `scripts`, but the driver of the perturbation run, which names variables. Each new export is used outside its package or by the tests, but `make-subscription`, which
  only `parse-request` calls.
- **Review**: RV-197, 7 findings: 5 fixed, 2 tolerated. The oracle's partial clause, time per context, is RV-197 F-2; asked again after the repairs, every other clause is met. The last edits of the test and one table row came after it.
- **pi**: 6 runs, $0.30. The documentation's writer reached the context ceiling with its work landed. The reviewer claimed a bound that is often zero, and withdrew it. No Claude spawn.
- **VH-1 is done** (user, 2026-12-16). Result and instructions below.

## For the user: VH-1, the live check

**Done** (user, 2026-12-16, after panopticon's adapter was deployed: "ok i did all that"). The user reported one thing:
after the unlock no window had the keyboard, as ISS-039 predicted. They named no other difference from the table. Not
recorded: what the `focus` line at the unlock named, and what brought the keys back. No capture file was kept.

After your own promotion and a restart of orrery. In a terminal in the live session, one command (tried on a headless river). It keeps the whole lines in
`/tmp/orrery-stream.jsonl` and prints time, event, context, window, and `layer` or `locked`:

```sh
printf '{"cmd":"subscribe"}\n' | socat -t 999999 - UNIX-CONNECT:"$ORRERY_SOCKET" | tee /tmp/orrery-stream.jsonl |
  jq --unbuffered -r '[.ts[11:23], .event, .context.name // "-", .window.title // "-", if .layer then "layer" else "" end, if .locked then "locked" else "" end] | @tsv'
```

| do this | expect |
|---|---|
| nothing yet | `snapshot`, at once. In the file, `config_loaded` is a time, and `restored` is true if orrery took up a saved state |
| switch to another context and back | each time `context_switched`, then `focus` if the keyboard's window or context changed. Entering the blank context at the end and leaving it opens and closes nothing |
| open a window in the blank context at the end, then close it and leave | `context_opened` and `window_opened`, `layout_changed`, `focus`; then `layout_changed`, `window_closed`, `focus`; on leaving, `context_closed`, `context_switched`, `focus` |
| open the launcher, close it | `focus` with `layer` and no window; then `focus` with the window. `layer` may stay for one line more |
| a spinner: in another terminal, `bash -c 'for i in 1 2 3 4 5 6; do printf "\033]0;spin %s\007" $i; sleep 0.3; done'` | one `window_title` for each change, and nothing else. Your shell may add one when it sets its own title |
| lock | `focus` with `locked` and no window. It can come late, once the lock screen is drawn |
| **unlock, and type without clicking** | `focus` without `locked`, naming the focused window. **Does that window get the keys?** By ISS-039 it should not, until you change the focus or click |
| restart orrery, last | `stopping`, and the command ends. Run it again: a new `snapshot`, `restored` true, with the same context and window ids |

For ISS-039, please say: whether the keys arrived after the unlock without a click; if not, what brought them back; and what the `focus` line at the unlock named. Anything else that differs from the table is a question for
`/consult`, not a quiet fix.

## For audit

- **Done**: all nine phases are `completed`. At the audit, PHASE-09's EX-4 and VH-1 were open; the user did the live check later on 2026-12-16 (§ For the user).
- **Landed** 2026-12-16 at `e9d11fa3` by the user, and running in the live session since 09:13 (a subscribe there answered a correct snapshot).
- **Checkpoint ledgers**, both concluded: RV-186 and RV-195. Phase reviews: RV-180, RV-181, RV-182, RV-184, RV-185, RV-192, RV-193, RV-196, RV-197.
- **Against the locked design**:
  - *The keyboard* (design sec-2), above all. The design takes the window from `keyboard-focus`. The code takes the window river last gave the primary seat's keyboard, settled at the end of every sequence: "Checkpoint 1 repairs, third pass", and
    its state table in the second. After a forgotten sent focus and an empty focus, the fact names the window river still gives the keys to, where the design's table says none (ISS-041). New slots: `keyboard-window`, `requested-focus`,
    `river-locked-p`.
  - `context` can be null, or another context, beside a window. The design has null only without a seat.
  - `focus` is late at a lock (RV-186 F-2), a limit the design does not list. So is the second layer surface (EX-5).
  - A container promoted to root sends no `layout_changed` (IMP-165).
  - A stop that was interrupted can be run again, and two stops at once both run to the end (RV-193 F-6, RV-195 F-1).
  - `stopping` can be missing when river itself ends (ISS-043). The design says that an unwinding `main` still sends it.
  - Files the design's code table does not name: `src/model/tree.lisp` (`tree-windows` no longer recurses; `tree-containers`), `src/session/session.lisp`, `docs/architecture.md`. Functions placed by decision: `wanted-event-p`, `deadline-after`, `seconds-until`.
  - Design sec-3 and sec-4 say README has the account of the stream. It is in `docs/control-socket.md` (plan.md § Notes).
  - Design sec-7 "For reconcile" stands as written.
- **`verify-vt 33`**: 27 of 27 PASS.
- **Conformance warnings**, left for audit: none undelivered. Six undeclared: IMP-160's two files and RFC-006, which are another session's commits inside PHASE-01's and PHASE-02's ranges; `docs/architecture.md`, `src/model/tree.lisp` and
  `src/session/session.lisp`, which are this slice's (autonomy log, PHASE-02 to PHASE-07).
- **Existing tests rewritten**, by phase (details in each record):

  | phase | tests |
  |---|---|
  | 01 | `t/restart-state.lisp`: six `snapshots-differing-in-…` became three |
  | 02 to 06 | none. 02 added one assertion to `a-restore-that-does-not-return-is-not-retried-or-published` |
  | checkpoint 1 | `t/restore.lisp`: `a-lock-behind-an-unwound-item-is-in-the-next-snapshot` expects no window; `a-deep-tree-does-not-exhaust-the-snapshot` sends and settles the focus first; `the-keyboard-is-the-primary-seats` has a non-exclusive surface; `a-closed-focused-window-…` was edited, then put back |
  | 07 | `a-command-run-while-held-succeeds-and-is-replaced-by-the-restore` uses `with-running-wm`; five calls of `answer` in `t/control-headless.lisp` pass a parsed request; a helper in `t/init-file.lisp` |
  | 08 | `a-thread-that-cannot-start-…`, `subscribers-past-the-bound-are-shut-down`, `lines-of-a-stop`: shared helpers |
  | 09 | `session-script-starts-orrery-then-loads-the-init-file` waits for orrery's end |

- **Suite times**, before (`78469e22`) and after: unit 6.2 s and 8.8 s, budget 5 s (CHR-027); integration 90.3 s and 92.1 s, budget 75 s (CHR-028). Checks: 15854 and 17480; 1162 and 1199.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · reconcile (REV-038) · b8293233

### Produced

- RV-177 — second design review pass
- DEC-305 — focus while the session is locked
- RV-178, RV-179 — plan reviews
- RV-180, RV-181, RV-182, RV-184, RV-185, RV-192, RV-193, RV-196, RV-197 — PHASE-01 to PHASE-09 code reviews
- RV-186, RV-195 — checkpoint reviews 1 and 2
- RV-199 — audit; its Reconciliation Outcome says what reconcile wrote
- REV-038 — the governance changes

### Learned

- mem.fact.river.layer-focus-kind-only — why the layer slot is never cleared by orrery
- mem.fact.sbcl.condition-wait-open-coded — how a test acts once a thread waits, with no sleep

### Open

- REQ-026 — stays `pending`: no bar shows the context's name from the feed yet
- ISS-039 — focus is not sent again after an unlock; confirmed by the live check (VH-1)
- ISS-040 — lint misses a warning that a cold build prints; older than the slice
- ISS-041 — no `clear_focus` when the sent focus was forgotten and the focus is then empty
- ISS-043 — a SIGTERM during `main`'s cleanup cuts the stop short
- IMP-156, IMP-159, IMP-164, IMP-165 — follow-ups outside the slice
