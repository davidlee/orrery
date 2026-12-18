# ISS-048: A window that opens into a hidden pad does not start, and ignores close, until the pad is shown

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Show an empty pad, then hide it while its application is still launching. The
window is adopted into the hidden pad and stays unstarted: river is sent no size
for it, so the client gets no configure event, and a close request waits. Both
happen as soon as the pad is shown.

## Cause

- `arrange` (src/wm/wm.lisp) is the only sender of `propose_dimensions`, and it
  walks `shown-cells`.
- River keeps a window in its `.ready` state, and does not act on a close
  request, until a size or fullscreen is requested (`manageFinish`,
  `river/Window.zig`).

## Evidence

A throwaway probe on a headless river with foot (2026-12-16), using the fixture
pad of t/pads-headless.lisp:

| Pad | Sizes sent before the close | After a close request |
|---|---|---|
| shown throughout | 4 | window gone |
| hidden before the window arrived | 0 | window still there, 0 sizes sent |
| the same, then shown | | 1 size sent, window gone |

Inferred from the same code, not tested: a window that opens into a hidden
floating or pinned layer is stuck in the same way.

## Likely repair

SL-036 (minimise) sends one 0 x 0 proposal, "the client chooses", to a suppressed
window that was never sent a size, and records it in a `proposed-p` slot
(DEC-326). Its design leaves hidden pads and layers out (RV-214 F-35). Doing the
same for every window not yet proposed a size, shown or not, would fix this, and
might replace SL-036's special case. Best done after SL-036 lands.

Resolved 2026-12-18 by SL-036 (RV-246 F-4): an adopted window never sent a size is proposed 0 × 0 once (DEC-326), in a
hidden pad or layer too. Tests: `a-window-in-a-hidden-pad-starts-and-closes` (pads-headless, against river) and
`a-window-never-sent-a-size-is-sent-0-by-0-once` (cell).
