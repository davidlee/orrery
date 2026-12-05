# DEC-058: Super+Tab switcher: a pending switch is mode-scoped data, previewed as an effective focus history, committed by release and discarded by any other exit

<!-- Knowledge record body — context, detail, links. The structured, queried
     fields live in the sister `record-NNN.toml`; this prose is free-form and is
     never structurally parsed (the storage rule). -->


Note 2026-12-05 (SL-006 reconcile, RV-028 F-4): while a switch is pending,
the seat's focus history reads as the live stored history with the candidate
raised, not the snapshot raised. The snapshot fixes only the order of
candidates. A window adopted mid-switch keeps its place in the stored history
and survives the commit (SL-006 design § The switcher; Codex warm-up 3). The
choice field above is kept as history.
