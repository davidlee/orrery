Since SL-009, `make-cell` and `edit-tree` store `(stamp-ids tree minter)`: a
copy whenever any container lacks an id. Three consequences for tests:

- **Read the tree back.** The cell's tree is not `eq` to the tree a test
  passed to `make-cell` / `make-test-wm`. Read it with `cell-tree` and evaluate
  plans from that. `wm-desired-chrome` compares the plan's tree with the
  cell's through the selection by `eq`, so a plan evaluated from the passed-in
  tree makes "draws no outline" tests pass for the wrong reason (`outline-wm`
  in t/chrome.lisp replans from the cell's tree for this reason).
- **One minter per identity comparison.** `stamped` and `evaluated-plan` use a
  fresh `counting-minter` per call, so two separately stamped trees get ids by
  position. A before/after identity test must stamp both views with one
  minter, and keep the earlier containers rather than rebuild them from a
  literal.
- **Headless sessions mint random ids.** `connect` builds the WM with the
  random minter: read ids from the cell's tree at run time (`current-tree`);
  never write an id literal compared with a live session's.
