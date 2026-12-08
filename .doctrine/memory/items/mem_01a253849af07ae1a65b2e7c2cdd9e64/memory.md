- The user's orrery session loads `.worktrees/stable` (check: `(asdf:system-source-directory "orrery")` over slynk). Restarting orrery does **not** pick up uncommitted or unpromoted fixes; `just promote` moves stable, or hot-load the changed `defun`s.
- slynk listens on 127.0.0.1:4008 (ORRERY_SLYNK_PORT). A tiny client sends `(:emacs-rex (slynk:eval-and-grab-output "<form>") "COMMON-LISP-USER" t 1)` framed with a 6-hex-digit length. Wrap every WM read or load in `(orrery:call-in-wm (lambda () …))`: WM state off the WM thread signals.
- Hot-load: extract only the changed `defun`s into a file, `load` it in a fresh `nix develop` SBCL with orrery loaded first, then `load` it live under `call-in-wm`. Never smoke-call with dummy arguments: an error re-signals in the slynk thread and leaves a debugger in the user's Sly.
- Long results are elided by sly; write them to a file from inside the form instead.
- REPL commands live in the `orrery` package (`(in-package :orrery)`), and need `call-in-wm` when called from Sly.

Evidence: SL-020 audit, RV-093 (2026-12-08).
