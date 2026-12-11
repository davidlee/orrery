The user chose option A on 2026-12-12 ("A"), over letting the pinned context be visited like a workspace.

This narrows DEC-252, which lists `CHECK-CONTEXT-MEMBER` and `FIND-CONTEXT` among the readers of `ALL-CONTEXTS`. `ENTER-CONTEXT`, `SWITCH-TO-CONTEXT` and `SWAP-CONTEXTS` share that check, so with the union alone `FOCUS-WINDOW` on a pinned window would enter the pinned context and add it to `WM-CONTEXTS`. Sequence operations need a check of their own.

`close-context` on the pinned context is refused too, as put to the user with option A.
