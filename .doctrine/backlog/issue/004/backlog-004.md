# ISS-004: Session lifecycle: *wm* stays set after river ends management

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

## Observed (SL-002 PHASE-04 review, Opus, 2026-12-03; by reading, not reproduced)

- `run` (src/session/session.lisp) disconnects the display when the dispatch
  loop ends, but only `stop` clears `*wm*`. The `finished` and `unavailable`
  handlers (src/river/river.lisp) set only `finished-p`. If river refuses
  management or finishes on its own, `*wm*` still names a disconnected WM.
  `update-keymap` (src/session/keymaps.lisp) then takes the "running" branch:
  `bind` posts work and calls `request-manage` on a freed `wl_display`
  (inference: memory fault, or a 5 s timeout with the keymap unchanged).
  `call-in-wm` had the same exposure before PHASE-04; `bind` makes it the
  most common REPL path.
- `update-keymap` reads `*wm*`, then `call-in-wm` reads it again; a `stop`
  between the two reads gives `(wm-thread nil)`.
- A `bind` that overlaps `start` may set the variable directly after the first
  manage sequence; no manage is requested, so river sees the binding only on
  the next unrelated event. Two unsynchronised direct writes can lose one.
- `connect` leaks the display and manager proxy if a later `bind-global`
  (now also `river_xkb_bindings_v1`) signals.

## Fix sketch

A `running-p` predicate (`*wm*` set and its thread alive), read once and
passed on; clear `*wm*` (or mark it dead) when `run` exits; `connect` under
`unwind-protect`. Touches design § Changing keymaps from the REPL (update-keymap
"as written"), so it needs a design amendment.

## Handoff (2026-12-04)

User ruling: fold into SL-002's audit/reconcile (RV-006), owned by the
SL-002 session, rather than fix separately. Since the ISS-001 merge
(`utlpkzkq`), a closed gate makes `request-manage` signal `not-running`,
which removes ISS-004's crash; the rest of ISS-004 stands. See also ISS-005.

## Resolution (2026-12-04)

Fixed in SL-002 PHASE-07 (f2f16100), found by audit RV-006; design.md updated at reconcile (6673d86b).
