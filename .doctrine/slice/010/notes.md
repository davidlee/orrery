# Notes SL-010: Contexts: named task workspaces; a window attaches to several

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-05 · design, drafting (run revision 38) · rkpysvmvkklm cf46dc6c5af5

### Produced

- Decisions: DEC-091, DEC-093, DEC-094, DEC-095, DEC-096, DEC-097, DEC-098,
  DEC-099, DEC-100, DEC-101, DEC-102, DEC-103, DEC-104.
- Backlog: IMP-049, IDE-011, IDE-012, IDE-013. Fulfils IMP-003, IMP-025.
- Scope amended (`slice-010.md`). Design sections sec-01, sec-02 drafted in
  the run, unreviewed.

### Learned

- DEC-104 amends DEC-096, DEC-097, DEC-099, DEC-101, DEC-102, DEC-103: read
  it with them.
- river: `hide` is idempotent and hides decorations; `clear_focus` exists
  (protocol XML). `send-focus` sends nothing on a nil focus today.
- `t/fixtures/requests.lisp` (`requests-sent`) is the request seam ADR-003
  said was missing.

### Open

- PRD-001 OQ-1 (IDE-013). QUE-002 (picker, pull-attach by key).
- REQ-023 timing with chrome churn: unmeasured (DEC-102).
- The name `move-window`: SL-007 retires a tree edit of that name
  (`reorder-window`); DEC-096/103 reuse it at L5. Not yet put to the user.

## Design triage (2026-12-05, exploring)

Design run `dr-01a24531-88af-7a20-b1c1-5310837b7339`. The map: `doctrine design tree SL-010`.

### Constraining governance

- ADR-005: cell matrix; a window at most once per cell; one current context,
  read through one accessor; a window in no cell stays alive.
- ADR-004 §5, §6: focus memory derived from history; the applier reads the
  stored plan only. Tension with switching: see inq-2.
- ADR-003: decisions pure in L1, L2 thin. Its revisit trigger fires here:
  "reassess the strict functional core when IMP-003 starts" (inq-11).
- PRD-001 invariants: every window reachable (a context, a scratchpad, or an
  explicit "show orphaned windows" command); no client closed unasked; one
  context current. REQ-006/007/008 acceptance; REQ-023 (switch in 50 ms p95).
- POL-001: zero warnings.
- SL-009's accepted decisions, read as inputs: DEC-084 (ids stamped by
  edit-tree), DEC-085 (one WM-owned minter, one namespace), DEC-086 (lookup
  derived, no registry), DEC-087 (mechanical container identity), DEC-088
  (bar key is the container id; a context switch destroys and creates bars).

### Evidence, not canon

- RFC-001 (open): recs. 1-3 are design inputs (child as occurrence record,
  minted context ids, the closed operation set).
- `research/research.md`: load-bear its ✓ rows only (X1 render cannot hide a
  cell it does not draw; X2 reap reaches one cell; X3 argen keeps focus order
  per cell; X4 OQ-2's governed escape hatch).

### Open questions (inquiry nodes)

- inq-1 context model and where it lives; inq-2 switching and hiding;
  inq-3 focus history scope; inq-4 memberships and the operation set;
  inq-5 OQ-2 close; inq-6 naming; inq-7 borrow; inq-8 per-occurrence state;
  inq-9 window lifecycle across cells; inq-10 commands and bindings;
  inq-11 verification and ADR-003's trigger; inq-12 coupling with SL-009 and
  SL-008, reconcile-time revisions.

### Risks

- Per-window against per-membership state sorted wrongly (ADR-005 § Negative).
  argen's instance: visibility kept on the window, so a shared window is
  hidden by another context's close.
- SL-009 is still in design (inq-4, inq-6, inq-7 open there); SL-008 and
  SL-007 change `seat-stored-history`, the selection and the test WM before
  this slice's code starts.
- No text entry exists; naming may pull in a prompt or wait on QUE-002.

### Assumptions

- One output: (seat, cell) and (seat, context) history scopes coincide until
  IMP-004.
- river's show/hide is enough to hide a non-current window.
- A new window joins the current context only.

## Inputs from docs/GLIVER-VS-ARGEN.md (user-supplied digest, 2026-12-05)

Evidence, not canon; ADR-005 and RFC-001 already cite the note. Sections that
bear: §5.1, §5.4, §5.11, §7.3, §8 (QUE-002, OQ-2, OQ-4). Carried into the
inquiries:

- inq-2: hide/show is a render operation derived from the plan, never state
  on the window (§5.11). Checked in argen: layout visibility is on the
  occurrence (`ContextWindow.zig:27`), but `hideAll` writes a render intent on
  the Window for a whole outgoing context (`ContextOutput.zig:521-527`); that
  per-window write is what hides a shared window. The digest and
  research.md's pitfall row each state half of this.
- inq-4 / inq-5: the reachability mechanism for a window in no context is
  unbuilt and unrequired (PRD-001 §4 invariant, §6 "reported to the user"; no
  REQ, backlog item or code). If this slice creates the detached state it
  must ship a testable way back (a command), or escalate. Policy for OQ-2 is
  separate from that mechanism.
- inq-6: argen's split as a v1 default: switch by name through a picker over
  the existing list; create and rename from Lisp only.
- inq-8: argen keeps mode, layout_index, label_group and floating_rect on the
  occurrence; wrongly sorted state is silent and the property suite cannot
  see it: a reason to decide now.
- Follow-up, not designed here: session-scoped ids do not survive a restart
  (PRD-001 OQ-3; DEC-085).
- Superseded: the note's §8 "one stored rectangle per window as cache"
  (ADR-004).

## Inquiry notes

- 2026-12-05, user: `attach-orphans` (DEC-096) discharges the PRD-001
  invariant at `spec-001.md:118` (every window reachable "in some context, as
  a scratchpad, or by an explicit 'show orphaned windows' command"). Record
  the coverage at audit; the property test is its verifier.

## Coupling and reconcile-time revisions (inq-12, confirmed 2026-12-05)

Relied on from SL-009 (design locked): one WM minter and namespace (DEC-085);
`make-cell` needs a minter and stamps its root; lookup without a registry
(DEC-086); a bar's key is its container id (DEC-088).

Not yet implemented, named in their final form: SL-008's selection validity
(DEC-083; unchanged, eq on the seat's full stored list); SL-007 PHASE-10's
stepped test WM; SL-007's rename `*new-window-position*` → `*new-window-policy*`.

Revise at reconcile:

- ADR-004 §6: the applier reads the plan and the live window list (DEC-094).
- ADR-003 § Negative: the sentence on whole-WM simulation tests (DEC-102).
- PRD-001: OQ-2 answered (DEC-098); REQ-006 "create" and "returns to the
  context current before the last switch" (DEC-099, the inq-15 decision);
  REQ-007 "from another context" (DEC-103); §7 "against headless river".
- DEC-008's note; SPEC-002 glossary "focus history: one per seat" (DEC-095).
- SPEC-001, SPEC-002, CPT-001: "one cell today" wording.
- RFC-001 rec. 1: DEC-100's wording.

Governance accepted during the design: POL-002, STD-001, STD-002, STD-003.

## Drafting proposals (2026-12-05; the first author's working, not decisions)

Tier-4 proposals worked out before the handover. The decisions above bind;
these are one way to meet them. Check each against the code before using it.

Suggested sections after sec-01 Overview and sec-02 Boundaries: Contexts;
Cells and visibility; Focus history; Memberships; Window lifecycle; Commands;
Verification; Code impact (with reconcile-time revisions and the decision
list).

- **Context struct** (new `src/wm/context.lisp`, after `cell.lisp`): `id`
  (read-only), `ordinal` (read-only; its place in the sequence; a new one is
  1 + the largest, so no counter is stored), `name` (string or nil),
  `new-window-policy` (nil = use `*new-window-policy*`), `cell`.
- **WM**: slot `contexts` (MRU, first current) replaces `cell`; SL-009's
  `initialize-instance :after` makes the first context instead of a default
  cell. `current-context` guarded like `current-cell`; `current-cell` =
  the current context's cell; `context-sequence` sorts on `ordinal`.
  `find-context` takes a context, a name (string) or a 1-based position
  (integer). No lookup by id yet (DEC-086: waits for a consumer).
- **L1 MRU**: one `mru-raise (list item &key test)` in `src/model/lists.lisp`
  serving contexts and occurrences; `history-remove` is plain `remove`.
- **L1 history** (`src/model/focus-history.lisp`): an occurrence is
  (cell . window), the cell opaque and compared with `eq`. `history-raise`,
  `history-append` (at the back unless present), `history-in (history cell)`
  → that cell's windows in order, `history-drop (history predicate)`.
- **Seat**: `seat-focus-history (seat &optional cell)` = effective history
  over `history-in`; `seat-stored-history` (SL-008) returns the full list
  unchanged; `focus-window` raises (cell, window); one
  `forget-occurrences (wm predicate)` serves reap (window), detach (cell and
  window) and close (cell). `leave-mode :commit` becomes "focus the switch's
  candidate" (one raise; also settles CHR-015).
- **send-focus**: when focus differs from `sent-focus`: `focus_window` for a
  window, `clear_focus` for nil. Initial nil = nil sends nothing.
- **Switch**: raise the context in the MRU list; per seat drop a pending
  switch and raise the incoming cell's top entry; tidy.
- **L1 tidy** (`tidy-sequence`): input the sequence as (key empty-p named-p
  current-p); output the keys to keep and whether to append. Rule 2 first
  (drop empty, unnamed, not current, not last), then rule 1 (append when the
  last is named or not empty). A collected context is empty, so it has no
  occurrences, windows or chrome to clean up. A new context joins the back
  of the MRU list.
- **Attach** = `adopt-window` with (seat, window, context): present → no
  change and the hint is not taken; else `policy-position` from the
  context's policy, the seat's focus in that cell and that cell's hint;
  focus when the context is current, else `history-append`. Adopt passes the
  primary seat; commands the current seat. A second seat gets no occurrence
  (existing multi-seat limit).
- **Orphans**: live, not `new-p`, not `closed-p`, in no cell's tree. A window
  announced but not yet adopted is not an orphan.
- **render-operations** gains the live windows (L2 passes those not
  `closed-p`); entries first as now, then `:hide` for the rest.
- **Close**: refused for the trailing context; else drop its occurrences,
  remove it; if it was current, do the switch steps for the new first; warn
  with the orphan count.
- **Tests**: `make-test-wm` keeps `:tree`/`:plan` for the first context; a
  fixture for several contexts goes in `t/fixtures/wm.lisp` (STD-003).
  Property steps extend SL-007's `(:adopt …)`, `(:remove …)` vocabulary.
- **Selectors** (draft.selectors): `src/wm/{context,wm,cell,seat,mode}.lisp`,
  `src/model/{focus-history,lists,plan}.lisp`, a new L1 file for
  `tidy-sequence`, `src/commands/commands.lisp`, `src/packages.lisp`,
  `orrery.asd`, `t/`.
