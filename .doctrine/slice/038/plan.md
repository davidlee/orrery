# Plan: floating containers

Each step ends with `just gate` green. Code goes in its own jj workspace,
`.worktrees/sl-038`, and stays out of `main` and the live session.

0. **`IMP-180`** first, by another agent, on `main`. Start this run from its commit.
1. **The model holds containers.** The two lookups of § 3, the floating list's edits, and
   R7. *Shows:* unit tests for each with a container entry, the plain-float tests
   unchanged.
2. **The focus tree.** `call-with-selection` and `edit-focus-tree`; the guards go.
   *Shows:* question 1, by tests: climb to the whole float and back; `cycle-rule` acts
   inside; `move` edits the tree from a window and moves the box from the root; a plain
   float behaves as before.
3. **Float and unfloat a container** (§ 4). *Shows:* there and back keeps the group, its
   rule and its windows' marks.
4. **Draw it** (§ 5): plan, chrome, stacking, hit test, zoom, folding. *Shows:* captures
   from a headless river: side by side, tabbed, two overlapping floats, folded, each with
   and without the inner gap.
5. **The user's look,** in `just nested`. *Shows:* question 2. Expect one rework.
6. **New windows follow the focus** (R2), and `split-*` with them. *Shows:* a window
   opened from a floating container joins it; from a plain float it joins the tiles.
7. **Close:** `just integration`, `just perturb`, `notes.md` with a reviewer's brief, the
   harvest, and the outcome on `IMP-093`. The user then chooses: promote in place or
   re-slice.
