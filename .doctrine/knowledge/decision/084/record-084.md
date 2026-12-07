# DEC-084: Container ids are stamped after the edit: L1 edits make id-less containers; edit-tree stamps them

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment (2026-12-05, adversarial review before drafting)

A reviewer (Codex) found that DEC-084 did not say where a cell gets its minter: the WM built its default cell in a slot initform and the test fixture passed a prebuilt cell. The user chose A: the cell holds its minter, over B (edit-tree takes the minter from each of its four callers). The fixture makes one counting minter and gives it to both the WM and the cell it builds. A pass that fills only empty ids would keep a foreign id unseen; no path in SL-009 produces one, so the contract is stated and not checked. If ids are ever read from outside the session, the minter gains a claim operation (DEC-085).


## Amendment (2026-12-05, design review RV-034 F-1)

The unchecked contract has two conditions, at make-cell's :tree and at the result of an edit-tree function: each id is empty or from the cell's minter; and no id is on two containers. The second can be broken by a hand-written function that returns both an old and a rebuilt version of one container. It is a caller's error, like a window held twice. An edit-tree function may also return a different root, which has its own id or is stamped with a new one.



## Amendment (2026-12-08, SL-018 reconcile, RV-086 F-4; user reply "agreed")

The tree now has two writers: `edit-tree` and `store-edited-trees` (src/wm/cell.lisp). The second stores two trees, each the result of `edited-tree` (the computing half of `edit-tree`), with two slot writes and nothing between them, so a container moved between cells is never in both. Both store only stamped trees, so "a cell's tree is fully stamped" still holds. The id contract reads "each id is empty or came from the WM's minter": every cell of a WM shares one minter (DEC-085), and a container moved to another context keeps the id the source cell stamped.
