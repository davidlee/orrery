# CHR-037: Author the contexts and display tech spec under SPEC-001 (pads coverage map gap 1)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the pads coverage map (`.doctrine/state/pads-coverage-map.md`, gap 1;
user rulings 2026-12-15, OQ-A to OQ-C). A component tech spec, child of
SPEC-001, descending from PRD-001: contexts and the display, with pads as one
role, not a pads-only spec.

Sections: the context entity and its roles (sequence, pinned, pads; DEC-252);
the display, tiers and ownership (moved from SPEC-001 § Shown cells, which
keeps a pointer); focus across tiers (active cell, DEC-261, departures
DEC-263 and DEC-284, summon DEC-283); pads (DEC-279 to DEC-289); window
claims (generic admission primitive; SPEC-001 § Manage sequence gets a
one-line pointer); the dim's rule (cite DEC-288; mechanism belongs to
CHR-039).

Anchors: `src/wm/context.lisp`, `src/model/display.lisp`,
`src/wm/claims.lisp`, `src/commands/pads.lisp` (rule: a mixed command file
is cited, a component's own command file is anchored), perhaps
`src/wm/workspaces.lisp`. Cite `seat.lisp` and `with-overlay-focus`.

Open questions to carry: IMP-004 (multi-output pads), QUE-016, IMP-155 (pin
commands once promoted). Drafting sources: SL-030, SL-029, SL-025 designs.
Authored in session with the user; no slice.

## Progress (2026-12-15)

Drafted as **SPEC-003** "Contexts and the display" (component, parent
SPEC-001, descends_from PRD-001, uses SPEC-002). Requirements REQ-048 to
REQ-053 (FR-001..FR-005, NF-001), pending. Anchors: context.lisp,
display.lisp, claims.lisp, workspaces.lisp, commands/pads.lisp. SPEC-001
§ Shown cells reduced to a pointer; adoption step names claims; overview
names SPEC-003. Focus split recorded on IMP-034 (user, 2026-12-15).

Drafted from three pi digests (decisions, designs SL-010/018/025/029/030,
code), kept under `.doctrine/state/chr037/`. A pi fidelity check raised 13
defects (wrong/imprecise code claims); all verified on the code and fixed.

Drift found, not fixed: DEC-289 says the four pad commands take a typed
NAME; `hide-pad` takes none (`src/commands/pads.lisp:193`).

Open: user review of SPEC-003; then resolve this item.
