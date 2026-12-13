# DEC-274: Selection code compares by named question: identity across versions via same-item-p and item-in-tree, exact objects within one tree, eq for versions

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->



Note 2026-12-13 (SL-031 drafting; user reply "agree"): `SAME-ITEM-P` is true for the same object, then for containers with equal non-nil ids. "A nil id never equal" applies to two distinct containers. An edit shares every subtree it does not change, so an unstamped container the edit leaves untouched is the same object, and counts as itself: a run kept across a rule change on its holder stays a run. Without this, `KEPT-RUN` would shrink such a run. Found in review (Codex, relayed by the user) and checked against the code.
