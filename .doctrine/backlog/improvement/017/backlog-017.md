# IMP-017: Commands callable from any thread

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

From the SL-002 PHASE-05 Opus review (M1). `bind`, `unbind` and `defkeymap` hop to the WM thread themselves (via `update-keymap`), but `focus-last` and `close-window` must already run on it: `close-window` sends `river_window_v1.close`, a manage-sequence-only request, and `focus-last` mutates the focus history unlocked. PHASE-05 documented the contract (call through `call-in-wm`). A small L4 helper that runs a command on the WM thread when called from elsewhere would make every exported command safe from the REPL, like `bind`.

## Second caller (SL-005 audit, RV-026 F-6, 2026-12-05)

SL-005's `set-style` (src/commands/commands.lisp, PHASE-09) repeats
`update-keymap`'s shape — run in the WM thread when one is running, else
here — because `src/session/keymaps.lisp` was a file SL-005 had to leave
unchanged. The helper this item proposes should serve both, and replace the
two copies.
