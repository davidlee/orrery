# Ship the noctalia picker with orrery: promote the config prototype

## User Impact

A user who runs noctalia gets orrery's keyboard pickers (attach a window,
switch context, navigate the current tree) by installing a plugin that ships
in the orrery repo. The plugin is no longer only in the author's config. The
pickers read only orrery's own queries. They need no config-side queries and
no internal (`orrery::`) reaches. Minimised and orphaned windows are marked the
same way in every picker.

## Context

The pickers are a prototype in the user's config (`~/.config/orrery`), grown
under IMP-139 (picker ergonomics), IMP-147 (preview images) and recently
minimised marking (2026-12-18):

- `noctalia/picker/` — the plugin: `plugin.toml`, `pick.luau` (window,
  context and tree kinds), `preview` (bash; grim, ImageMagick, jq),
  `keys.luau` (IDE-029 key help).
- `init.lisp` 126–275 — `panel-picker` (the shell line that opens a panel),
  config-defined queries (`windows-with-identifier`, `preview-boxes`,
  `contexts-with-recency`), `*attach-and-focus*`, and the bindings.

The config-defined queries reach internals: `orrery.commands::window-item`,
`context-item`, `orrery.wm::laid-out-output`, `output-rect`, `wm-contexts`.
IMP-148 lists them with how each should be promoted. The tree picker parses
the line text of `orrery --json tree` for weight, width, focus and minimised
state; IMP-146 proposes structured fields instead.

Orrery does not depend on noctalia today. The user agreed (2026-12-18) that
the plugin ships under an optional `contrib/noctalia/` directory.

## Scope & Objectives

1. **Queries (orrery proper, tested).** Promote what the pickers read:
   - `windows`: foreign-toplevel `identifier`, `width`, `height` (IMP-148).
   - `contexts`: a `recency` rank (IMP-148).
   - `tree`: structured fields per item (IMP-146), including `weight`,
     `width`, `focused` and `minimised`; `text` unchanged.
   - the boxes a composed preview needs (`preview-boxes`'s data) as a
     shipped query or as fields on `tree`/`contexts` (IMP-148; design picks).
2. **Attach focuses a held window.** `attach-window` on a window the current
   context already holds focuses it instead of refusing silently (IMP-139's
   first small idea; replaces `*attach-and-focus*`).
3. **Plugin in `contrib/noctalia/`.** Move `plugin.toml`, `pick.luau` and
   `preview` into the repo, rewritten against the promoted fields: no line
   parsing, no config queries.
4. **Opening a picker.** A supported way to open a picker panel from a key,
   replacing the config's `panel-picker` (design picks: shipped helper,
   shipped commands, or documented shell lines).
5. **Install and docs.** How a user adds the plugin source to noctalia; the
   optional runtime tools the preview needs.
6. **Config retired.** The user's config copies are removed or reduced to
   bindings once the shipped versions work.

## Non-Goals

- Key help (IDE-029, `keys.luau`): later, into the same plugin.
- Window clipboard (copy/paste windows) and the other config prototypes
  (`extend.lisp`, float shadow, per-context title bars): their own items.
- The orphan bar widget (IDE-032) and the layout-rule bar widget (IDE-026).
- Container selection in the picker (IDE-031), screen-sharing picker
  (IDE-030), M-x (IDE-022).
- Capturing hidden windows for previews (CHR-035).
- CHR-030 (config in its own package): this slice removes this prototype's
  reaches but does not move the config's package.

## Affected surface

- `src/commands/queries.lisp` — window, context and tree queries.
- `src/commands/` — `attach-window`.
- `src/wm/` — read-only accessors the queries need (identifier, size,
  output rect, recency).
- `contrib/noctalia/**` — new.
- `t/**` — query and command tests.
- `README.md` / `docs/**` — install notes.

## Risks, assumptions, open questions

- **OQ-1: one plugin, two sources.** `plugin.toml` declares the key-help panel
  too. Shipping the picker while key help stays in config either splits the
  plugin (two ids) or ships `keys.luau` early. Design decides.
- **OQ-2: noctalia API drift.** The prototype pins `plugin_api = 57` against
  noctalia v5.7.0. How the contrib plugin states and checks its noctalia
  version is open.
- **OQ-3: testing Luau.** No Luau test harness exists. Pure parts (row
  building, view filtering) could be tested with `luau` from nixpkgs; panel
  rendering cannot. Design decides what is tested and how (STD-005).
- **OQ-4: preview's runtime tools.** grim, ImageMagick and jq are not orrery
  dependencies. The flake may offer them to the contrib plugin only.
- Assumption: noctalia's plugin source can point at a path inside the orrery
  checkout or its installed share directory.

## Verification / closure intent

- Unit tests for every promoted query field and for `attach-window` on a held
  window (STD-002, STD-003).
- The contrib plugin runs against a live session using only shipped queries;
  `grep '::' contrib/` and the user's config show no reaches left for it (VA).
- The user confirms the attach, context and tree pickers work, with
  minimised and orphan marks, after the config copies are retired (VH).
- POL-001 (zero warnings) and POL-002 (default-perturbation run green).

## Summary

Move the noctalia picker from the user's config into `contrib/noctalia/`, and
promote the query fields and the attach behaviour it reaches internals for.

## Follow-Ups

- IDE-029 key help into the shipped plugin.
- Window clipboard: a backlog item.
