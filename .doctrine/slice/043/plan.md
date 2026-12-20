# Execution plan: embeds

The user agreed `design.md` on 2026-12-20: whole contexts first, named by id.

## Standing rules

- **Where:** a jj workspace of its own, as `PROTOTYPE.md` has it. Nothing is promoted to
  the live session before step 4, which makes saved state safe.
- **Gate:** `nix develop -c just gate` at the end of each step, and `just perturb` before
  review. Red, green, refactor.
- **Commit** each step, code and `.doctrine` apart, by explicit path. Add to `notes.md`
  what landed and what the code corrected. Correct `design.md` where it was wrong.
- A name ending in `?` is proposed. Find functions by name; line numbers move.

## Step 1. An embed is drawn (done 2026-12-20)

- The `embed?` item in `src/model/tree.lisp`, passed over by the window queries.
- `resolved-tree?`: pure, from a tree, the host's own windows and a lookup of targets.
- The shown tree, kept on the cell while its sources are `eq`.
- Sort the readers of `cell-tree` into the three questions of `design.md` § 2. Move the
  "what is shown" ones. Record the sorting in `notes.md`.
- Saving leaves embeds out. A context that holds only an embed is not blank.

**Done when** a host lays out its own windows and the home's; a host's own tile wins; an
empty or missing target takes no space; a home edit makes the host's stored plan stale, and
no edit leaves it current; a host with no embed gets its own tree back, `eq`.

## Step 2. It takes the focus (done 2026-12-20)

- Focus by direction, by order, by switcher and by click, across the edge.
- `cell-holding-tree` answers the target. Selection works inside, and stops at its root.

**Done when** each has a test, and two hosts of one tabbed home keep different active tabs.

**Stop and report** if commands need cases of their own here. That answers the run's first
question with a no, and the design needs another look.

## Step 3. It is edited (done 2026-12-20)

- `edit-holding-tree` writes to the home. *(The write landed in step 2. Each command that
  edits still needs its test in an embed.)*
- The whole embed selected: place, resize and detach act on the leaf.
- New windows follow the focus into the home. Close, detach and minimise act there.
- `move-*` at the edge attaches in the host. Drags that touch an embed are refused.
- `paste-embed`, for a whole context.

**Done when** an edit made in one host shows in the home and in a second host, and each
"In an embed" row of `rfc-003-command-targets.md` that is in scope has a test or a line in
`notes.md` saying why not.

## Step 4. It lasts (done and promoted 2026-12-20)

- Restart-state format 11, reading 8 to 10. A saved embed whose target is gone is dropped.
- Closing a home removes its embeds.
- A first decoration.

**Done when** a host and its home survive a restart in a nested session. Then ask the user
before promoting to the live one.

## Step 4b. An embed is told at a glance (built 2026-12-20, not promoted)

Asked for by the user on the first day of the trial, and the sketch agreed.

- `:embed-border` becomes a border, a frame outside the borders of what the embed shows.
- A bar with the home's name, or the name on the tab or strip the host already gives it.

**Done when** the user has judged screenshots in their own style. Then ask before promoting.

## Step 5. A container as the target

`design.md` § 7. Comes before the trial only if the user wants it there.

## Step 6. Trial and harvest

The user runs agents in one context, embedded in at least two tasks, for a few days. Then
`/harvest`: decisions, the RFC's open questions, `IDE-024`'s outcome, and the choice
between promoting in place and a new slice.
