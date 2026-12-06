# Notes SL-011: Control socket and orrery CLI: commands and picker queries over JSON lines

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · design (reviewing, run revision 41) · 09d433bb

### Produced
- SL-011 scope (`slice-011.md`, rewritten against the decisions); research round 1 (`research/research.md`, gitignored; raw threads in `research/raw/`).
- `design.md`: twelve sections, materialised at run revision 41; 20 design-target selectors.
- Decisions: DEC-109, DEC-110, DEC-111, DEC-112, DEC-117, DEC-118, DEC-119, DEC-121 (110, 112, 119, 121 carry dated amendments from the Codex pre-pass and RV-047).
- ASM-003 (accept wake-up at shutdown). IMP-065 (focus-window by id, deferred). RSK-007 annotated (socket under lock).
- RV-047: design review, four rounds; all eight findings answered `fix-now`.
- QUE-002 answered (originates); IMP-056, IMP-060 started.

### Learned
- mem.fact.orrery.layer-shell-startup-race (from the IMP-062 live check, same session).
- A design run orders `design.md` by section id; reorder by editing the file with its markers, then `doctrine design adopt` (candidate memory, not yet recorded).
- From RV-047, recorded in `design.md` only: a defun inside a lock form needs a top-level ftype declaim (F-4); socat's -t does not bound connect and 0/inf/1e309 mean no limit (F-3); sb-posix ctime is whole seconds (F-1).

### Open
- RV-047: F-1 (blocker) and F-3 answered, awaiting the raiser's verification; the pass is STALE against revision 41.
- User acts outstanding: section review (12 sections), `review-disposed`, `design-accepted`.
- Runbook step `review.passes` outstanding.
- ASM-003 untested until the first server phase.
- Governance revisions for reconcile: `design.md` § Governance changes for reconcile.
- Unanswered offer to the user: have `scripts/session` remove a stale socket (declined by default; see DEC-121 fourth-round amendment).
