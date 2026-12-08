# DEC-222: SL-020 root-only rules: a trait, checked by the commands that name a rule; the model stays general

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Amended 2026-12-08 (user, on RV-087 F-3): cycle-rule skips root-only rules below the root instead of refusing them; refusing there would stick the cycle on the refused rule.


Amended 2026-12-08 (user, on RV-093 F-2 / ISS-025, "a"): a vertical move on a run-h root wrapped the strip below a new root (`wrap-root`, src/model/direction.lisp), a shipped user-facing path that nested the root-only rule and stopped the camera; the user hit it within minutes on river. `wrap-root` now refuses to wrap a root-only root, so the model reads the trait there too. The model otherwise stays general.
