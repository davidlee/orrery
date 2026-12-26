# Review RV-312 — reconciliation of SL-055

Adversarial-review ledger. Structured findings live in the sister
ledger toml; this prose companion carries the reviewer's framing.

## Brief

Conformance audit of SL-055, a prototype run that shipped. The surface is the
picker plugin on `main`, including IMP-249, which builds on it. Lines of attack:

- A reply never shows for a row, or an open, that the user has left.
- The picker deletes the images it made, all of them, and never a source's own.
- A preview is rerun only when the request asks for `refresh`.
- The request and reply match what the README promises.
- The preview holds in every mode of the rows kind.
- The slice's documents tell the truth about what shipped.

## Synthesis

The design's contract is what shipped, and its guards hold. In a private
headless session with noctalia: a slow row's reply was dropped after moving on;
closing at eight moments, 0.15 to 0.8 s after moving to a capture, left no
file; a source's own image survived; a request without `refresh` reran nothing
in 6 s.

The audit fixed three small things: the pane went blank during a Delete (F-1),
a rows `"preview": true` was silently ignored (F-2), and a comment misplaced
the preview's decisions (F-3).

The gate and the default-perturbation run (POL-002) are green with those fixes.

**How it fits.** A rows request names a `preview` command. When the selection
rests for 120 ms, `requestPreview` in `pick.luau` runs it with the row's id;
`Rows.previewReply` checks the answer; a capture goes through the `preview`
helper. A ticket and an open count decide whether each reply still matters.

**Standing risk.** Those guards are proved only by hand (F-4, IMP-253). Anyone
changing `requestPreview` before then should repeat the trial.

**Accepted.** A failed refresh clears the pane (F-8). Conformance cannot be
computed for a prototype run (F-7). No tech spec covers the plugins; IMP-234
owns that, chosen by the user in SL-050's reconcile.

## Reconciliation Brief

### Per-slice (direct edit)

- F-5, slice-055.md: say that the user approved promotion and that it shipped at
  `d23d34f2`; drop promotion and live config reload from the non-goals.
- F-5, design.md: append what changed: windows matched by `zmx/session` through
  the config's `zmx-preview-target`; the fixed 800 px viewport; Ctrl+T (IMP-249).
- F-6: remove `zmx-preview` and `open-zmx-preview` from the slice folder, and
  point the notes at the config's copy.

### Knowledge (dated amendment to the record's body)

- F-5, DEC-473: it says promotion awaits the user's review. The user confirmed
  the preview live on 2026-12-24, and chose the screenshot as default on
  2026-12-26 (QUE-017).

### Governance/spec (REV)

- None. IMP-234 carries the missing spec.

## Reconciliation Outcome

The user agreed to the edits on 2026-12-26.

### Direct edits applied

- slice-055.md: promotion and live config reload dropped from the non-goals; an
  Outcome section added (F-5).
- design.md: "As shipped" added (F-5).
- `zmx-preview` and `open-zmx-preview` removed from the slice folder; notes.md
  names the live copy (F-6).
- DEC-473: dated amendment (F-5).

### REVs completed

- None needed.

### Fixed, followed up or tolerated

- F-1, F-2, F-3: fixed at `27e33d4a`.
- F-4: IMP-253.
- F-7, F-8: tolerated, with the rationale in each disposition.
