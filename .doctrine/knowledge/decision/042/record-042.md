# DEC-042: Chrome keys: ring strips by window and edge; tab bars by ordinal, the n-th visible bar in plan order

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


## SL-007 reconcile note

Note 2026-12-05, SL-007 reconcile (RV-035 F-14): the key's shape
is owned by the model (`src/model/chrome.lisp`). `ring-key` and `bar-key`
build keys, and the WM applier reads them only through `chrome-key-kind`,
`chrome-key-window` and `chrome-key-ordinal`. There is no edge reader:
nothing reads a ring key's edge (QUE-008). The key is still a list.
