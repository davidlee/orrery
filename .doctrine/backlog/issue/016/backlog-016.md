# ISS-016: pointer-headless held-modifiers test depends on the shipped root keymap (keymap-root perturbation row fails)

<!-- Backlog item body — context, detail, links. The structured, queried fields
     live in the sister `backlog-NNN.toml`; this prose is free-form and is never
     structurally parsed (the storage rule). -->

Found at SL-011 /close (2026-12-06). `just perturb` on trunk 7ac93e0a fails
one row, deterministically (run twice):

```
keymap-root: FAIL
  failed tests: HELD-MODIFIERS-SURROUND-THE-BODY in POINTER-HEADLESS
  "the seat never saw Super held"; then "BODY outlived the hold."
```

The test is SL-012's (`t/pointer-headless.lisp`, PHASE-01 ed376c41). With the
root keymap perturbed it fails, so it reads the shipped root keymap: a STD-001
breach, and POL-002 will refuse SL-012's close until it is fixed. Every other
row passes; `just test` 4467/0, `just integration` 821/0 on the same tree.

## Relations

- Concerns SL-012; STD-001; POL-002.

## Resolution

Fixed 2026-12-06 in commit 5a96bc77 (SL-012 C3): the test sets a root keymap that enters an on-release Super keymap (`with-test-switcher`) and awaits the watch. `just perturb keymap-root` FAIL before, pass after; all 14 perturbation rows pass.
