# IMP-069: Per-occurrence metadata on the child: deferred until a state really differs by context

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

A `child` (a window's or container's membership in one cell's tree,
`src/model/tree.lisp:32`) is the occurrence record: RFC-001 recommendation 1
and DEC-100 put per-occurrence state there, and DEC-143 / DEC-144 put the
zoom mark there. This item is the per-occurrence counterpart of IMP-084,
which carries free-form state that does not differ between contexts: keep
the two stores apart, and reach for this one only when a state really is
per-cell.

**No consumer yet (user, 2026-12-06).** The driver that raised this item —
launch a window, tag it, find it in a query, act on it with a window rule —
turned out to be a property of the *window*, not the occurrence, and moved to
IMP-084. DEC-100's test decides which: does the state differ between the
contexts that hold the window? Metadata on this item is deferred until a
per-context state wants it.

## The constructor half is SL-013's

SL-013 research (`research.md` R-1, X-3) found that six sites rebuild a child
field by field, so any slot added to `child` is silently dropped on resize,
collapse, regroup and re-entry.

| site | file |
|---|---|
| `reitem`, `fresh-child`, `group-children`, `tree-group`, `tree-set-weight` | `src/model/tree.lisp` |
| `child-plus-weight` | `src/model/resize.lisp` |

`tree-insert` builds a genuinely new occurrence (weight 1) and needs no copy.
DEC-143 chose one copying constructor — `child-with` — carrying every slot,
and SL-013's PHASE-01 lands it with the marks slot (design § One copying
constructor). Half of this item therefore arrives with SL-013; the `needs`
edge holds until then.

What is left here is the metadata slot itself, and its two open questions:

- **Which state belongs per occurrence rather than per window?** DEC-100's
test above, applied to the first real consumer.
- **Shape.** DEC-143 rejected an open plist for the mark because the core
  reads it every frame and a typed slot catches a misspelt key where it is
  written. The same reasoning says metadata (read by nothing in the core)
  may be the open plist — keys, validation and survival decided when the
  consumer appears, not speculatively.

Survival through edits will not need inventing: DEC-144 and SL-013's table
already state the principle, that state describing the occurrence travels
where the occurrence travels and resets where a new occurrence is minted.

## SL-015 (2026-12-06)

The affordance landed, at the window rather than the child: SL-015 adds a
bounded `attributes` record to the window, written by `set-window-attributes`
and read on `windows`. DEC-100 was refined to say the window struct now holds
orrery's own per-window state as well as river's report, because a window in
several contexts has one record and a launcher names a window id, not an
occurrence.

This item's own proposal — metadata on the occurrence's record, for state that
really differs by context — stays deferred. It is the right shape the first
time a tag or mark must differ between a window's contexts; nothing in SL-015
demonstrates that need.
