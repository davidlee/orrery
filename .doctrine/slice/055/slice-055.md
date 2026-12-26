# Command-backed picker previews prototype

## User Impact

The zmx picker has a preview pane like the tree picker. Tagged attached sessions show the terminal window when capture succeeds; otherwise the pane shows recent terminal text. The preview follows the selection and updates while the picker is open.

## Scope & Objectives

Prototype IMP-226 in an isolated jj workspace, with the generic rows picker accepting a preview command. Exercise it with a zmx source from config and the existing wide panel. Preserve the built-in window and tree capture modes.

## Non-Goals

File-picker migration and ANSI colour rendering for detached sessions.

## Verification

Luau contract and lifecycle checks, the standard gate and perturbation run, and a visual check of attached and detached session previews before deciding whether to promote.

## Outcome

The user approved promotion on 2026-12-24, after seeing it live, so it shipped rather than ending as a trial: the plugin at `d23d34f2`, and the zmx picker's preview in the user's config. Audited 2026-12-26 (RV-312). IMP-226 keeps the rest: project-file previews and ANSI colours.
