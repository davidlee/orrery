# IMP-029: Stable container ids: a container keeps its identity across tree edits

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Problem

Trees are immutable values (ADR-004): every edit returns a new tree that
shares what it did not change. A changed container is a new object, so `eq`
identity does not survive an edit, and nothing else names a container.

## Who needs it

- **Chrome (SL-005).** A tab bar is a shell surface owned by one container.
  It must find "its" container again after an edit, or it is destroyed and
  recreated on every edit (gliver's behaviour; IDE-001 prior art).
- **The user has other reasons too** (2026-12-04; not yet stated). Likely
  candidates: a state feed naming containers (IMP-008), container selection
  (IDE-004), external commands targeting a container (QUE-002).

## Shape (unverified)

An id slot on `container`, minted at creation and kept by edits that keep
"the same container" (set-rule, set-param, child changes), dropped on
collapse. The hard part is defining "the same container" for `normalise`'s
collapse and for `tree-group`.

## Which things need minted ids (2026-12-05, author discussion)

Mint an id only where no underlying entity can name the thing; derive the
rest. Containers are structure inside a projection (a cell's tree), with no
entity behind them, so they need minted ids. Proposed key scheme (unverified):

| thing | key |
|---|---|
| window | minted at creation (external key for feed and control) |
| context | minted, **not its name**: REQ-006 allows rename |
| output | its connector name (ADR-005 restore on replug) |
| cell | derived: (context-id, output-key) |
| membership (`child`) | derived: (cell, window-id); unique, as ADR-005 allows a window once per cell |
| container | minted (this item) |

Minted ids are 6–7 character nanoids (author preference, 2026-12-05):
short, printable, typeable in commands and readable in the feed. At 7
characters of the 64-symbol alphabet (42 bits) collisions are negligible
at a session's scale; mint against the live set and retry on a clash to
make it certain.

Further consumers beyond chrome: context history (diff and reconcile
snapshots of a cell's tree by id), the state feed naming containers, and
per-container state kept outside the tree.

## "The same container": a proposed criterion

Identity follows what the user can see.

- `set-rule` keeps the id (ADR-004: changing the rule is lossless).
- Child add, remove and reorder keep the id.
- Collapse of a transparent container drops its id; nothing user-facing could
  refer to it. Chrome attaches only to containers that do not collapse.
- `tree-group` mints a new id: a new visible container appears.
- **Grafting (ADR-005):** when an output goes away and its cell's tree is
  grafted into a surviving cell, the grafted root keeps its id, so restoring
  it when the output returns finds it by id. This ties the item to the
  contexts and outputs work (IMP-003, IMP-004), not only to chrome.

## Origin

SL-005 scoping, 2026-12-04. Sequencing is SL-005's OQ-2.
