# REV REV-060 — reconcile SL-052

Revision — a pending revise-intent against authored governance/spec
truth. The structured `[[change]]` payload lives in the sister `revision-NNN.toml`;
this prose companion carries the rationale and the free-text before/after excerpts
for prose-body section edits.

## Rationale

SL-052 let `spawn` tag the window it starts. To do so it made a window claim's box
optional, gave claims attributes and an activation token, made some new windows wait
hidden for that token, and let a command name a window by attribute. The specs and
requirements below still describe claims that always float and match at adoption
only, and windows named by `@id` alone.

## Reconcile narrative

Source: RV-301 (SL-052 audit), § Reconciliation Brief. The user agreed to the
drafts on 2026-12-25 ("yes").

- [RV-301 F-1] SPEC-003: § Window claims rewritten for the optional box, attributes,
  tokens, waiting windows and settlement on placement (DEC-451, DEC-453, DEC-458). A
  waiting window is an orphan and keeps its minimise request. `claims.lisp` also
  writes `wm-holds` and `wm-activations`. The concern about bypassing placement
  holds only for a claim with a box.
- [RV-301 F-1] REQ-052: title, statement and criteria to match. Three criteria added.
- [RV-301 F-1] SPEC-001: the waiting windows in manage step 2; the wait's one-shot
  timer as the second self-wake; the optional activation extension and `spawn`'s
  claim (DEC-452, DEC-455); the `KEY=VALUE` designator (DEC-456).
- [RV-301 F-1] SPEC-004: a waiting window is in the snapshot and not in the file; an
  install drops waits and activations.
- [RV-301 F-2] REQ-020: a criterion for targeting a window by attribute.
- [RV-301 F-1] PRD-002: "designator" gains `KEY=VALUE`, for windows.

Not by REV: SPEC-005's facade list, by its own rule [F-1]; dated notes on DEC-287,
DEC-178, DEC-100, DEC-336 and IMP-084 [F-2].
