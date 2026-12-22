# IDE-023: Extensibility as a design goal: orrery as part product, part SDK

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Where it stands (2026-12-23)

From the scope:v1 status sweep: read-only pi workers checked the item
against slices, commits and code. [read] marks a claim seen in the code;
[inferred] marks one deduced.

- **Groundwork in place (not this item):** PRD-003 (draft), DEC-223, SPEC-005 (`.doctrine/spec/tech/005-extension-api`) exist [read]. CHR-029 and CHR-030 resolved/done [read]; the kinds' items (IMP-104/105/106/107/108) remain open [read]. IDE-023 itself still `triaged` [read]. No stability marks/rule form in src [read].
- **Left:** Implement the extension kinds and stability marks (IMP-104/105/107, then 106/108).
- **Out of date in the text below:** to-do checkboxes for CHR-029/CHR-030 are stale (both done); the 2026-12-08 "Where it stands" claims (config inside `in-package orrery`, no boundary) are historical but CHR-030 resolved now.


## The idea (user, 2026-12-08)

Make it a design goal for orrery to be as extensible as possible through the
user config, the REPL and similar entry points. What that means is not yet
thought through. The direction:

- Export everything likely to be useful.
- Treat orrery as part product, part SDK.
- Describe what config should be able to define, and what it should not be
  expected to define. For example, config should be able to:
  - define policy;
  - define a custom layout, and register it with a binding that cycles
    through layouts;
  - set or override default behaviours;
  - set up contexts with a custom layout or bindings.
- Think about layering.
- To consider: rapid prototyping in config, without the usual weight of
  tests and governance, then pulling in what works.

## Where it stands (evidence, 2026-12-08)

- PRD-001 already states the principles "Live by default" and "Configuration
  is code", and REQ-001 (live edits from a REPL) and REQ-002 (Lisp init file).
  It says nothing of an extension surface: which names are public, which
  extension points are stable, or how config relates to the layers.
- `src/packages.lisp`: six layer packages (`orrery.foreign`, `.model`, `.wm`,
  `.river`, `.session`, `.commands`) under ADR-003's layering. The `orrery`
  facade uses all of them and exports a curated subset (session, command
  authoring, keymaps, modes, …). IMP-097 (re-export the float style readers
  through the facade) is one gap of this kind.
- The live init file (`~/.config/orrery/init.lisp`) runs
  `(in-package #:orrery)`, so config reaches facade internals as well as
  exports: no boundary is enforced today. It already defines commands
  (`defcommand`), rebinds `*rules*` to define a share toggle, and defines
  shell commands and bindings.
- Defining forms today: `defcommand`, `defquery`, `defkeymap`,
  `define-shell-commands`, `define-side-commands`, `define-window-query`,
  `define-parameter-type`. There is no defining form for a rule (layout) or a
  policy: `*rules*` is exported, but a new rule cannot be declared from
  config.
- Struct layout changes force a fresh image (`orrery` package docstring),
  a cost to live extension that an SDK boundary might contain.

## Questions to work through

- Product altitude: is this a PRD-001 principle and requirements, or a PRD
  of its own? A tech spec for the extension surface (public API, extension
  points, stability promise)?
- Which extension points are first-class: rules (layouts), policies (e.g.
  new-window policy), commands, keymaps, contexts, chrome/style, hooks?
- Registration: how a user-defined layout joins `*rules*` and the
  cycle-rule set, and how a context gets its own layout or keymap.
- Layering: does config sit above L5 (`orrery.commands`) only, or may it
  reach lower layers through named extension points? Does ADR-003 need an
  amendment?
- Stability: what may change without notice, and what is a promise?
- Prototyping in config: how a config-born feature is promoted into orrery
  (tests, governance), and how that path is kept cheap.

Suggested next step: `/spec-coverage-assessment` on the extension surface,
to decide where it is governed (PRD-001 amendment, new PRD, tech spec).

## To-do (2026-12-08)

Product intent: PRD-003 (`doctrine show PRD-003`). Extension-point model:
DEC-223 (supersedes DEC-019). Spec coverage map:
`.doctrine/state/coverage-map-extension-surface.md` (gitignored, working file).

Order top to bottom; CHR-030 can run any time. "Light slice" = design
reviewed by the user, no adversarial round.

- [ ] CHR-029 — Extension API tech spec under SPEC-001 (session, no slice)
- [ ] CHR-030 — config in its own package; file each `::` reach as a gap
- [ ] IMP-104 — stability marks + REPL listing (REQ-046, REQ-044)
- [ ] IMP-105 — rule kind: defining form, registration (REQ-040)
- [ ] IMP-106 — restore with a missing rule or policy (PRD-003 invariant)
- [ ] IMP-107 — policy kind: policies as functions (REQ-041) — light slice
- [ ] IMP-108 — context setups: per-context rule and keymap (REQ-043) — light slice
- REQ-042 (every default overridable) needs no item: CHR-029's inventory of
  defaults finds the gaps.
- Open: PRD-003 OQ-1 (what a "release" is: deferred to the first stable
  name), OQ-4 (whether to fork river).

```
CHR-029 ──┬─> IMP-104
          ├─> IMP-105 ──> IMP-106
          ├─> IMP-107 ──> IMP-108
          └─> IMP-108
CHR-030 (any time; its gaps feed CHR-029)
```
