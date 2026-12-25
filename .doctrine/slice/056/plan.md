# Implementation Plan SL-056: Classifications: classifiers as a kind, derived each manage sequence, with style keyed on a classification

Prose companion to `plan.toml`. Narrative only — no queried data lives here
(the storage rule); the phase list, criteria, verification, and links are
authored in the TOML. Use this for the plan's rationale and sequencing.
<!-- Reference forms: `lib:reference/glossary.md` § reference forms. -->

## Overview

Two independent halves meet at the derive step. The model half turns given
classifications into colours; the WM half finds the classifications.

```text
01 style setting ─▶ 02 plan slots ─▶ 03 chrome ─┐
 │                                              ├─▶ 05 derive step
 └─▶ 04 classifier kind ────────────────────────┘        │
                                                         ▼
     08 after promotion ◀─ 07 docs, evidence, rehearsal ◀─ 06 queries and feed
```

## Sequencing & Rationale

- **Model before WM.** 01 to 03 are pure and carry most of the cases:
  merging, rising, embeds, fallbacks. Hand-made classifications drive them, so
  a colour fault is found without a WM in the test.
- **04 is its own phase.** It is the only code that runs user functions. Its
  guard and budget are tested on opaque windows before any manage sequence
  depends on them. It needs 01 only for the shared facade test and could run
  beside 02 and 03; serial is the default, since both sides edit
  `src/packages.lisp`.
- **05 is small on purpose.** It is where a mistake reaches every manage
  sequence: one call, one slot, one hand-off to the plan inputs.
- **06 is not split.** An existing test holds the feed's window fields to the
  `windows` query's, so either half alone is red.
- **07 rehearses the config.** The migrated config can be checked against the
  new build before promotion, so 08 installs something already seen to load.
- **07 and 08 are split by the user's promotion**, as in SL-053.

## Keeping main promotable

Promotion runs the live config against the candidate, and that config wraps the
model's internal `frame-colours` with a function of three arguments. Until 08,
the name, the arguments and the calls must stay. The wrap answers in the
frame's place, so it still colours a blocked window's inactive bar and tab, and
a classified pair would win over it.

The facade gains names while the old config is live. Checked on 2026-12-26: the
config defines `attribute`, `classified`, `project-of`, `agent-state`,
`blocked-p` and the query `classified-windows`; none is a name this slice
exports.

## Risks and what answers them

| risk | answer |
|---|---|
| `classifiers.lisp` loads before the clock it defaults to, and a cold build may warn | 04 declaims it as `scope.lisp` does; the lint of every phase |
| each `style-with` runs `make-style` over the whole style, the `:classified` list included, once per changed subject per plan | few subjects match at once; if the live figures say otherwise, profile before caching. The classifiers' `worst-ms` does not measure this |
| every WM test now runs the derive step | the registry is empty by default; tests that register one restore it with `with-saved-global` |
| the feed files changed in the same week (IMP-244, IMP-245, IMP-247) | re-read them at 06's phase sheet |
| another slice (SL-055) shares the working copy | commit by explicit path |

## Notes

- RV-310 routes every finding `review`: no criterion is owed to a probe, a
  control or a demonstration. Its blocker, F-1 (event and query parity), is
  answered but not yet verified by the reviewer. Slice close refuses an
  unverified blocker, so the reviewer must verify RV-310 before `/close`.
- Two tests are placed or named otherwise than in design sec-8: the 33-key
  test is in the query phase, since "served" is its claim; and "not called in
  the next sequence" is a test of its own, since only the derive step can show
  it.
- Specs change at reconcile, not here (design sec-8, Left for reconcile).
