# IMP-149: move-selection resolves the selected item twice: its settle callback re-walks the lineage edit-run already resolved

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

`edit-run` (`src/model/selection.lisp:289`) resolves one selection three
times on every call. Each `selected-item` call goes through
`outlined-container` → `selected-lineage`, the resolver:

- `selected-items` calls `selected-item` (resolution 1);
- the `anchor` binding calls `selected-item` (resolution 2);
- `selected-unit` calls `selected-items` again, which calls `selected-item`
  (resolution 3).

`move-selection` (`src/model/direction.lisp:343`) adds a fourth. Its `ungroup`
callback needs the rule of the run's old holder for `settle-run`, so it calls
`(selected-item selection tree focus history)` and walks `lineage` again,
because `edit-run` does not hand it the anchor.

```
move-selection ──► edit-run
                     ├─ selected-items ─► selected-item      (1)
                     ├─ selected-item  ─► anchor             (2)
                     ├─ selected-unit  ─► selected-items ─►  (3)
                     ├─ gather, FN
                     └─ ungroup callback (settle-run)
                          └─ selected-item → lineage → holder's rule   (4)
```

**Behaviour is correct.** Every call is a pure function of the same
(selection tree focus history), so all four agree.

**The cost is hidden coupling, not speed.** `move-selection` restates how
`edit-run` chooses its anchor. If `edit-run` changes that choice (anchor on the
unit, or on a re-found item), the callback would still read the old holder's
rule, and nothing would report it. DEC-064 asks for one resolver whose result
is handed on.

**Candidate shape.**
- `edit-run` resolves once: the anchor, then items and unit from it. This
  needs `selected-items` and `selected-unit` forms that take a resolved item,
  or a small internal resolution record.
- `edit-run` passes the resolved anchor, or its old holder, to UNGROUP, so
  `move-selection` stops resolving.
- Check the other callers of `selected-items`, `selected-unit` and
  `selected-item` (`resize.lisp`, `wm.lisp`, `commands.lisp`) for the same
  pattern before choosing the shape.

**Origin.** RV-151 F-8 (SL-031 checkpoint, tolerated) and RV-155 F-5 (SL-031
audit, follow-up). SL-031's boundary kept `direction.lisp` unchanged (design
§ Where the boundary sits), so the fix was outside its scope. The scope was
widened from `move-selection` alone to all of `edit-run` on 2026-12-14, after
`edit-run` was reread.

## Outcome (2026-12-14)

Done as a small task; behaviour unchanged.

- **One resolver call.** `resolved-run` (`src/model/selection.lisp`) resolves a
  selection once and answers `(values anchor run lineage)`. The pure pieces it
  composes: `lineage-item` (the item a lineage stands for), `run-items` (the
  run from an anchor over an extent), `run-unit` (the one item a run acts as).
  `selected-item`, `selected-items` and `selected-unit` stay as the exported
  single-reading wrappers.
- **Callers resolve once:** `edit-run`, `edit-through-selection`,
  `group-selection`, `unwrap-selection`, `resize-selection`. `kept-run` now
  takes the resolved `anchor` and `run`, not a selection.
- **The callback stops resolving.** UNGROUP is now `(tree container from)`:
  `release-run` takes FROM, the container the run left (the resolved lineage's
  second), and hands it on. `settle-run` takes FROM and reads its rule, so
  `move-selection` passes `#'settle-run` directly. The default UNGROUP is
  `unwrap-run`.
- **Test:** `edit-run-hands-ungroup-the-container-the-run-left`
  (`t/selection.lisp`), red on arity, then green.

Left as is:
- `resize-selection` resolves once for `run-edge-item`, and `edit-run`
  resolves again on its fallback path. Removing that needs an `edit-run` entry
  that takes a resolved run; not worth the extra surface now.
- `close-window` (`src/commands/commands.lisp`) reads `selected-unit` and
  `selected-run-windows` through two `call-with-selection` calls.
- `extended-selection` reads `selected-item` and `selection-extent`: one
  lineage walk, two cheap identity checks.

Gate: `just gate` green (14727 checks, lint 0 warnings). The unit suite runs
6.1 s against its 5 s budget (IMP-087); this was the same before the change.

## Follow-up: improvement review (2026-12-14)

A pi `judgement` review of the touched code raised F-1 to F-9. The user
approved these dispositions:

- **Applied.** F-1: `refound-selection` (find the anchor in the new tree, and
  the run to END) replaces three copies of the same steps, in `edit-run`,
  `group-selection` and `kept-run`. F-5: `outlined-container` reads
  `selected-item` instead of restating `lineage-item`'s rule. F-6: the
  `with-run` test macro (`t/selection.lisp`) replaces 19 copies of the
  `tree-of`, `row-history`, `run-from` setup. F-7: `settle-run` reads the parent
  without `destructuring-bind`. F-4 (part): `edit-through-selection` binds
  `candidates` instead of shadowing `lineage`. F-9 (part): rewrapped docstrings.
- **Added on review.** `kept-run` → `kept-run-selection`, because it returns a
  selection, like its siblings `extended-selection` and `refound-selection`.
  `edit-run` binds the run as `run`, not `items`.
- **Rejected.** F-2 (reorder `resolved-run`'s values: two `ignore`s instead of
  one). F-3 (`sibling-span` helper: the three sites share only `position`).
  F-8 (renames `resolve-selection`, `ungroup-gathered`: `resolve-selection` is
  a verb where the codebase names functions as noun phrases, and the claim that
  "run" has three meanings confused what the word means with what each
  function returns). The rest of F-4 (`run-container` around `second`:
  `(second (lineage tree x))` is a codebase-wide idiom). The rest of F-9 (the
  UNGROUP signature is defined only in `edit-run`'s docstring).

Gate green (14727 checks, lint 0 warnings).
