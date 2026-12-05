# IDE-014: Persistence across restart: remember context names and window membership; seed the minter with the ids kept

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From PRD-001 OQ-3, sharpened by DEC-085's own consequence ("if ids are ever kept
across a restart the minter's set must be seeded with them (no backlog item
covers restart persistence yet)") and by `docs/GLIVER-VS-ARGEN.md` §5.4/§5.7.

Neither comparator persists anything. argen comes closest and is worth copying in
one respect only: `ContextOutput` keeps a `window_memory` of window ids, so a
context remembers its per-output order and restores it when a monitor is
unplugged and replugged. Orrery already does better than that within a session —
ADR-005's cell outlives its output and its tree is grafted and restored — so the
remaining gap is the one a session boundary creates.

What persistence would buy, and what it costs:

- Context names and their MRU order survive a WM restart.
- Window membership survives by a key that outlives the process. DEC-090's ids
  are opaque and DEC-085's are session-minted, so either the minter is seeded
  from what is read back (DEC-085 says exactly this), or membership is keyed by
  something external — app id plus title is not an identity, and argen's
  `ext-foreign-toplevel-list-v1` identifier is the closest thing river offers.
- A window that a *client* closed and reopened cannot be matched to its old
  membership whatever the key. So the honest version is: contexts and their
  order persist; windows rejoin by rule or by hand.

Not v1 (PRD-001 puts OQ-3 out of scope for the daily-use gate). Recorded so the
id decisions taken in SL-009 are not sealed against it: DEC-085's minter must be
seedable, and DEC-086's derived lookup must keep its "behind one named function"
discipline for the same reason.

## Relations

- References PRD-001 OQ-3, DEC-085, DEC-086, DEC-090, ADR-005, RFC-001.
- Related to IMP-057 (orphans are what persistence makes rare) and IDE-012.
