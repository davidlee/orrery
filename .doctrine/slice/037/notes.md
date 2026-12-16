# Notes SL-037: Camera animation: ease the scrolling camera through a pure motion layer

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Drafting

The leads read from the code on 2026-12-16 are answered in the design: what
render records (sec-2, sec-4), the shift and the single tier reader (sec-3), the
drag paths (sec-5), the ticker's loop and lifecycle (sec-6).

- The model part (`strip-after`, `frame-plan`) was run against the real model
  code as a throwaway prototype; sec-2 and sec-8 quote its numbers.
- Two pi surveys fed sec-3, sec-4 and sec-8: readers of the tiers, chrome redraws
  under a shift, and existing tests at risk. By reading only; no suite was run.
- `t/fixtures/plans.lisp` defines `strip-plan`, so the new record is
  `drawn-strip`: a `strip` struct would clash with it.

The `design-accepted` act recorded before any design existed went stale when the
first section was declared. The user accepted all eight sections on 2026-12-16, and
the design locked at revision 65.

### For review

Drafter's choices, not covered by the user's decisions:

- sec-4: motion state is a record on the WM, replaced by each render, not a slot
  of the cell.
- sec-3: `cell-tiers` reads the frame plan for every reader, `arrange` included.
- sec-2: a motion is live while its offset is not 0, so it ends when the offset
  rounds to 0, a little before its duration is over.
- sec-6: the ticker's first request goes out at once, at the cost of one nearly
  motionless frame per slide.
- sec-6: the saver and the subscribers move to a shared `make-reporting-thread`.

The whole design has been run as a throwaway patch over f949d561
(`research/raw/rv213-prototype-3.patch`, gitignored; the cases in
`rv213-codex-cases.lisp` and `rv213-same-sequence.lisp`). Both suites passed with
the slide on by default. On a headless river 12 slides ticked every 16 to 17 ms,
rested at about 168 ms, and sent nothing after; the thread ended at `stop`. The
patch leaves out `make-reporting-thread`, the `settle-drags` change and the wording
of the warning. Not run: a ticker failing on a live river.
The same patch applies to main at c7ef5cfc, and both suites pass there too.

Checked in river's source (`WindowManager.zig`, `Seat.zig`, dba7e0e): a render
follows every manage before the next one, and river holds input back during a
sequence, then hit-tests it against the scene just rendered. So a press is read
at the offset it was made at.

### Would another review pass help?

No further pass on the design is proposed. The last one (RV-213, Codex) ended with
all 18 findings verified and none new, and the design has been run, not only read.
Only sec-8's test wording changed after it, for STD-004 and STD-005.

What is left shows better in code than in the text, so phase reviews should probe:

- a ticker that fails, or a WM thread that cannot start, on a live river;
- `make-reporting-thread` and the `settle-drags` change, which no prototype has;
- tests that scroll a strip on river and then assume it is at rest:
  `in-wm-settled` can return between two ticks;
- how the slide looks and feels, which only the user can judge.

## Planning

- **Tell the user when PHASE-04 ends:** until PHASE-05 is complete, a strip whose
  root sets `:duration` by hand can drop a swap on the wrong tile (RV-221 F-2,
  tolerated). The default is 0 until PHASE-05/EX-10.
- A Codex probe in a scratch copy reproduced that fault with the prototype less its
  drag rules; both suites passed over it, so no existing test would notice.
- PHASE-03's start failures can be tested without a compositor, by stubbing the
  display operations (probed by Codex). `t/fixtures/running-wm.lisp` bypasses `start`.

## Implementation run

Seat: `/super-orchestrator`, started 2026-12-16, for charters A to E (PHASE-01 to PHASE-06). Operating sketch:
`orchestration.md`. Main copy, jj workspace `default`, from `46dd763e`.

- **User rulings** (2026-12-16): the sketch is agreed: five charters; one Codex checkpoint (`gpt-6.2-sol`) before
  PHASE-05/EX-10; one Opus review of PHASE-03's thread code. Push the user one line when PHASE-04 ends. Never promote;
  never edit `~/.config/orrery`. If the river test shows that the ticker's requests bring no frames, stop and tell the
  user. Stop before audit, with PHASE-06 in progress and VH-1 open.
- **Host gate** (authoritative): `nix develop -c just gate`. Baseline 19422/19422, lint 0 warnings.
  `nix develop -c just integration`: 186 tests, 1217 checks. Send output to a file and read the exit code.
- **pi forms** (probed): `implement` writes the tree and `just test` exits 0 there with the host's count, so no
  sandbox-only test failures. `judgement` is read-only. Both have sbcl, just, rg, jj, doctrine; `implement` also has
  river, foot, jq, socat, shellcheck, cmp; neither has nix.
- **pi lint: run it twice.** The sandbox starts every run with an empty fasl cache, so a run's first `just lint` exits 1
  with 2 or 3 warnings (ISS-040: `context-cell`, `destroy-proxy`) and the second exits 0. Only the second counts. Every
  `implement` brief says so, or the worker tries to mend them.
- **Policy caps**: 280k context, 900 s, $1 a run.
- **Env**: background tasks enabled; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` unset; session in auto mode. Codex models
  listed 2026-12-16: `gpt-6.2-sol` is current for its tier.
- **Other writers**: sessions on SL-026 and SL-036 hold uncommitted `.doctrine` files here. None had changed `src` or
  `t` at the start.
- **Operator inputs**: none needed.

## Review passes

## Autonomy log

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-16 · plan reviewed, ready · 4ed35bf9

### Produced
- Design accepted and locked; plan in six phases with a commitment ledger.
  No source changed, so no gate was run.
- RV-213 — two pi reviews, then Codex (gpt-6.2-sol); 18 findings, all verified; concluded.
  Sec-8's tests were reworded for STD-004 and STD-005 after that
- RV-220, RV-221 — plan reviews (pi, then Codex); 14 findings, all verified; one tolerated
- DEC-337 amended: space past the strip's end during a slide is accepted (RV-213 F-2)
- DEC-339 amended: a scroll caused by releasing a tile drag is drawn at rest
- minted: ISS-046 — a swap press on a partly visible column at rest can swap on
  release; IMP-169 — refresh-rate cadence; IMP-170 — motion policy in the style

### Learned
- CHR-043 — what the wake sources cost and how even they are

### Open
- DEC-327, DEC-329, DEC-330, DEC-332, DEC-334 — the first five answers, each
  with amendment notes
- DEC-337, DEC-338, DEC-339, DEC-340, DEC-341, DEC-342 — the answers that amend
  them
- ADR-002 — its list of shared state needs a revision at reconcile (DEC-341)
- ADR-004 — the source of river requests and chrome geometry needs one too (DEC-329)
- SL-036 — touches the same code; neither slice waits for the other
