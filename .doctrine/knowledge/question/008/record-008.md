# QUE-008: Keep, delete or test chrome-key-edge?

`chrome-key-edge` (src/model/chrome.lisp, a chrome-key reader added in
SL-007 PHASE-09) has no caller. SL-007's design inquiry (inq-12) accepted
that. The PHASE-11 mutation probe found its mutant survives both suites.

Options:
- (a) Keep it, as accepted (inq-12).
- (b) Delete it at reconcile. This departs from the locked design and from
  DEC-042's key-reader wording; less code.
- (c) Add a direct reader test. That test pins shape, not behaviour.

The PHASE-11 charter recommends (a) or (b); the seat leans to (b). The user
decides; `/audit SL-007` carries it. Evidence: SL-007 notes.md → Autonomy
log (PHASE-11) and the PHASE-11 results.
