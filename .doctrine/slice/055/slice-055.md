# Command-backed picker previews prototype

## User Impact

The zmx picker has a preview pane like the tree picker. Tagged attached sessions show the terminal window when capture succeeds; otherwise the pane shows recent terminal text. The preview follows the selection and updates while the picker is open.

## Scope & Objectives

Prototype IMP-226 in an isolated jj workspace, with the generic rows picker accepting a preview command. Exercise it with a zmx source from config and the existing wide panel. Preserve the built-in window and tree capture modes.

## Non-Goals

File-picker migration, ANSI colour rendering for detached sessions, promotion and live config reload.

## Verification

Luau contract and lifecycle checks, the standard gate and perturbation run, and a visual check of attached and detached session previews before deciding whether to promote.
