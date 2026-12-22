# Persistent context extension attributes and project association promotion

## User Impact

A context may hold a small external attribute record and keep it when Orrery
restarts within the same river session. A project-aware config can associate a
context with a project once, rename or reorder the context, and continue opening
Emacs, Ghostty and Strata in that project after a normal restart. A script can
read or update context attributes through the existing control interface.

## Context

The personal config (`~/.config/orrery/projects.lisp`, `project-registry.lisp`,
`init.lisp`, `bindings.lisp`) has validated the use case: project declarations,
interactive association/clear/visit, declarative setup, launchers and a JSON
registry export. It currently stores associations in a weak hash table keyed by
the live context object. Reloading config keeps them; rebuilding context objects
on restart loses them. Declarative setup can recreate only the mappings it lists.
The user agreed to general context attributes plus restart persistence, query and
change-event exposure on 2026-12-22, then directed this slice.

SL-015 already provides bounded window attributes. The pure grammar, merge,
record validation and object encoder are in `src/model/attributes.lisp`.
Contexts already have stable IDs, live and saved facts, and a state publication
path in `src/model/restart-state.lisp` and `src/wm/restore.lisp`. Their attribute
record belongs to the context, independent of its cell, windows, name and order.

## Scope & Objectives

- Extend the existing extension-attribute representation, bounds, parsing,
  merge, deletion and refusal semantics to contexts. Use the existing command
  table and WM-thread mutation boundary. Provide one supported facade read and
  write path for config, alongside the socket command `set-context-attributes`.
- Expose attributes in `orrery --json contexts` (empty record is `{}`), keep the
  existing context picker line and designator syntax, and publish context
  attributes in the event stream including a `context_changed` event for a
  changed record. Keep unrelated attributes and window behavior intact.
- Carry context attributes in snapshots, equality, saved state encoding,
  validation, restore and any rebuild/demotion paths. Follow SPEC-004's format
  bump rule (currently format 12); use an empty context record when the old
  state omits it, extending existing compatibility without new migration tooling.
- Migrate the user's project association commands to read/write the `project`
  attribute once the new core is available. Keep the local project registry,
  project-root resolution, declarative setup and launchers in config. Retire the
  weak-map implementation. Preserve other context attributes on
  association/clear and setup. The user accepted recreating old interactive
  associations manually or using declarative setup; no weak-table transfer.
- Document the extension API, state schema and event delta, including the
  project config migration and any limits on old prototype associations.

## Non-Goals

- Project registry or project-specific semantics in Orrery core, automatic
  project inference, metadata-based layout or placement rules, new keymaps or
  picker UI features, a separate persistence database, or migration tooling for
  old weak-table associations.
- Attribute facilities for the occurrence or container, tag membership history,
  window-attribute behavior changes, or expanding the attribute value grammar.
- New River protocol requests, arrangement or context membership changes beyond
  the explicitly settled blank-context lifecycle decision.

## Affected surface

- `src/model/attributes.lisp`, `src/model/control.lisp`, `src/wm/wm.lisp`,
  `src/wm/context.lisp`, `src/commands/commands.lisp`,
  `src/commands/queries.lisp`, `src/packages.lisp` — shared record and public API.
- `src/model/restart-state.lisp`, `src/wm/restore.lisp`,
  `src/model/events.lisp`, and event serving path — snapshot, persistence,
  restore, new change event and event payload references.
- Existing unit, control, restart, event, facade and headless fixtures in `t/`.
  Tests must supply their own data/config (STD-001). `docs/control-socket.md`,
  `docs/contexts.md`, `docs/configuration.md` and `docs/` restart documentation.
- Personal config outside the source tree: `~/.config/orrery/projects.lisp` and
  `PROJECTS.md`; confirm any additional changes at design time. The config is
  part of this project's managed setup per AGENTS.md. Live reload needs separate
  user direction. The actual local registry remains private and ignored.
- Governance: SPEC-001, SPEC-003, SPEC-004 and SPEC-005; REQ-020, REQ-054,
  REQ-055, REQ-059, REQ-060. Assess DEC-193/194/195/196, DEC-304 and SL-015's
  DEC-169–173 for the exact deltas. Do not silently change REQ-053.

## Open for design and risks

1. **Blank-context lifetime.** A context with no name, windows or embeds is
   currently blank and may be collected. Should a non-empty attribute record
   count as content, so assigning a project keeps such a context alive, or is
   naming it still the retention mechanism? Settle before changing tidy or
   restore; clearing the final attribute must have defined behavior if it keeps
   contexts alive. This affects SPEC-003 / REQ-053.
2. **Role coverage.** Context storage and saved facts cover sequence, pads and
   pinned contexts; `contexts` currently lists the sequence. Settle accepted
   designators and matching read surfaces for any writable role.
3. **Compatibility.** Every saved-shape change bumps format; ensure format-12
   state reads with empty attributes through the existing optional-field path,
   keeping the currently readable format range when straightforward. Reject
   invalid records before installing state. No separate migration framework.
4. **REPL contract.** Expose an idiomatic facade read/write with the same
   validation and bounds as the wire command; avoid exporting a raw unchecked
   mutation. Determine how to pass the existing parsed payload from Lisp.
5. **Config promotion.** New core must be deployed before config uses its API.
   The user is the sole operator and explicitly prefers a hand edit or loss of
   previous prototype associations over elaborate migration (2026-12-22).
   Retire the weak table; declarative setup and manual re-association suffice.

## Verification intent

- Write, read, merge, clear one key, refuse malformed payload/oversized result
  with no mutation; preserve unrelated keys and the picker line; read a missing
  record as `{}`. Demonstrate normal CLI and facade use.
- A context's record survives rename, reorder, window edits and a save/restore
  under the same river session. A metadata-only write triggers snapshot/save
  publication and the appropriate event; no-op or refused writes do not.
- Round-trip the new format, including any writable roles; load a prior format-12
  fixture and retain existing compatibility tests; validate corrupted attributes and prove the
  chosen blank-context rule (including last/current/clearing behavior).
- Observe an interactive or fixture-backed project association, restart Orrery,
  switch to the restored context, and demonstrate that launch-directory
  resolution uses the stored project. Unassociated contexts and invalid roots
  use their existing launcher defaults. Avoid reading personal config in tests.
- `just gate` and the required default-perturbation run green (POL-001, POL-002).

## Summary

One shared attribute facility extended to the context lifetime, integrated with
existing state and public control boundaries, and immediately used by the
personal project prototype.

## Follow-Ups

Future project integrations, contextual metadata queries and rule predicates can
build on the extension independently of this slice.
