# CHR-039: Author the chrome tech spec under SPEC-001 (pads coverage map gap 3)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the pads coverage map (gap 3). A component tech spec, child of
SPEC-001, for chrome: `src/model/chrome.lisp`, `src/wm/chrome.lisp`,
`src/model/style.lisp`, paint. About 2,000 lines unspecified. Lower priority
than CHR-037 and CHR-038. Takes the dim's mechanism (DEC-288; single-pixel
buffer, viewporter) and IMP-154. Drafting sources: SL-005, SL-021, SL-030
§ The dim.

## Survey (2026-12-26), before drafting

From line counts, searches and the specs' anchors and mentions. The code was not read.

**The surface has grown** from the coverage map's 2,000 lines to about 3,050. None of
these files is anchored by a spec:

| file | lines | holds |
|---|---|---|
| `src/model/chrome.lisp` | 1,498 | desired chrome from a plan, chrome keys, the reconcile |
| `src/model/style.lisp` | 685 | the style value and its slots |
| `src/model/icon.lisp` | 70 | icons (check that it belongs here) |
| `src/wm/chrome.lisp` | 452 | the applier: surfaces, draw, move, destroy |
| `src/wm/paint.lisp` | 118 | the painter: picture steps to pixels, with cairo |
| `src/foreign/cairo.lisp`, `shm.lisp` | 224 | bindings the painter and buffers use |

**What other specs already say or hand over.** Cite these; do not restate them.

- SPEC-001: chrome's place in manage and render, and failure containment (§ around the
  containment table; RSK-006).
- SPEC-002: `desired-chrome` as the one entry point, and the chrome key (DEC-042,
  DEC-088). The chrome spec probably takes this over; SPEC-002 then cites it.
- SPEC-003 § the pad: the dim (DEC-288) names CHR-039 as the home of its mechanism.
- SPEC-005: names chrome (CHR-039) as the owner of the style kind's contract, and
  owns the facade's style readers (DEC-293), `:classified` and the registration side.
- PRD-002: chrome item, origin, picture, live and desired chrome are defined, marked †.

**Decisions to start from:** DEC-041 to DEC-043, DEC-048, DEC-077, DEC-088, DEC-288,
DEC-293, DEC-346, DEC-492, DEC-498. SL-005, SL-021 and SL-030 came first; later slices
changed bars, minimised children, embeds, press regions (CHR-036) and motion.

**Boundary questions to settle first**

- Style: does the chrome spec own its value and slots, with SPEC-005 keeping only the
  extension-kind view? SPEC-005 says so today.
- `src/model/icon.lisp`: chrome, or something wider?
- Press regions and hit-testing: chrome here, or input (SPEC-006, DEC-376)?

**Open items it should mark as intended work:** IMP-154, IMP-219, IMP-118, IDE-025, RSK-006.

**In flight:** SL-039 (workspace `.worktrees/sl-039`) changes `plan.lisp`,
`animation.lisp`, `rule.lisp` and `packages.lisp`, but none of the files above. Check
whether it has landed before stating anything about plans or motion.

## Drafted (2026-12-26): SPEC-010, for review

The user settled the three boundary questions ("yes" to each):

- **Style**: SPEC-010 owns the value, its checks, fallbacks and merging. SPEC-002 keeps
  what slots do to geometry, SPEC-003 the order of the layers, SPEC-005 config's view.
- **Press regions**: SPEC-010 owns the regions and finding the one pressed. SPEC-006 owns
  whether it still holds and what the press does.
- **Icons**: `src/model/icon.lisp` belongs to SPEC-010.

Requirements REQ-084 to REQ-091. Faults found in the code and docs are in CHR-061. SL-039
had not landed, so plans are described as on `main`.

**Left, once the spec is accepted:** edits to the neighbours, under one revision.

- SPEC-001: cite SPEC-010 in § Render sequence. It says the selection outline is drawn
  only by the tiles tier; `tier-chrome` gives it to the tier that holds the focus, a
  float's included.
- SPEC-002 § Source boundaries: `desired-chrome` is not the entry point; the key moves here.
- SPEC-003 § The dim, SPEC-005 (kinds table, § Style): cite SPEC-010 in place of CHR-039,
  and drop what it now states.
- SPEC-006 § Presses on bars: the check that a region still holds; an interaction edge.
- PRD-002: a picture has four kinds of step, not only fill and text.
