# SL-051 notes

## Harvest

fresh-as-of: design stage `inquiring`, run dr-01a2a251 revision 23, 2026-12-23.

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

- inq-8 (ch### Open

- Inquiry complete: inq-8..10 settled in rally 67919c5c (closed) as DEC-448
  (chrome retains on failure), DEC-449 (new ADR "A command is a transaction
  over WM state", accepted by the user by name; revisions at reconcile),
  DEC-450 (verification: fault injection by independent behaviour, targeted
  rows, unit-level same-sequence overflow).
- Proportionality review (user, 2026-12-23): cuts S1-S5 taken, critic agreed
  with three qualifications. Recorded as dated amendments, with retitles, to
  DEC-441/443/444/445/446/450: no nested savepoints; river input thunks
  contained but not atomic, except an atomic drop with END-DRAG in an
  unconditional cleanup; failed restore ends the WM thread, with a local abort
  status at MANAGE's cleanup so the saver never sees a partly restored state;
  bounded printing for reports; no drag debt slot or socket effect
  disposition, a failed op_start sends a best-effort op_end. Residuals: a
  failed op_end send can strand the pointer; config that catches an inner
  failure keeps its partial edit.
- Slice scope updated against the decisions (inquire.scope discharged).
- Next: the user's `sufficiency-accepted`, then drafting (designer alone),
  including the ADR (`doctrine adr new`, proposed). Review: new rally,
  referee doctrine-rv.
- To offer the user at acceptance: a follow-up backlog item for manage-step
  containment (DEC-447 option C); the residuals above and DEC-447's go in the
  acceptance brief; two acts, design and ADR, each by name.

text corrections (for reconcile): the ISS-009 retry loop is in
  `t/fixtures/config-homes/overflow/orrery/init.lisp:21-27`, not
  `t/session-script.lisp`; `raise-operations` is pure at
  `src/model/chrome.lisp:1430`.
- Design-run mechanics: `needs` can only reference nodes that already exist
  (declare nodes first, then needs); facet `consequences` takes a list.
