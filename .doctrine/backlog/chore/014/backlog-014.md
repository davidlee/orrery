# CHR-014: IMP-039 review nits (RV-027 F-2..F-5): retry focus_window, ecase if-absent, refill docstrings, layer-seat-of helper

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From RV-027 (code review of IMP-039, commit a7bf9a4). All still live
2026-12-05. Read each with `doctrine review show RV-027 -f F-n`.

- F-2: `send-focus` (src/wm/seat.lisp) writes `seat-sent-focus` before
  `river-seat-v1-focus-window`, "so a failed send is not tried again". That
  reason fits get_seat (a second call is a protocol error), not focus_window,
  which is idempotent. Write the marker after a successful send.
- F-3: `bind-global` (src/session/session.lisp:29) treats any `:if-absent`
  other than `:error` as optional; `:eror` silently makes a global optional.
  Use `ecase`; let the `connect` flet pass `&rest` so the default lives once.
- F-4: refill docstrings and comments over ~95 columns:
  src/session/session.lisp:13,57,190; src/wm/seat.lisp:79;
  t/headless.lisp:334,482,630.
- F-5: `river-layer-shell-seat-v1-focus-none` (src/river/river.lisp:135)
  inlines the seat find; add `layer-seat-of` beside `seat-of` / `window-of`.
- RV-029 F-12: `reconcile-layer-seats` (src/wm/seat.lisp:117) and
  `reconcile-xkb-seats` (src/wm/bindings.lisp:58) repeat "skip removed seats;
  make, store, then send get_seat", with the same docstring reason. Extract
  the ensure step. Fits with F-2 above (when the marker is written).
