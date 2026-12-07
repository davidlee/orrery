# IMP-059: Minter can be seeded with ids kept across a restart

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Follow-up named by SL-009's design (§ Decisions and open questions). The
minter's issued set only grows and holds only ids it minted (DEC-085). When ids
are kept across a restart (IDE-014), a later mint could collide with one read
back unless the new minter counts it as issued.

## Scope (re-examined 2026-12-07)

The item was first framed as runtime *admission* of outside ids, for three
consumers. Only one holds:

- **Restart persistence (IDE-014)** — the real consumer. Ids are read back
  once, at WM construction, before anything is minted.
- **Multiple outputs (IMP-004)** — not a consumer. Cells outlive their output
  within a session (ADR-005), so every id they carry came from this session's
  minter.
- **External commands (QUE-002)** — not a consumer. Arguments are typed and
  validated; a command naming an id refers to an existing thing, and an unknown
  id is a lookup failure to reject, not an id to admit. Admission would matter
  only if a client could create a thing under an id it chose; nothing plans
  that.
- Grafting a subtree across cells (IMP-077) is in-session too: its ids are
  already in the set.

So seeding at construction is enough; no runtime `admit` operation is needed.

## Sketch

The minter stays a function of no arguments, so no caller changes
(`stamp-ids`, cells, contexts, windows):

```lisp
(defun make-minter (&key (generate (random-id-generator)) issued)
  ;; ISSUED: ids to count as already issued
  …)
```

- `src/model/ids.lisp`: put each of ISSUED in the set before returning the
  closure (~3 lines).
- `generate` becomes a keyword: `t/ids.lisp`, `t/cell.lisp`,
  `t/fixtures/ids.lisp` change `(make-minter gen)` to
  `(make-minter :generate gen)`.
- The WM's `minter` slot (`src/wm/wm.lisp`) takes the seed via an initarg from
  whatever reads the persisted state.
- Test: a minter seeded with `"a"` over a generator scripted `"a" "b"` returns
  `"b"`.

## When

No consumer until IDE-014 is built (post-v1); building it earlier would be
untested code. Do it inside IDE-014's slice, as its first step. DEC-085's
requirement that the minter stay seedable is met by the closure's shape: the
change above is one keyword.
