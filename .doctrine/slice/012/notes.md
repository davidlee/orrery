# Notes SL-012: Pointer: click to focus, super+drag resize and swap, button bindings in keymaps

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-06 · design/inquiring rev 14 · 66ef1d2416bd

### Produced

DEC-113, DEC-114, DEC-115, DEC-116 (inq-1, inq-2, inq-6, inq-7); IMP-064;
research/research.md.

### Learned

River's WM protocol has no axis bindings (IMP-064 body cites river source).

### Open

inq-3, inq-4, inq-5, inq-8 (see § Proposals pending the user).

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

## Proposals pending the user (2026-12-06)

Drafted for inq-3/4/5/8 and NOT yet accepted: the user interrupted before
answering. Present them again; don't treat them as decided.

- inq-3 drag session: a per-seat `drag` slot holding kind, cell, window,
  start tree, start plan, start point, edges and the last-written tree.
  Started by bindable commands `drag-resize` / `drag-swap`, which run in manage
  (the mailbox drains first, ✓ wm.lisp:203). They read a new seat
  pointer-position slot (fed by pointer_position), hit-test a fresh plan
  (DEC-032), then send op_start_pointer. No window, or a drag already running:
  nothing. op_delta (cumulative) posts; when the cell tree is still `eq` to
  the last-written one, edit-tree := f(start tree, dx, dy); otherwise op_end and
  drop the drag. op_release: finish (swap: hit-test the drop point), op_end,
  clear. Alternative offered: model it as a keymap mode with :release exit
  (fits poorly).
- inq-4 resize: the start point's quadrant of the window picks one
  horizontal and one vertical edge; fall back to the opposite edge when no
  container has it; each edge follows the pointer. Convert pixels to a fraction:
  a zero-delta `climb-answer :move-edge` on the start tree finds the owning
  container, and the start plan's container-entry gives its rect (container
  entries are valid within one plan only). Alternatives: no fallback; always
  bottom-right.
- inq-5 swap: `tree-swap-windows` (each takes the other's place and weight;
  re-express sibling `tree-swap` on it). Drop on no window, a gap or itself:
  nothing. Key twin `swap-last` (focused window with previous-window, focus
  stays on the moved window). Key options asked: Super+Shift+Tab /
  Super+Shift+grave / none. The marked-window variant waits for IDE-002.
- inq-8 defaults: Super+MouseLeft drag-swap and Super+MouseRight drag-resize
  (recommended), or the reverse; amend DEC-011; add a POL-002 perturbation row.
- Verified: plan rects and pointer_position are both global logical coords
  (wm-area includes the output's x/y; :position → river-node-v1-set-position).
