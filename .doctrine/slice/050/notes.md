# Notes SL-050: Picker rows kind: any command's rows, flag keys, an action list per row, and refresh

Durable per-slice scratchpad — tracked in git. The place to lift anything from a
disposable phase sheet (`.doctrine/state/.../phase-NN.md`) that must survive
`rm -rf` before the slice close-out audit harvests it.

## Harvest
<!-- single-copy: updated in place each harvest; ids only, never restated content -->
fresh-as-of: <yyyy-mm-dd> · <PHASE-NN | stage> · <head-commit>

### Produced

### Learned

### Open

## Design triage (2026-12-23, exploring)

Evidence: `research/research.md` (gitignored; ✓ rows only are load-bearing).

### Open questions (become inquiry nodes)

1. Keys: which chord opens a row's action list, which returns to the list
   (Escape cannot: noctalia keeps Cancel, `plugin_panel.cpp:104-108`), and
   what Enter on the list does (first action, or the request's `action`).
2. Row contract: the fields a source row carries (`id` as the value; title,
   subtitle, mark, what the query matches) and their mapping to the render
   fields (`pick.luau:509-545`).
3. Actions: the request field's shape, what the actions argv receives, the
   shape of its rows, and the argv a chosen action runs.
4. Flag keys: the fixed chord set in `plugin.toml`, how a request maps a
   chord to a source argument, toggle semantics, and the hint line.
5. Refresh: the loop, its guard (`opens`), the selection and query across a
   refresh, and the action list while one arrives.
6. Governance: amend DEC-382 or record a new decision beside it.

### Risks

- Ranking cost over ~3,700 rows per keystroke (`pick.luau:399-421`): unmeasured.
- `capture_keys` is duplicated in both panels (`plugin.toml:17,28`); a new chord
  must go in both.

### Assumptions

- Sources print a JSON array (a config `defquery` via `orrery --json NAME`, or
  any command). The picker passes `id` raw, never `@id`.
- No views for the rows kind in this slice, so Tab is free in it.

### Shaping decisions (preflight, with the user)

- One generic kind built into the picker; config supplies content.
- The action list is a second source, fetched per selected row on Tab.
- Preview is a later slice (IMP-226); this slice must not foreclose it.

### Constraining governance

DEC-388 (pure logic in `lib/`, luau tests in the gate; panel VH), DEC-382
(request overrides kind defaults), DEC-386 (one plugin per feature), DEC-383
(location, README), DEC-119 (generic CLI), PRD-003 (mechanism shipped, policy in
config), POL-002, STD-002, STD-004.

## Peer review of inquiry (2026-12-23, rev 15)

From another session (orrery.78), at the user's request; evidence, verified
where marked ✓.

- ✓ DEC-438 corrected: a panel's `update()` needs `panel.setWantsSecondTicks(true)`;
  `setUpdateInterval` only throttles (`plugin_panel.cpp:347-356`,
  `script_runtime.cpp:495-507`). Refresh is whole seconds.
- ✓ Queries run on the WM thread (`src/session/control.lisp:55-71`) → inq-7.
- ✓ `runAsync` may return false without a callback (`luau_host.cpp:327-334`) → inq-8.
- Async races (Tab then move; repeated Enter; refresh vs flag toggle;
  Escape during Enter's lookup) → inq-8.

Drafting obligations (from the review):

- DEC-435: ids must be unique strings fit for argv; policy for malformed rows
  and duplicate ids.
- DEC-436: an inactive first action; empty actions vs a failed fetch.
- DEC-437: ignore autorepeat for flag toggles; flags and Delete in action mode.
- DEC-438: an initially empty list must be able to grow (list height).
- ✓ `ui.input` is uncontrolled (`declarative-ui.mdx:143`): restore the query
  on return by reseeding a fresh input `key`.
- Source options through `orrery` should be bare positional values (peer:
  `jq --args` in `bin/orrery:25` rejects `--hidden`; not rechecked).
- Performance: `runAsync` output cap 1 MiB, callback budget 25 ms, repeated
  overruns disable the plugin (`luau_host.cpp:71`, `script_runtime.cpp:54,
  1160-1185`; not rechecked). Peer sample: 3,823 files, 505-768 KB of JSON.
  Wants an early feasibility check at real scale, and defined behaviour for an
  oversized or truncated source.
- Recheck (rev 22, peer): inquiry sufficient. Drafting: DEC-440 tickets are
  unique per fetch (A→B→A flag toggles, Tab/back/Tab on one id), and a rows
  result is never applied over an active action list; DEC-439's captured root
  also serves the relative-path copy action.

## Further review passes (2026-12-23, after RV-288)

RV-288 (adversarial, Codex) raised 15 findings over three rounds; all are
verified after repair and every section is attested at rev 50. No further
design pass is needed before planning. The open risks are empirical, not
design-level: the 25 ms callback budget and the 1 MiB output cap at file scale
(phase 1 feasibility gate, sec-4), and the event-order residue on dismissal
(DEC-440, accepted). A later pass would probe the implemented effect runner in
`pick.luau` against `lib/flow`'s effects (the hand-checked seam), at code review.
