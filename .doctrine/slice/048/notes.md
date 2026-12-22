# Notes: persistent context extension attributes

## Review passes

2026-12-22 — Pi pre-design research, two independent read-only threads.

- Confinement probe (`read`): 2 requests, $0.00085, complete. The checkout and
  rg/doctrine were visible; personal config was unavailable to Pi.
- Governance (`research`, session `8fff97f14f46955ce5316c2b049a3bff`):
  10 requests, $0.02264, stopped at 67k context; continuation 1 request,
  $0.00916, complete. Raw report `research/raw/governance.md`.
- Code map (`research`, session `7d265646917e93da0bdd3d2cda38c577`):
  9 requests, $0.02274, stopped at 66k context; continuation 1 request,
  $0.00994, complete. Raw report `research/raw/code.md`.
- Both reports informed `research/research.md`. The code report gave several
  inaccurate source line anchors (notably encode-context, build-saved-context,
  change-events and context-facts-equal-p); the orchestrator corrected those
  in the curated document, traced the omitted manage/saver dispatch path,
  and read personal config directly. This confirmed setup is on demand and
  exposed direct Lisp call validation and potential setup refusal as design
  questions. No code or config edits and no runtime verification.

2026-12-22 — RV-280 design review concluded after an independent reviewer
verified every finding against the materialised draft. The user accepted the
dispositions. No further design pass is needed on the current scope: the
review covered the shared validation boundary, context-reader ownership and
thread discipline, canonical restore/no-op behaviour, fresh-process restart
test feasibility and the separate window-facade follow-up. The implementation
plan must retain the corresponding executable witnesses (DEC-420).
