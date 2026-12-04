# DEC-056: Every non-root keymap eats unbound keys unless it opts out; reconcile re-arms each sequence and cancels on return to root and before stop

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->

Note 2026-12-04 (Codex warm-up blocker 2, verified against river 0.5.2): a cancel sent in the stop sequence is lost; stop ordering is replaced by DEC-062 (always two-phase). The rest of this decision stands.