- The user's orrery session loads `.worktrees/stable` (check: `(asdf:system-source-directory "orrery")` over slynk). Restarting orrery does **not** pick up uncommitted or unpromoted fixes; `just promote` moves stable, or hot-load the changed `defun`s.
- slynk listens on 127.0.0.1:4008 (ORRERY_SLYNK_PORT). A tiny client sends `(:emacs-rex (slynk:eval-and-grab-output "<form>") "COMMON-LISP-USER" t 1)` framed with a 6-hex-digit length. Wrap every WM read or load in `(orrery:call-in-wm (lambda () …))`: WM state off the WM thread signals.
- Hot-load: extract only the changed `defun`s into a file, `load` it in a fresh `nix develop` SBCL with orrery loaded first, then `load` it live under `call-in-wm`. Never smoke-call with dummy arguments: an error re-signals in the slynk thread and leaves a debugger in the user's Sly.
- Long results are elided by sly; write them to a file from inside the form instead.
- REPL commands live in the `orrery` package (`(in-package :orrery)`), and need `call-in-wm` when called from Sly.

Evidence: SL-020 audit, RV-093 (2026-12-08).


- Moving `main`/`stable` yourself does **not** move the stable checkout. `.worktrees/stable` is a plain git worktree (no `.jj`; `jj` run inside it reports the *primary* workspace), so a hand-moved bookmark leaves its files at the old generation while the primary tree is new. `scripts/promote` is what sets the checkout — it asserts the tree clean and attached to `refs/heads/stable`, then deploys.
- Signature of that drift: a restart that still answers "no such function" for something the primary tree defines. Movement keys (`focus-*`, `move-*`) die *silently* when the image is one generation old and the config's `(load "~/dev/orrery/src/commands/commands.lisp")` pulls the new commands in on top: the new `focus` hands `plan-neighbour` a run where the old one takes a single window, so nothing matches and nothing moves. Test the generation, not the keymap: `(fboundp 'orrery.model:selected-windows)`.