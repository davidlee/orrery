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

## Sizing (2026-12-07)

### Evidence

- river's `river_window_v1.identifier` event (since protocol v4) is the
  `ext-foreign-toplevel-list-v1` identifier: unique, never reused, sent once
  when the `river_window_v1` is created
  (`~/.local/src/river/protocol/river-window-management-v1.xml`).
- When the WM client goes away, river makes every window inert and drops its
  `river_window_v1` but keeps the window and its foreign-toplevel handle
  (`river/WindowManager.zig` `handleDestroy`, `river/Window.zig` `makeInert`).
  On the next WM, the window gets a new `river_window_v1` and the same
  handle's identifier (`river/Window.zig` ~l.470).
- orrery binds the advertised version (`bind-global`,
  `src/session/session.lisp`) but does not handle `identifier`: no window
  carries it today.
- No tree or context serialisation exists; `src/model/control.lisp` encodes
  socket replies only.
- The minter can be seeded (IMP-059, done).

### Inference

There are two restarts, and they want different things:

1. **orrery restarts, river keeps running** (crash, upgrade, development).
   Windows survive and come back with the same identifier, so everything can
   be restored exactly: contexts, names, MRU order, policies, trees with their
   rules and params, membership.
2. **The whole session restarts.** Windows are new; no identifier matches.
   Contexts and their names and order come back; every window is an orphan,
   and rejoins by rule (IMP-033) or by hand, or lands by IDE-012.

Case 2 is case 1 with no matches, so one mechanism covers both.

Pieces:

- Window carries `identifier` (small).
- A codec for contexts and cell trees: containers with rules and params;
  leaves name windows by identifier, not by orrery's minted id. It must cover
  whatever SL-016 (floating) adds to the cell, and possibly IMP-084's
  attributes. The socket's query encoding (IMP-056) and the state feed
  (IMP-008) may want the same projection of a tree: one codec, not three.
- Writing: when (each change, debounced, or on stop only: a crash loses
  everything since), where (`$XDG_STATE_HOME/orrery/`), atomically, and off
  the WM thread or not (ADR-002).
- Restoring: build contexts and trees before the first manage sequence; as
  windows are announced, match by identifier; prune leaves still unmatched
  after river's initial announcements, which needs a rule for when "initial"
  ends. Seed the minter with every id read.
- Format versioning: the tree shape is still moving (SL-016), so a stale or
  unreadable file must degrade to a fresh start, never fail startup.

Size: a slice, not a backlog-direct task. The design questions (codec shared
with the socket or not, write cadence, the end of initial announcement, version
policy) need deciding, and the change touches model, wm and session layers.
Sequence after SL-016, whose floating state the codec must carry.

## Split (2026-12-07)

Case 1 (orrery restarts, river runs on) is SL-017, in v1. This item keeps
case 2 (a whole-session restart), post-v1. SL-017's persisted form and codec are
what case 2 would reuse; what case 2 adds is restoring from a file of another
session, with every window an orphan.
