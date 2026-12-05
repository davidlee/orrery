# DEC-084: Container ids are stamped after the edit: L1 edits make id-less containers; edit-tree stamps them

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## Amendment (2026-12-05, adversarial review before drafting)

A reviewer (Codex) found that DEC-084 did not say where a cell gets its minter: the WM built its default cell in a slot initform and the test fixture passed a prebuilt cell. The user chose A: the cell holds its minter, over B (edit-tree takes the minter from each of its four callers). The fixture makes one counting minter and gives it to both the WM and the cell it builds. A pass that fills only empty ids would keep a foreign id unseen; no path in SL-009 produces one, so the contract is stated and not checked. If ids are ever read from outside the session, the minter gains a claim operation (DEC-085).