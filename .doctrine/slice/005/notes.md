# Notes SL-005: Chrome: borders, gaps, server-side decorations and tab bars

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Scoping session (2026-12-04)

- Origin: an off-the-books prototype in jj workspace `render-proto`
  (`.worktrees/render-proto`, change `nzkprmmm`). Its code, core-hook patch
  and screenshots are copied into IDE-001 `prototype/`. The workspace is
  disposable; IDE-001 holds everything worth keeping. It still carries the
  `*render-extras*` hook and `proto/`; never merge it.
- Prior art: gliver and umbriel surveys in IDE-001 `survey/`, verified
  comparison table in IDE-001's body. umbriel's model is the reference
  (layout reserves chrome space; reconciler after arrange; label cache).
- Research round done (`research/research.md`, gitignored). Cross-thread
  findings 2–7 are the design agenda.
- Infra done: flake.nix has `cairo` in `nativeLibs` and `FONTCONFIG_FILE`
  pinning Hasklug (placeholder tab font).
- Governance still owed, at design / reconcile: ADR-004 §2 (`overlay` row:
  reserved strip) and §6 + CPT-004 (plan shape); a "not yet" note on DEC-025
  (its draw-the-hint trigger fires); a note on IDE-004 (markers still
  deferred).
- Sequencing: needs SL-004 (design locked, ideally landed) before `/design`.

## Design triage (2026-12-04)

Design run `dr-01a23f66…` started; the user waived the "SL-004 locked"
gate (SL-004 in final verification in another session). Design is drawn
against SL-004's design (`lineage`, targets, `plan-neighbour`, fresh plan).

- **Shaping decisions (accepted):** DEC-033 (overlay draws the bar),
  DEC-034 (hidden tabs stay mapped, by `:hide`). Scope answers OQ-1/2/3/5.
- **Constraining governance:** ADR-002, ADR-003, ADR-004 (§2 rule
  contract, §6 plan), ADR-005, POL-001, REQ-021, REQ-022, REQ-024,
  REQ-025 AC3, DEC-025, DEC-027, DEC-032, CON-001. Detail in
  `research/research.md` Thread 1.
- **Open questions** (the inquiry graph; `doctrine design tree SL-005`):
  plan shape (container entries); chrome space (overlay strip); gaps and
  the border inset; borders; SSD; bar content (OQ-4, nested overlays,
  container-child labels, DEC-026's one-tab doubt); desired chrome; chrome
  key without ids (IMP-029 deferred); reconcile; drawing layer; render
  order and failure policy; configuration and REPL change; verification;
  governance owed.
- **Risks:** a missed `wl_surface.commit` after `sync_next_commit` kills
  the connection (REQ-021); gaps break the exact-partition properties;
  plan-shape change ripples to every plan reader (render, arrange,
  `plan-neighbour`); CSD-only clients keep their title bars.
- **Assumptions:** SL-004 lands as designed; river follows `title` and
  `decoration_hint` with a manage sequence (protocol XML, verified), so
  title changes need no `manage_dirty`; REPL config changes do.
- **From SL-004 notes (waiting on rendering):** hint lifetime (DEC-025),
  IDE-002, IDE-004 stay non-goals — governance notes only; DEC-026's
  auto-normalisation doubt is weighed under bar content.

## Inquiry in flight: inq-bar-content (2026-12-04, not yet disposed)

User answers to the agent's points (agent numbering; the user's words in
quotes where they shape the record):

1. **Open — supersede DEC-033?** User: overlay means tabbed, monocle and
   free-floating stack, so tabbed needs differentiating. Agent proposed
   (i) two rule names on one placement function: `overlay` stays
   monocle as SL-004 has it; `tabbed` = overlay's function and traits +
   `:reserve 'tab-strip`; a new DEC supersedes DEC-033. Rejected
   alternative (ii): a `:tabs` param on overlay (cycle-rule can't reach
   it). Free-floating is outside the tree (ADR-004 §7). Not proposed: a
   transparent one-child monocle (changes SL-004; DEC-026 by use).
   Awaiting the user's answer; user wants to weigh it with Fable.
2. Agreed: tabs one per child, child order, equal widths, toy-text
   clipping; three tab states (active+focused, active, inactive) coloured
   from style.
3. Container-child label: agent proposed (a) the active descendant's
   title with a rule tag (`[h]`/`[v]`/`[m]`/`[t]` for share-h, share-v,
   master-stack, tabbed). User asked what the tags mean; agent offered
   glyphs or no tag. Unsettled.
4. Agreed: only visible overlay (→ tabbed) frames draw a bar; nested bars
   stack "flush with shared border (not doubled)". OQ-4 dissolves.
5. Agreed: one-tab bar always drawn; no hide_when_single; DEC-026 stays
   open by use.
6. Agreed, user's model: "the tab's border == the attached window's inner
   border; and the attached window's outer border draws around the tab;
   inner border thickness separators separate the tabs". Consequence: the
   strip occupies the active child's top outer-ring band; that child draws
   no top outer ring; stacked strips share one inner-ring line.
7. Agreed: window gains `title`, `app-id` slots via one-line adapters;
   river follows each with a manage sequence.
8. Agreed: style holds font family and size; default the Hasklug
   placeholder.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: 2026-12-04 · design, inquiring (run rev 19; inq-bar-content in flight) · 0b25d0e1

### Produced
- design run dr-01a23f66…: DEC-035 (plan struct + frames), DEC-036 (reserve
  trait + style), DEC-037 (gaps, padding, ring stack; amended in-session),
  DEC-038 (ring strips on decoration surfaces)
- backlog: IDE-005 (smart gaps), IMP-030 (fullscreen kinds), IMP-031
  (panel-bar reservation)
- SL-005 scoped; OQ-1, OQ-2, OQ-3, OQ-5 answered (commits 9df77e9, d5eef78)
- IDE-001 broadened: prototype, prior-art surveys (commits 3825aff, 90fecb1, 0f44adc)
- minted: IMP-029 — stable container ids, deferred
- REV-002 — PRD-001 amended: tabbed containers and window chrome in scope (d5eef78)
- flake: cairo + Hasklug fonts.conf (f341208), string fix for dev-envs (3f2f27f)

### Learned
- mem.fact.river.hide-keeps-size — hide is rendering-only; hidden tabs keep size
- mem.pattern.cffi.binding-footguns — ftruncate, :double, defstruct constructor
- mem.fact.flake.dev-envs-env-strings — devEnv env values must be strings

### Open
- inq-bar-content — in flight; see § Inquiry in flight (DEC-033 supersede?)
- DEC-033 — overlay draws the tab bar (likely superseded: tabbed vs monocle)
- DEC-034 — hidden overlay tabs stay mapped
- SL-005 OQ-4 — bar placement when the active child is a container
- IMP-029 — stable container ids (deferred)
