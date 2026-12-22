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
  table and WM-thread mutation boundary. Provide `context-attributes` and
  `set-context-attributes` in the Lisp facade using native association lists and
  shared validation, alongside the socket command `set-context-attributes`.
  Own mutable inputs and return detached read results (DEC-417).
  Expose the shared pure validated merge for preflight and the existing
  `trailing-context` and `sequence-context-p` readers; use `contexts` for
  project context enumeration (DEC-421).
- Expose attributes in `orrery --json contexts` (empty record is `{}`), keep the
  existing context picker line and designator syntax, and allow a targeted
  `contexts <designator>` read across sequence, pinned and pad roles (DEC-416).
  A retained context whose attributes change emits `context_changed`; a
  collected context emits `context_closed` using settled snapshot semantics
  (DEC-415). Keep unrelated attributes and window behavior intact.
- Treat a non-empty record as content for automatic sequence retention and
  trailing-blank creation. Explicit close can remove an attributed context.
  Clearing its last attribute restores ordinary blankness rules (DEC-414/415).
- Carry context attributes in snapshots, equality, saved state encoding,
  validation, restore and any rebuild/demotion paths. Follow SPEC-004's format
  bump rule (format 13); use an empty context record when any readable state
  (formats 8–13) omits it. Reject a malformed record before installing any state
  (DEC-418).
- Migrate the user's project association commands to read/write the `project`
  attribute once the new core is available. Keep the local project registry,
  project-root resolution, declarative setup and launchers in config. Retire the
  weak-map implementation. Preserve other context attributes on
  association/clear and setup. Interpret the project key as a string ID;
  prevalidate proposed setup associations, including new contexts, before
  applying the batch (DEC-419). The user accepted recreating old interactive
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
- Governance: SPEC-001, SPEC-003, SPEC-004 and SPEC-005; REQ-020, REQ-053, REQ-054,
  REQ-055, REQ-059, REQ-060. Assess DEC-193/194/195/196, DEC-304 and SL-015's
  DEC-169–173 for the exact deltas. Reflect the explicitly accepted blankness
  change (DEC-414) in SPEC-003 and REQ-053 coverage.

## Settled inquiry and deployment constraint

DEC-414–421 settle context lifetime and events, writable roles and targeted
queries, the facade contract and preflight readers, saved format, project
configuration and verification. The new core must be deployed before config
uses its API.
Declarative setup and manual re-association suffice for old prototype mappings.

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
- Use a headless same-river-session restart witness with fixture config to
  associate a project, switch to the restored context and demonstrate that
  launch-directory resolution uses the stored project. Unassociated contexts
  and invalid roots use existing launcher defaults (DEC-420). Tests supply
  their own config and registry data.
- `just gate` and the required default-perturbation run green (POL-001, POL-002).

## Summary

One shared attribute facility extended to the context lifetime, integrated with
existing state and public control boundaries, and immediately used by the
personal project prototype.

## Follow-Ups

Future project integrations, contextual metadata queries and rule predicates can
build on the extension independently of this slice. The user expects to promote
more of the validated project prototype into Orrery over time; its registry and
launcher policy remain in personal config for this slice. IMP-221 tracks native
Lisp window-setter parity after the context facility is available.
