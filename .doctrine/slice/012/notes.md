# Notes SL-012: Pointer: click to focus, super+drag resize and swap, button bindings in keymaps

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · design/drafting rev 39

### Produced

DEC-113, DEC-114, DEC-115, DEC-116, DEC-120, DEC-122, DEC-123, DEC-124,
DEC-125..DEC-134 (inq-1..19; inq-16 adopted DEC-128);
IMP-064, IMP-066, IMP-067, IMP-068, ISS-012; research/research.md; slice-012.md
scope updated to the decisions.

### Learned

River's WM protocol has no axis bindings (IMP-064 body cites river source).
DEC-024 keeps tree-swap's weight-travels semantics; the place-and-weight swap
is a separate edit. river sends op_release only when a button release
leaves none held. The pointer reads the stored plan, an exception to DEC-032. During a pointer op river hands the WM the cursor
(IMP-066).

### Open

Drafting: sec-overview, sec-governance, sec-drag declared (rev 39, not yet
materialised). Remaining sections, code-impact selectors, materialise,
drafting-ready. See § Drafting state.

## Design triage (2026-12-06, exploring)

Design run `dr-01a249a2-8a84-7092-943b-9683dd75d7f9`. The map:
`doctrine design tree SL-012`. Evidence: `research/research.md` (load-bear its
✓ rows only).

### Constraining governance

- ADR-002 / DEC-009: pointer events post to the mailbox; the work runs in the
  following manage sequence, where `op_start_pointer`/`op_end` are legal.
- ADR-003: designators, the drag session and the edits are pure L1; adapters
  are thin.
- ADR-004 / ADR-005: drag resize edits params on the current cell's tree
  value; no stored pixel geometry.
- DEC-003, DEC-006, DEC-012: one binding identity, one reconcile step, one
  designator syntax. Buttons extend all three; none gains a twin.
- DEC-023, DEC-028, DEC-032: lineage edits; edge climb with delta as a fraction
  of the moving container's extent; fresh plans for geometry reads.
- DEC-008 / DEC-095 / DEC-104: per-seat MRU focus via `focus-window`.
- DEC-020: an absent window changes nothing.
- CON-001: swap needs a key command.
- POL-001, POL-002, STD-001..003.

### Open questions (inquiries)

- inq-1 button designator: syntax, names, identity; room for wheel names
  (IMP-064).
- inq-2 one binding table for keys and buttons: creation dispatches on type.
- inq-3 drag session: state, lifecycle, start command, grab identity, abort.
- inq-4 resize mapping: which edges, pixel delta to fraction.
- inq-5 swap across containers: the edit, the drop hit test, the key command.
- inq-6 click to focus: which interactions focus, and in which cell.
- inq-7 cursor theme: where it is set and when it is sent.
- inq-8 default bindings and DEC-011's count.

### Risks and assumptions

- Assumption: river sends `pointer_position` before the pressed binding's
  manage sequence, so the position is known at drag start (XML: sent in every
  manage sequence when changed). Check in the headless test.
- Risk: vendored cl-wayland-client may mis-marshal a new message (3aee1b6
  precedent).
- Risk: resize at op_delta rate can outpace client redraws (IMP-054 lockstep);
  accepted unless live testing shows it matters.

### Revision candidates

DEC-017 (amend), DEC-012 (button names), DEC-003 (key-or-button identity),
DEC-006 (note), DEC-011 (defaults), PRD-001 §6 at reconcile.

## Inquiry outcome (2026-12-06)

All questions settled with the user; see the harvest ids. inq-9 (drag
rendering) was raised by the user; inq-10..13 came from a source review the
user pasted (drag origin, invalidation, pointer target, focus parity).
A second source review gave inq-14..17 (session lock, style change,
hit tie-break, click during a switch); a third gave inq-18..19 (stale plan
at grab, grab during lock). ISS-007 is now in scope (DEC-129). Tab-bar click and wheel: IMP-067,
IMP-068 (user, at sufficiency). Sufficiency accepted at rev 28. Notes for drafting:

- DEC-125's swap-last key (Super+Shift+Tab) is provisional: the user will try
  it live; Super+Alt+Tab and Super+Shift+grave are the fallbacks. DEC-125's
  slug symlink still reads "superalttab" (created before the correction).
- The swap outline colours are hardcoded placeholders (DEC-122).
- Verified: plan rects and pointer_position are both global logical coords
  (wm-area includes the output's x/y; :position → river-node-v1-set-position).

## Drafting state (2026-12-06, rev 39)

- Declared: sec-overview, sec-governance, sec-drag (the foundation). A source
  review of rev 38 led to: the `:ending` drag slot (no start in the sequence
  that sent op_end; river's one request slot), settle-drags placed after every
  manage-time tree writer and just before arrange, mailbox wording limited to
  the new adapters. User asked for the fixes, then handover; the user has not
  yet confirmed the revised foundation, nor the `*press*` choice below.
- Choice made while drafting, to put to the user: DEC-126's "records its
  button on the seat" is drafted as a special `*press*` bound by run-target
  beside `*seat*` (nothing to clear afterwards).
- Remaining sections, in reading order after sec-drag: buttons and bindings
  (DEC-113/114), click focus and take-focus (DEC-115/129/132), the pointer
  target (DEC-128/133: plan area slot, plan-current-p, rendered-cell, hit-tile),
  drag resize (DEC-123), drag swap and outlines (DEC-124/122, swap-last), cursor
  theme (DEC-116), default bindings (DEC-125, DEC-011 amend, POL-002 rows),
  code impact (then `doctrine slice selector add SL-012 <path>...
  --intent design-target`), verification (incl. a headless gesture test
  through wlroots' virtual pointer, which river supports: InputManager.zig).
- Check materialise ordering: sections are stored by id; SL-011's design.md is
  in reading order.
- Implementation-surface fact sheet (file:line, signatures): quotient run
  run-20261206T071015363Z-5-2cc152fa61e1, transcript.md under
  ~/.local/state/quotient/runs/. Verify before citing.
