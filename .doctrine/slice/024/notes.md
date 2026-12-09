# SL-024 notes

## Where the evidence lives

The research round is with the card it serves: `.doctrine/backlog/idea/021/notes.md`
holds the river and `src/` reading (2026-12-08), the four sketch probes, the four
amendments binding on the design, and the v0 prototype's log. The four premises
the design loads from earlier rounds, cited rather than re-derived:

- DEC-224 — an item gives way to the lowest lower edge among placed bars that
  hold it and reach past its first painted row (SL-021).
- `box-minus` / `cut-box` with DEC-229 — a tile's shadow is cut by every placed
  bar (SL-023).
- The 2026-12-04 rendering prototype on IDE-001: the plan must publish container
  geometry; chrome lifecycle needs a stable container id; River can report an
  interaction with chrome.
- `t/fixtures/pointer.lisp` — the virtual pointer that already injects a button
  against headless River, proven by `virtual-pointer-reaches-the-wm`
  (`t/pointer-headless.lisp:46`). The strip witness reuses it rather than
  inventing an injection route.

## What the review settled

RV-105, four passes, ten findings: eight verified, F-1 and F-9 withdrawn.

The two withdrawn findings are the instructive pair. F-1 aimed at a revision
that no longer existed (the style-colour request landed while the pass was
reading). F-9 asserted that the headless harness cannot originate a
`shell_surface_interaction`; it can, because the harness injects a button and
River does the hit test and the emit. The raiser's error there was search
scope — `t/chrome-headless.lisp` and `vendor/` were grepped for pointer
machinery, `t/fixtures/pointer.lisp` was not. Before claiming a capability is
absent, grep the whole test tree for the fixture that provides it.

The findings that survived changed the design in ways worth remembering: the
press is one automated case (not a case plus a demonstration); River's
interaction slot is latched and last-wins, so the WM records the latest named
surface per seat and no layer of ours is a queue; the overlap oracle takes an
oracle-local rule set so accordion does not widen four other suites; the strip's
committed region is checked against its placed box before the press, so a failed
witness separates region from routing.

## Further review passes

A fifth pass was not run, and none is needed before implementation, for this
reason: every finding on RV-105 is terminal, every concrete reference in the
design resolves in the tree (28 backticked names checked mechanically), and what
remains uncertain is not a design question but an execution one. Each of the
following is already a criterion in the plan rather than an open premise, so a
further prose pass would re-read the design without new evidence:

1. Whether an injected press actually reaches a shell surface's committed region
   on this River build. Written as the Headless River case, not yet run.
2. Give-way at a flush edge and at rounded corners, where a bar's lower edge
   touches an item's first painted row. Pinned as the touching case in DEC-233's
   terms; unexercised until the fill oracle sees accordion.
3. Three-state colour resolution for non-tab bars, including a folded strip
   being inactive and a maximised title being the active window's.
4. The compact-height clamp, particularly accordion inside accordion, where the
   fallback drops bars rather than painting half-strips.
5. Two strip events inside one manage sequence, and a touch event that carries no
   pointer position or button.

If implementation falsifies one of these, the answer is a design revision on
that point, not a broader pass: each is bounded by a decision already accepted.
