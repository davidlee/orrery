`WM-CONTEXTS` (`src/wm/wm.lisp:126`) is the most-recently-used list, and
`CURRENT-CONTEXT` is its first. It is read for two unrelated jobs:

| job | readers |
|---|---|
| **the sequence**: what the user steps along | `CURRENT-CONTEXT` (`context.lisp:52`), `CONTEXT-SEQUENCE` (`:77`, sorted by ordinal), `LAST-VISITED-CONTEXT` (`:88`), `CONTEXT-CELLS` (`:93`), the positional branch of `FIND-CONTEXT` (`:101`), and their callers `PUBLISH-WORKSPACES` and `ADJACENT-CONTEXT` |
| **the set that exists**: membership, reachability, naming, transfer | `FIND-CONTEXT` by instance and name (`:101`, `:103`), `CONTEXT-BY-ID` (`:109`), `WINDOW-CONTEXTS` (`:118`), `CELL-CONTEXT` (`:129`), `CHECK-CONTEXT-MEMBER` (`:154`), `REMOVE-CONTEXT` (`:444`), and save (`restore.lisp:262`) |

About seven sites each. A pad or pinned context belongs to the second set and
not the first, so one list cannot hold it with a meaning.

**Why the flag loses.** A boolean leaves the first set working and puts a filter
on it: every miss is silent, and `TIDY-CONTEXTS` (`:179`) is the expensive one,
because it removes contexts from the list and their cells and memberships go
with them. Pads escape it today only because `CONTEXT-BLANK-P` (`:41`) exempts
named contexts, which is an accident of naming, not a rule about pads.

**Why storage wins.** The sequence readers stay unchanged and safe by
construction: an overlay is in no list they read. The membership readers take
one accessor, `ALL-CONTEXTS`, and a missed union is loud (`CHECK-CONTEXT-MEMBER`
refuses `MOVE-TO-CONTEXT` into a pad) or visible (a pad's window reported as an
orphan), not destructive.

**What this is not.** Not a second entity: a pad has an id, a name, a cell, a
floating layer, memberships, `MOVE-TO-CONTEXT` and saved state, exactly as a
context does. Not a product-level redefinition either: the word **context**
still means what PRD-001/PRD-002 mean by it. RFC-003 §2.4's `.smut` findings and
§7.1 are unaffected.

Vocabulary: a **context** is the thing, sequenced or not; a **tier** is a level
of the display (QUE-015, still open); a **scratchpad** is a non-sequenced context
the user sends windows to and summons (REQ-017, IDE-015); the **pad slot** and
the **pinned layer** are display state naming one.



## Note, 2026-12-14 (SL-029 reconcile, RV-147 F-12)

DEC-265 narrows which operations accept an overlay: the pinned context can never become current, so the sequence operations (switch to, swap, close a context) refuse it, and FOCUS-WINDOW focuses a pin in place. The membership operations still read ALL-CONTEXTS as this decision says.
