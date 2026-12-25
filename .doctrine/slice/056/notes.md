# SL-056 notes

## Harvest

fresh-as-of: design locked at run revision 73, review pass RV-310 conducted; plan written; head bb4fb819e (2026-12-26)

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
  read in design.md. **Owed by the reviewer: `review verify` on each**, F-1
  (a blocker) above all, since slice close refuses an unverified blocker.
- Locked at revision 73 on the user's words "accept the design, lock it and
  /plan".
- Every function the design names was found in the tree. Baseline at
  bb4fb819e: `nix develop -c just gate` green (33395 and 488 checks, lint 0
  warnings). Outside `nix develop` the gate fails at `just test`.
- The live config wraps `frame-colours` with three arguments, and promotion
  runs that config: the name and arguments must stay until PHASE-08.
