# Notes — shadow for every gapped window

Kept as the run goes: a fresh agent and the harvest read this, not the chat.

## What landed

- Sketch: card IMP-119, this slice, `design.md`, `plan.md`. Committed in the
  `shadow-proto` workspace as `smxuzuzr`, and `main` was moved to it, so the
  governance is on main while the code stays in the workspace. The default
  worktree's working copy is still a child of the previous main, so it sees
  these files once it moves onto main.

## Step 1 in config, not in the workspace

Step 1 (the style value) is being tried in the user's config first:
`~/.config/orrery/init.lisp` has `float-shadow`, a REPL handle that sets
`:float-shadow` through `set-style` with opacity as a real. No source change,
so nothing to hot-load; the look is judged in the live session.

- The shipped look is close to invisible: two layers at 3 and 6, each
  `#00000014` (about 8% alpha), stacking to about 15% in the inner 3 px. The
  user did not notice floats had a shadow until looking for it. Whatever the
  slice lands must be seen at a glance.
- Gaps the config cannot cross, which the sketch already names: x and y offsets
  of their own (D3) and a colour per layer (D2).

## Decisions taken

- 2026-12-09, D1: (a) — a tile's shadow is clipped to its own tile, so it is
  at most the gap share deep. The user does not want thick shadows today. (b)
  (clip against the neighbours' border boxes) and (c) (a surface under every
  window, `place_below`) are in `design.md` § 4; the user's read is that (c) is
  likely the most correct and the intended API, but not motivating yet.

## What the code corrected

## What reading the source changed

## Deliberate rather than missed

## Reviewer's brief

## Harvest
