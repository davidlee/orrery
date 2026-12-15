# CHR-029: Author the Extension API tech spec under SPEC-001 (PRD-003 gap 3)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From PRD-003 (coverage map gap 3). A component tech spec, child of SPEC-001:
the facade's contract, the shape of each of DEC-223's six kinds (contract,
registration, defining form), the stability mark, how `*rules*` relates to
the rule kind, and the inventory of defaults (REQ-042). Folds in IMP-035
(which package is the rule-author API) and IMP-097. Authored in session with
the user; no slice.

## Progress (2026-12-15)

- SPEC-005 Extension API authored with the user (posture A: what exists, plus
  what governance has settled; each kind's IMP item amends it when it lands).
  REQ-060..062. DEC-292 (facade is the rule-author API), DEC-293 (every style
  slot reader and `style-with`), DEC-294 (rule registry and cycles separate;
  several cycles).
- Reviewed against DEC-243, IMP-130, IMP-129, IMP-127, IMP-122 and RFC-003:
  DEC-243 is the command kind's contract; IMP-130's conventions land in
  SPEC-005 and gate stable marks; the export list lives in the spec, and an
  unmarked name changes without a REV (user); REQ-060 is reached by promotion
  per PROTOTYPE.md (user). RFC-003 § 2.2's pin example brought current.
- DEC-292/293 landed in code (`2f30f8b6`): gate green (15692 checks, lint 0),
  `just perturb style` pass. IMP-035 and IMP-097 resolved.
- REQ-060 stays pending: its criteria pass, but config still reaches past the
  facade (pin/unpin; `*minimum-share*`, `*client-maximize*`).

User accepted SPEC-005 (2026-12-15). Resolved.
