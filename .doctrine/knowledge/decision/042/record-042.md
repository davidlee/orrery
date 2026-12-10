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


Note 2026-12-06 (SL-009 reconcile, RV-044 F-1; user reply "agreed"): superseded in part by DEC-088. The tab-bar key is now (:bar container-id), and `chrome-key-ordinal` is deleted. "Nothing else changes" did not hold: `raise-screen-chrome` follows the desired chrome list instead of sorting by ordinal, and the pool is gone. A bar's surface lives while its bar is drawn, so each change that shows or hides a bar costs one destroy or one create. Ring keys are unchanged.

Note 2026-12-11 (SL-024 reconcile, DEC-232): the key for a shared tab bar
still follows DEC-088. A child title or folded strip has a stable child key,
using the live window identity or the stamped container ID.
