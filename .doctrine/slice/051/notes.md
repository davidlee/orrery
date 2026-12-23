# SL-051 notes

## Harvest

fresh-as-of: design stage `inquiring`, run dr-01a2a251 revision 18, 2026-12-23
(on top of pytwslrs).

### Produced

- Research (runtime, gitignored): `.doctrine/slice/051/research/research.md`
  and `research/raw/` (governance, containment code, WM state, two slot audits,
  request-site audit). Includes three SBCL probes and the critic's falsifying
  counterexample to a package-trusted renderer.
- Decisions, settled in the adversarial inquiry (designer orrery.82, critic
  orrery.81, postal rally 4477772c):
  - DEC-441 boundary: atomicity is an unwind rule inside every stopping
    handler; savepoints per DEFCOMMAND and same-thread CALL-IN-WM; preludes
    commit first (inq-1).
  - DEC-442 condition rule: containment units stop SERIOUS-CONDITION; judging
    and preview handlers keep narrower types; command-side plan evaluation
    propagates (inq-5).
  - DEC-443 mechanism: image owned slots on entry, restore in place,
    interrupt-safe, fatal poison path, slot-coverage check (inq-2).
  - DEC-444 primitive: L1 CALL-CONTAINED + L2 CALL-UNIT; report once after
    restore from safe data; error-log API kept + REPORT/KIND; nesting-aware
    settle actions; permanent poison (inq-6).
  - DEC-445 image content: classed by meaning, E1–E7 exclusion reasons; live
    *STYLE* and keymap edits owned; input-consuming units converge on failure
    (inq-3).
  - DEC-446 effects: void requests, posts and stop/exit latches deferred to
    the outermost commit; SPAWN immediate; drag send dispositions (owed
    op_end). Amended 2026-12-23: explicit effect disposition, not a warning
    (inq-4).
  - DEC-447 manage steps: no new step containment; per-item for arranged
    cells, folded plans, chrome (inq-7).
- Memory: `mem.fact.sbcl.condition-printing-runs-user-code`.

### Open

- inq-8 (chrome, IMP-040): **contested, designer's turn** (rally 4477772c,
  round 10/20, critic message 6a1fa0d4). Designer proposed (round 9):
  pop-then-destroy per surface/strip; each destroy and each release
  contained; at-most-once kept; no retry; raise list per operation; RSK-006
  mitigated for create-chrome's cleanup. Critic contests items 1–3 on the
  slice's verification intent ("the failing one is still listed") and
  objective 3; its alternative: move a closed window's live strips from
  WM-CHROME onto WM-UNMAPPED before touching handles; iterate a fixed
  snapshot of candidates, one containment unit per surface; remove only on
  normal return; a failed surface keeps its remaining handles for the next
  render or teardown (no retry in the same pass); RELEASING stays
  at-most-once for primitive handles; destroy-chrome-surface holds the current
  buffer in its slot until FREE-BUFFER returns (as FREE-RETIRED does,
  chrome.lisp:180-185); keep per-surface dependency order (role/viewport,
  surface, buffers) and do not continue a surface's releases after one fails.
  Precedent: RSK-006's own suggested repair; t/chrome-applier.lisp:980-1015.
  Critic agrees: raise list per operation; reap's window destroys out of
  scope; RSK-006 stays open, no create/draw repair claim. Designer's
  inclination (unverified): accept — the slice text is literal.
- inq-9 (governance / ADR), inq-10 (tests): not started.
- To offer the user at acceptance: a follow-up backlog item for manage-step
  containment (DEC-447, option C); the residual DEC-447 names goes in the
  acceptance brief.
- DEC-446 item 5's original effect-failed *warning* is superseded by its
  amendment.

### Learned

- Slice text corrections (for reconcile): the ISS-009 retry loop is in
  `t/fixtures/config-homes/overflow/orrery/init.lisp:21-27`, not
  `t/session-script.lisp`; `raise-operations` is pure at
  `src/model/chrome.lisp:1430`.
- Design-run mechanics: `needs` can only reference nodes that already exist
  (declare nodes first, then needs); facet `consequences` takes a list.
