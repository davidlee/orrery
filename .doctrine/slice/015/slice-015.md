# Window extension attributes: external tools set key/value tags, queries list them

## Context

An integration affordance, raised by the user (2026-12-06) from experience
with other window managers: launch a window, mark it, and later find it in a
query or act on it from a window rule. The launcher holds a window id and a
CLI, nothing more, so orrery has to hold a small free-form record the outside
world can write.

RFC-001 already names the gap, under § Gaps: *"windows carry no properties
that external tools can set"*, listed with window rules, query-derived
membership and pinned windows as mechanisms that reduce to one predicate
layer.

The driver arrived as IMP-069, which proposed the same record on the `child`
(the occurrence record). DEC-100's test settles the locus: **does the state
differ between the contexts that hold the window?** A tag set by a launcher
does not:

- The launcher holds a window id (SL-009), not an occurrence handle, and does
  not know which cell the window landed in.
- Window rules match a window at arrange and never see a cell's tree
  (DEC-037/041; IMP-033). The `windows` query is per window already.
- A window in N contexts would need N immutable tree edits per tag, and a
  query would be ambiguous when its occurrences disagreed.
- The window struct is already mutable state set from outside the tree (river
  sets title, app-id, size), and socket mutations already run on the WM
  thread (`call-in-wm`). A tag write has that shape and no other.

What exists today: `window` (`src/wm/wm.lisp`) holds id, proxy, node, size,
new-p, closed-p, title, app-id; the command table (`defcommand`/`defquery`,
`src/session/command-table.lisp`) is the only socket surface (SPEC-001 §
Control interface); `bin/orrery` forwards positional arguments as strings and
is deliberately generic (DEC-119).

## Scope & Objectives

- A `window` slot holding extension attributes: an open association from a
  string key to a value that is a string or a list of strings. Mutable, and
  therefore living and dying with the window: it survives every tree edit,
  crosses contexts unchanged, and is not per-occurrence.
- A socket command (or pair) that sets and clears them, on the WM thread like
  every other command (ADR-002). `bin/orrery` keeps working unchanged.
- The `windows` query carries the attributes, so a picker can filter on them.
- Boundary validation and a size bound, so a client cannot write an unbounded
  record.
- A DEC refining DEC-100: the window struct holds river-reported state, what
  orrery needs to talk to it, **and attributes the operator's tools set** —
  with DEC-100's per-context test stated, not an exception carved.

## Non-Goals

- **Anything inside orrery reading attributes.** Window rules matching them
  (IMP-033) drags in the plan's inputs and an arrange on every write; that is
  a later slice (see Follow-Ups).
- Persistence across a session, restore, or a config file of attributes
  (nothing restores state yet).
- Per-occurrence attributes: the same facility on the `child`, deferred with
  no consumer (IMP-069).
- A predicate or query language over attributes. `orrery --json windows |
  jq` is the filter for now.
- The state feed (IMP-008) announcing attribute changes; the subscribe kind
  arrives with that item.
- Key bindings or any default. Attributes are set from outside.

## Settled during scoping (user, 2026-12-06)

- **S-1 — the locus is the window.** Not the child. No per-occurrence use
  case exists yet, and the driver is an integration seam.
- **S-2 — shape: key → value, where a value is a string or a list of
  strings.** Not a flat tag set: window rules will want to match on a key
  (`role=editor`, `target=1`).
- **S-3 — first cut is an integration affordance only.** Nothing inside
  reads attributes; window rules get their turn later.

## Open for design

- **Wire form.** `args` are strings or integers (SPEC-001), and
  `bin/orrery` forwards positionals verbatim (DEC-119 forbids a
  feature-specific client). Candidate: one command taking the window
  designator and a JSON-object string, parsed by a `define-parameter-type`
  parser on the socket thread and resolved on the WM thread. The rival —
  repeated `key=value` positionals — needs variadic parameters or CLI-side
  assembly, and loses a list value to an ambiguous separator.
- **Command shape.** One upsert-and-clear command versus `set`/`clear` pairs,
  and whether clearing is per key or wholesale.
- **Naming.** The record is *attributes*; the shell-facing verb is a choice
  between speaking of attributes (long, accurate) and `tag`/`untag` (terse,
  but suggests a flat set). One concept, one name.
- **Payload.** Whether `windows` always carries attributes or only under a
  flag, given its lines are picker input; and whether there is a separate
  query for one window's attributes.
- **Bounds.** Key charset and length, value length, number of keys, and what
  a violation reports (`bad-arguments` from the parser, `refused` from the
  resolver).
- **Storage form.** Alist or plist, and the ordering that keeps the JSON
  stable for a picker.
- **Namespace convention.** Whether to advise a prefix (`doctrine.slice=`)
  once more than one integration writes the same window. Advice, not
  enforcement.

## Design outcome

The inquiry resolved every open point above. Recorded as decisions, not as
intentions:

| decision | settles |
|---|---|
| DEC-169 | a write **merges**: the keys it names are set, a `null` deletes one, unnamed keys are untouched; the merge is a pure L1 function of two maps |
| DEC-170 | the client **passes arguments through** permanently: a structured payload is one positional string holding a JSON object, parsed on the socket thread, resolved on the WM thread; no flags, no second spelling |
| DEC-171 | attributes ride on the `windows` query as an `attributes` object; the picker line is unchanged; an empty record is `{}`, never `null`; keys are encoded verbatim (not snake-cased) |
| DEC-172 | the record is bounded and validated: at most 32 keys, 8,192 UTF-8 bytes of compact serialised JSON (unit clarified by the user during RV-061 repair verification); keys `A-Za-z0-9._-/`, 1–64 chars; values a string of 1–256 chars or an array of 1–16 of them; an unknown window is `refused`; **no whole-window clear in v1**. Refined in design: a payload violation is `bad-arguments` from the parser, a record violation is `refused` from the funnel — one bound, two places, because a legal payload added to a full record is only illegal in its result. DEC-172's sentence putting every size violation in the parser is amended at reconcile |
| DEC-173 | one WM-layer function owns the write — the seam IMP-008's feed will broadcast from |

Still open, and deliberately deferred: whether a wholesale clear is ever
wanted (DEC-172 declines it for now); whether a key-namespace convention
should be advised once several integrations write one window (the scope's
last open point, left as advice rather than enforcement); and everything
IMP-033 needs, which is a later slice.

## Affected surface

- `src/model/attributes.lisp` — new: the payload struct and pure merge
- `src/wm/wm.lisp` — the slot on `window`, and the one write funnel
- `src/commands/commands.lisp`, `src/commands/queries.lisp` — the command and
  `window-item` / `defquery windows`
- `src/model/control.lisp` — the payload parse, validation and byte bounds;
  the query field type and its encoder, preserving caller keys and list values
  in a single JSON object (`:objects` is an array of objects)
- `src/packages.lisp` — cross-package exports and the fresh-image note
- `orrery.asd` — the new source and test files, which nothing loads implicitly
- `bin/orrery` — expected unchanged; verify rather than assume
- `t/attributes.lisp` (new), `t/commands.lisp`, `t/control.lisp`,
  `t/control-headless.lisp`, `t/fixtures/attributes.lisp` (new)
- Governance: SPEC-001 (§ Control interface's query list; the window record),
  REQ-020 (listing becomes writing), a DEC refining DEC-100

## Verification intent

- Command-table tests: the command validates its arguments and refuses a bad
  key or an oversized value with the right error name; a query replies with
  the attributes encoded as a JSON object whose values may be arrays.
- Headless socket tests: set an attribute, query it, delete it with JSON `null`,
  then see an empty object. An integration-harness pair also exercises
  `bin/orrery`: set an attribute, see it in `orrery --json windows`.
- Exactly 8,192 serialized UTF-8 bytes is accepted; 8,193 is rejected. Multibyte
  values distinguish byte count from character count, and a refused merged
  record leaves the old attributes unchanged.
- Attributes survive what they should: after a tree edit and a context move,
  the query still reports them — the cheapest honest proof that the record is
  the window's.
- No default binding or config variable appears, so no
  `scripts/perturb-defaults.lisp` row (STD-001); confirm rather than assume.
- Zero warnings (POL-001); default-perturbation run green (POL-002).

## Summary

## Follow-Ups

- Window rules matching attributes, and the arrange-time dependency a write
  then implies → IMP-033.
- The per-occurrence counterpart on the `child` → IMP-069 (needs SL-013's
  copying constructor).
- Attributes in the state feed → IMP-008.
- Attributes surviving restore → IMP-059's ground.
