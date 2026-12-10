# Review RV-114 — code-review of SL-024

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Review the complete SL-024 implementation from the parent of 67dc2a2f through
the promoted b8069f21. The scope includes published geometry and rule traits,
accordion sizing, bar and ring chrome, camera and zoom, restart compatibility,
and folded strip input and surface lifetime. Include tests and callers on the
changed seams.

Three independent passes examine reuse and refactoring, architectural
responsibility and contracts, and boundary behaviour and correctness. Verify
each proposed finding against the implementation and exercised cases.
RV-113 records specification conformance and the user has confirmed the
desktop appearance on the promoted revision.

## Synthesis

**Overall** — acceptable after six verified repairs.

**Synopsis** — Three independent Pi passes covered reuse, contracts, and
correctness. The two major defects reproduced on b8069f21. Titled windows
could retain a bar above fullscreen, and accordion strips could exchange
pixels when the parent gave them a fractional origin. The repairs limit title
publication to maximised windows and allocate equal bands from one snapped tile.

The other repairs handle an empty accordion call, share displayed frame bounds
across ring paint, navigation and swap-drag hit testing, use the published
active child for tab faces, and complete the curated user rule facade. A
baseline-to-repair probe checked the swap hits, the projected tab face and the
two public rule contracts. The existing focused and folded tab/accordion
captures remained pixel-identical in headless River.

The public reserve callback continues to use stored rule parameters. The
evaluator's style-derived parameters belong to the layout invocation. Existing
focus face priorities and the minimum usable accordion height remain the
contracts exercised by the fixtures. Folded-container directional navigation
is tracked in RV-113 F-9. The related floating overlap defect is tracked and
verified in ISS-032.

The first source and fixture repairs are present in e316cf1a. The candidate
916daca8 includes the public-export fixture update, the frame traversal cleanup,
and the ISS-032 repair, on top of 7b7c90e2.

**Verification** — The final candidate passed `just gate` with 12,528
checks and zero lint warnings, `just integration` with 1,094 checks, and
`just perturb` with both suites green in a serial run. The perturbation
reported runtime advisories of 5.6 s against 5 s for unit tests and 85.4 s
against 75 s for integration.

**Haiku**

Whole strips share their seams
Each frame follows its window
Full screen clears the bars
